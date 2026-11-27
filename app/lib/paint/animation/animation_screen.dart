import 'dart:async';
import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:co2/i18n/i18n.dart';
import 'package:co2/ui_kit.dart';
import 'package:file_picker/file_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../../design/performance_prefs.dart';
import '../../ui_scope.dart';
import '../engine/canvas_viewport.dart';
import '../model/paint_tool.dart';
import '../ui/brush_dock.dart';
import '../ui/co2_chip.dart';
import '../ui/co2_slider.dart';
import '../ui/brush_settings_sheet.dart';
import '../ui/canvas_view.dart';
import '../ui/color_sheet.dart';
import '../ui/layers_sheet.dart';
import '../ui/press_scale.dart';
import '../ui/tool_bar.dart';
import 'animation_codec.dart';
import 'audio_url.dart';
import '../engine/paint_controller.dart';
import 'animation_project.dart';
import 'animation_store.dart';
import 'video_export.dart';

/// M1 手书动画编辑器：逐帧绘制、翻帧、播放。
///
/// 复用绘画工具与画布；骨骼和导出在后续里程碑接入。
class AnimationScreen extends StatefulWidget {
  const AnimationScreen({super.key, required this.project});

  final AnimationProject project;

  @override
  State<AnimationScreen> createState() => _AnimationScreenState();
}

class _AnimationScreenState extends State<AnimationScreen> {
  final CanvasViewport _viewport = CanvasViewport();
  PaintTool _tool = PaintTool.brush;
  Timer? _playback;
  AudioPlayer? _audio;
  Duration? _audioDuration;
  Timer? _audioTicker;
  bool get _playing => _playback != null;
  bool _onion = false;
  bool _immersive = false;
  bool _timelineOpen = true;
  int _direction = 1;
  int _holdTick = 0;

  AnimationProject get _project => widget.project;

  @override
  void initState() {
    super.initState();
    if (_project.hasAudio) _prepareAudio();
  }

  Future<void> _prepareAudio() async {
    final bytes = _project.audioBytes;
    final name = _project.audioName;
    if (bytes == null || name == null) return;
    await _audio?.dispose();
    _audio = null;
    _audioDuration = null;
    final url = await audioUrlFor(bytes, name);
    if (url == null || !mounted) return;
    final player = AudioPlayer();
    try {
      await player.setUrl(url);
      _audioDuration = player.duration;
      _audio = player;
      if (mounted) setState(() {});
    } catch (_) {
      await player.dispose();
    }
  }

  @override
  void dispose() {
    _audioTicker?.cancel();
    _audio?.dispose();
    _playback?.cancel();
    _viewport.dispose();
    _project.dispose();
    super.dispose();
  }

  void _togglePlay() {
    if (_playing) {
      _stopPlayback();
      setState(() {});
      return;
    }
    if (_project.frameCount < 2) return;

    final audio = _audio;
    final duration = _audioDuration;
    if (audio != null && duration != null) {
      audio.seek(Duration.zero);
      audio.play();
      _playback = Timer.periodic(const Duration(milliseconds: 33), (_) {
        final position = audio.position;
        final seconds = position.inMilliseconds / 1000;
        var index = (seconds * _project.fps).floor();
        index = index % _project.frameCount;
        if (index != _project.activeIndex) {
          _viewport.live = null;
          _project.selectFrame(index);
        }
        if (position >= duration) _stopPlayback();
        setState(() {});
      });
    } else {
      _playback = Timer.periodic(
        Duration(
          milliseconds: math.max(
            (1000 / _project.fps).round(),
            PerformancePrefs.generalLevel.value.playbackIntervalMs,
          ),
        ),
        (_) {
          _viewport.live = null;
          final hold = _project.holdFor(_project.activeIndex);
          if (hold > 1 && _holdTick < hold - 1) {
            _holdTick += 1;
            setState(() {});
            return;
          }
          _holdTick = 0;
          final last = _project.frameCount - 1;
          switch (_project.playMode) {
            case PlayMode.loop:
              _project.nextFrame();
            case PlayMode.once:
              if (_project.activeIndex >= last) {
                _stopPlayback();
              } else {
                _project.selectFrame(_project.activeIndex + 1);
              }
            case PlayMode.pingPong:
              var next = _project.activeIndex + _direction;
              if (next < 0 || next > last) {
                _direction = -_direction;
                next = _project.activeIndex + _direction;
              }
              _project.selectFrame(next.clamp(0, last));
          }
          setState(() {});
        },
      );
    }
    setState(() {});
  }

  void _stopPlayback() {
    _playback?.cancel();
    _playback = null;
    _audioTicker?.cancel();
    _audioTicker = null;
    _audio?.pause();
  }

  void _selectFrame(int index) {
    if (_playing) _togglePlay();
    _viewport.live = null;
    _project.selectFrame(index);
  }

  @override
  Widget build(BuildContext context) => ScreenScope(builder: _build);

  Widget _build(BuildContext context) {
    if (_immersive) {
      return Scaffold(
        backgroundColor: C.ground,
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: CanvasView(
                  controller: _project.controller,
                  viewport: _viewport,
                  tool: _tool,
                  referenceImage: _project.activeReference,
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: PressScale(
                  onTap: () => setState(() => _immersive = false),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: C.panel,
                      shape: BoxShape.circle,
                      border: Border.all(color: C.hairline, width: 1),
                    ),
                    child: Icon(Icons.fullscreen_exit, size: 20, color: C.muted),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final showBrush = _tool == PaintTool.brush || _tool == PaintTool.eraser;
    final level = PerformancePrefs.generalLevel.value;
    final hideOnion = _playing && level.hidesOverlaysDuringPlayback;
    final hideReference =
        _playing && level.hidesReferenceDuringPlayback;
    return Scaffold(
      backgroundColor: C.ground,
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              fps: _project.fps,
              playing: _playing,
              canUndo: _project.controller.canUndo,
              canRedo: _project.controller.canRedo,
              onBack: () => Navigator.of(context).maybePop(),
              onPlay: _togglePlay,
              onUndo: () {
                _project.controller.undo();
                setState(() {});
              },
              onRedo: () {
                _project.controller.redo();
                setState(() {});
              },
              onLayers: () => _openLayers(context),
              onMore: () => _openMore(context),
              onion: _onion,
              onOnion: () => setState(() => _onion = !_onion),
              onImmersive: () => setState(() => _immersive = true),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CanvasView(
                      controller: _project.controller,
                      viewport: _viewport,
                      tool: _tool,
                      fitBottomInset: showBrush ? 140 : 0,
                      paperColor: _project.backgroundColor,
                      referenceImage: hideReference
                          ? null
                          : _project.activeReference,
                      suppressEffects:
                          _playing && level.pausesEffectsDuringPlayback,
                      onionOpacity: _project.onionOpacity,
                      onion: hideOnion || !_onion || _project.frameCount < 2
                          ? const []
                          : [
                              for (var i = 1; i <= _project.onionBefore; i++)
                                if (_project.activeIndex - i >= 0)
                                  (
                                    controller: _project
                                        .frames[_project.activeIndex - i],
                                    tint: const Color(0xFFFF453A),
                                  ),
                              for (var i = 1; i <= _project.onionAfter; i++)
                                if (_project.activeIndex + i <
                                    _project.frameCount)
                                  (
                                    controller: _project
                                        .frames[_project.activeIndex + i],
                                    tint: const Color(0xFF0A84FF),
                                  ),
                            ],
                    ),
                  ),
                  if (showBrush)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: BrushDock(
                            controller: _project.controller,
                            showBrushButton: _tool == PaintTool.brush,
                            onOpenLibrary: () {},
                            onOpenSettings: () => showBrushSettingsSheet(
                              context,
                              _project.controller,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (_tool == PaintTool.fill)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: FillDock(controller: _project.controller),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            _Timeline(
              project: _project,
              audioDuration: _audioDuration,
              onion: _onion,
              open: _timelineOpen,
              onToggleOpen: () =>
                  setState(() => _timelineOpen = !_timelineOpen),
              onSettings: _openFrameSettings,
              onOnion: () => setState(() => _onion = !_onion),
              playing: _playing,
              onSelect: _selectFrame,
              onAdd: () {
                _project.addFrame();
                setState(() {});
              },
              onDuplicate: () async {
                await _project.duplicateFrame();
                if (mounted) setState(() {});
              },
              onDelete: () {
                _project.deleteFrame();
                setState(() {});
              },
            ),
            AnimatedBuilder(
              animation: _project,
              builder: (context, _) => ToolBar(
                tool: _tool,
                color: _project.controller.brush.color,
                onTool: (tool) => setState(() => _tool = tool),
                onColor: _openColor,
                onAssist: () {},
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openColor() async {
    await showColorSheet(
      context,
      initial: _project.controller.brush.color,
      onChanged: _project.controller.setColor,
    );
  }

  Future<void> _openLayers(BuildContext context) =>
      showLayersSheet(context, _project.controller);

  Future<void> _openMore(BuildContext context) async {
    // 沉浸入口在更多里切换；不需要额外的顶栏图标。
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.save_outlined),
              title: Text(t('保存工程'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'save'),
            ),
            ListTile(
              leading: const Icon(Icons.fullscreen),
              title: Text(t('沉浸模式'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'immersive'),
            ),
            ListTile(
              leading: const Icon(Icons.music_note_outlined),
              title: Text(t('导入音频'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'audio'),
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: Text(t('导入参考序列'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'ref'),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open),
              title: Text(t('打开工程'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'open'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(t('导出序列帧'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'zip'),
            ),
            ListTile(
              leading: const Icon(Icons.gif_box_outlined),
              title: Text(t('导出 GIF'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'gif'),
            ),
            ListTile(
              leading: const Icon(Icons.movie_outlined),
              title: Text(t('导出视频'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'mp4'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'immersive') {
      setState(() => _immersive = true);
    } else if (action == 'mp4') {
      if (!VideoExport.supported) {
        _toast(t('网页端暂不支持视频导出'));
        return;
      }
      final path = await VideoExport.export(
        count: _project.frameCount,
        fps: _project.fps,
        size: _project.canvasSize,
        framePng: (i) => _project.frames[i].exportPng(),
      );
      if (path == null || !mounted) return;
      await SharePlus.instance.share(
        ShareParams(files: [XFile(path, mimeType: 'video/mp4')]),
      );
    } else if (action == 'gif') {
      final bytes = await AnimationStore.gifBytes(_project);
      if (bytes == null || !mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(bytes, name: 'animation.gif', mimeType: 'image/gif'),
          ],
        ),
      );
    } else if (action == 'audio') {
      await _importAudio();
    } else if (action == 'ref') {
      await _importReference();
    } else if (action == 'open') {
      await _openProject();
    } else if (action == 'save') {
      if (!AnimationStore.canSaveToDisk) {
        _toast(t('网页端暂不支持保存工程'));
        return;
      }
      final path = await AnimationStore.save(_project, '动画');
      if (mounted) _toast(t('已保存：{path}', {'path': path}));
    } else {
      final bytes = await AnimationStore.frameZip(_project);
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              name: 'frames.zip',
              mimeType: 'application/zip',
            ),
          ],
        ),
      );
    }
  }

  Future<void> _importReference() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty) return;
      final sorted = files.toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      final images = <ui.Image>[];
      for (final file in sorted) {
        final bytes = await file.readAsBytes();
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        images.add(frame.image);
      }
      _project.setReferenceImages(images);
      _project.fitFramesToReference();
      if (mounted) {
        setState(() {});
        _toast(t('已导入 {n} 帧参考', {'n': '${images.length}'}));
      }
    } catch (error) {
      if (mounted) _toast(t('打开失败：{error}', {'error': '$error'}));
    }
  }

  Future<void> _importAudio() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['mp3', 'm4a', 'wav', 'aac', 'ogg'],
      );
      if (files.isEmpty) return;
      final file = files.first;
      final bytes = await file.readAsBytes();
      _project.setAudio(bytes, file.name);
      await _prepareAudio();
      if (mounted) {
        setState(() {});
        _toast(t('已导入音频'));
      }
    } catch (error) {
      if (mounted) _toast(t('打开失败：{error}', {'error': '$error'}));
    }
  }

  Future<void> _openProject() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['co2m'],
      );
      if (files.isEmpty) return;
      final bytes = await files.first.readAsBytes();
      final project = await AnimationCodec.decode(bytes);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => AnimationScreen(project: project),
        ),
      );
    } catch (error) {
      if (mounted) _toast(t('打开失败：{error}', {'error': '$error'}));
    }
  }

  Future<void> _openFrameSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('帧设置'), style: T.title),
              const SizedBox(height: 8),
              Text(t('帧率'), style: T.micro.copyWith(color: C.disabled)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                children: [
                  for (final fps in const [12, 24, 30, 60])
                    Co2Chip(
                      label: '$fps',
                      active: _project.fps == fps,
                      onTap: () => setSheet(() => _project.fps = fps),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(t('播放'), style: T.micro.copyWith(color: C.disabled)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                children: [
                  for (final mode in PlayMode.values)
                    Co2Chip(
                      label: switch (mode) {
                        PlayMode.loop => t('循环'),
                        PlayMode.once => t('一次'),
                        PlayMode.pingPong => t('往返'),
                      },
                      active: _project.playMode == mode,
                      onTap: () => setSheet(() => _project.playMode = mode),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(t('背景色'),
                        style: T.micro.copyWith(color: C.disabled)),
                  ),
                  PressScale(
                    onTap: () async {
                      await showColorSheet(
                        context,
                        initial: _project.backgroundColor,
                        onChanged: (color) =>
                            setSheet(() => _project.backgroundColor = color),
                      );
                    },
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: _project.backgroundColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: C.hairline, width: 1),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(t('洋葱皮'), style: T.micro.copyWith(color: C.disabled)),
              Row(
                children: [
                  SizedBox(width: 28, child: Text(t('前'), style: T.caption)),
                  Expanded(
                    child: Co2Slider(
                      value: _project.onionBefore.toDouble(),
                      min: 0,
                      max: 3,
                      onChanged: (v) => setSheet(
                          () => _project.onionBefore = v.round()),
                    ),
                  ),
                  SizedBox(width: 20, child: Text('${_project.onionBefore}', style: T.value)),
                  const SizedBox(width: 8),
                  SizedBox(width: 28, child: Text(t('后'), style: T.caption)),
                  Expanded(
                    child: Co2Slider(
                      value: _project.onionAfter.toDouble(),
                      min: 0,
                      max: 3,
                      onChanged: (v) => setSheet(
                          () => _project.onionAfter = v.round()),
                    ),
                  ),
                  SizedBox(width: 20, child: Text('${_project.onionAfter}', style: T.value)),
                ],
              ),
              Row(
                children: [
                  SizedBox(width: 44, child: Text(t('不透明度'), style: T.caption)),
                  Expanded(
                    child: Co2Slider(
                      value: _project.onionOpacity,
                      onChanged: (v) =>
                          setSheet(() => _project.onionOpacity = v),
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text('${(_project.onionOpacity * 100).round()}%',
                        style: T.value),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message, style: T.body)),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.fps,
    required this.playing,
    required this.canUndo,
    required this.canRedo,
    required this.onBack,
    required this.onPlay,
    required this.onUndo,
    required this.onRedo,
    required this.onLayers,
    required this.onMore,
    required this.onion,
    required this.onOnion,
    required this.onImmersive,
  });

  final int fps;
  final bool playing;
  final bool canUndo;
  final bool canRedo;
  final VoidCallback onBack;
  final VoidCallback onPlay;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onLayers;
  final VoidCallback onMore;
  final bool onion;
  final VoidCallback onOnion;
  final VoidCallback onImmersive;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: M.topBar,
      padding: const EdgeInsets.only(right: 6),
      decoration: BoxDecoration(
        color: C.panel,
        border: Border(bottom: BorderSide(color: C.hairline, width: 1)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: M.minTouch,
            height: M.minTouch,
            child: PressScale(
              onTap: onBack,
              child: Center(
                child: Icon(Icons.arrow_back, size: 22, color: C.ink),
              ),
            ),
          ),
          Text('${t('动画')} · $fps fps', style: T.label),
          const Spacer(),
          _Action(
            icon: playing ? Icons.pause : Icons.play_arrow,
            label: playing ? t('暂停') : t('播放'),
            onTap: onPlay,
            color: C.accent,
          ),
          _Action(
            icon: Icons.undo,
            label: t('撤销'),
            onTap: canUndo ? onUndo : null,
          ),
          _Action(
            icon: Icons.redo,
            label: t('重做'),
            onTap: canRedo ? onRedo : null,
          ),
          _Action(icon: Icons.layers_outlined, label: t('图层'), onTap: onLayers),
          _Action(
            icon: Icons.filter_none,
            label: t('洋葱皮'),
            onTap: onOnion,
            color: onion ? C.accent : null,
          ),
          _Action(icon: Icons.more_vert, label: t('更多'), onTap: onMore),
          const SizedBox(width: 2),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? (onTap == null ? C.disabled : C.muted);
    return Semantics(
      label: label,
      button: true,
      enabled: onTap != null,
      child: SizedBox(
        width: 44,
        height: M.minTouch,
        child: PressScale(
          onTap: onTap,
          child: Center(child: Icon(icon, size: 21, color: tint)),
        ),
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.project,
    required this.audioDuration,
    required this.onion,
    required this.open,
    required this.onToggleOpen,
    required this.onSettings,
    required this.onOnion,
    required this.playing,
    required this.onSelect,
    required this.onAdd,
    required this.onDuplicate,
    required this.onDelete,
  });

  final AnimationProject project;
  final Duration? audioDuration;
  final bool onion;
  final bool open;
  final VoidCallback onToggleOpen;
  final VoidCallback onSettings;
  final VoidCallback onOnion;
  final bool playing;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final duration = audioDuration != null
        ? audioDuration!.inMilliseconds / 1000
        : project.frameCount / project.fps;
    if (!open) {
      return Container(
        height: 46,
        decoration: BoxDecoration(
          color: C.panel,
          border: Border(top: BorderSide(color: C.hairline, width: 1)),
        ),
        child: Row(
          children: [
            const SizedBox(width: 4),
            IconButton(
              icon: Icon(Icons.keyboard_arrow_up, size: 20, color: C.muted),
              onPressed: onToggleOpen,
            ),
            Text(
              '${project.activeIndex + 1} / ${project.frameCount} ${t('帧')}',
              style: T.caption,
            ),
            const SizedBox(width: 8),
            Co2Chip(
              label: t('洋葱皮'),
              active: onion,
              onTap: onOnion,
            ),
            const Spacer(),
            _TimelineAction(
              icon: Icons.tune,
              label: t('帧设置'),
              onTap: () => onSettings(),
            ),
          _TimelineAction(icon: Icons.add, label: t('添加帧'), onTap: onAdd),
            const SizedBox(width: 6),
          ],
        ),
      );
    }
    return Container(
      height: 150,
      decoration: BoxDecoration(
        color: C.panel,
        border: Border(top: BorderSide(color: C.hairline, width: 1)),
      ),
      child: Column(
        children: [
          Expanded(
            child: Row(
              children: [
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Co2Chip(
              label: t('洋葱皮'),
              active: onion,
              onTap: onOnion,
            ),
          ),
          _TimelineAction(
              icon: Icons.tune,
              label: t('帧设置'),
              onTap: () => onSettings(),
            ),
          _TimelineAction(icon: Icons.add, label: t('添加帧'), onTap: onAdd),
          _TimelineAction(
            icon: Icons.copy_outlined,
            label: t('复制帧'),
            onTap: onDuplicate,
          ),
          _TimelineAction(
            icon: Icons.delete_outline,
            label: t('删除帧'),
            onTap: project.frameCount > 1 ? onDelete : null,
          ),
          const SizedBox(width: 4),
          Text(t('画面'), style: T.micro),
          const SizedBox(width: 4),
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              itemCount: project.frameCount,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final active = index == project.activeIndex;
                return Center(
                  child: _FrameTile(
                    controller: project.frames[index],
                    index: index,
                    active: active,
                    onTap: () => onSelect(index),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: Icon(Icons.keyboard_arrow_down, size: 20, color: C.muted),
            onPressed: onToggleOpen,
          ),
          const SizedBox(width: 4),
              ],
            ),
          ),
          _MarkerBar(project: project, duration: duration),
        ],
      ),
    );
  }
}

class _MarkerBar extends StatelessWidget {
  const _MarkerBar({required this.project, required this.duration});

  final AnimationProject project;
  final double duration;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 28,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          void addAt(Offset position) {
            if (width <= 0 || duration <= 0) return;
            project.addMarker(
              (position.dx / width).clamp(0.0, 1.0) * duration,
            );
          }

          void removeAt(Offset position) {
            if (width <= 0 || duration <= 0) return;
            project.removeMarkerNear(
              (position.dx / width).clamp(0.0, 1.0) * duration,
            );
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => addAt(d.localPosition),
            onLongPressStart: (d) => removeAt(d.localPosition),
            child: CustomPaint(
              size: Size(width, 28),
              painter: _MarkerPainter(
                markers: project.markers,
                duration: duration,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MarkerPainter extends CustomPainter {
  const _MarkerPainter({required this.markers, required this.duration});

  final List<double> markers;
  final double duration;

  @override
  void paint(Canvas canvas, Size size) {
    if (duration <= 0) return;
    final grid = Paint()
      ..color = C.hairlineSoft
      ..strokeWidth = 1;
    var second = 0;
    while (second <= duration) {
      final x = size.width * second / duration;
      canvas.drawLine(Offset(x, 2), Offset(x, size.height - 2), grid);
      second += 1;
    }
    final tick = Paint()
      ..color = C.accent
      ..strokeWidth = 2;
    for (final marker in markers) {
      final x = size.width * marker / duration;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), tick);
    }
  }

  @override
  bool shouldRepaint(_MarkerPainter old) =>
      old.duration != duration || old.markers.length != markers.length;
}

class _TimelineAction extends StatelessWidget {
  const _TimelineAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: true,
      enabled: onTap != null,
      child: SizedBox(
        width: 40,
        height: 48,
        child: PressScale(
          onTap: onTap,
          child: Center(
            child: Icon(
              icon,
              size: 20,
              color: onTap == null ? C.disabled : C.muted,
            ),
          ),
        ),
      ),
    );
  }
}


class _FrameTile extends StatefulWidget {
  const _FrameTile({
    required this.controller,
    required this.index,
    required this.active,
    required this.onTap,
  });

  final PaintController controller;
  final int index;
  final bool active;
  final VoidCallback onTap;

  @override
  State<_FrameTile> createState() => _FrameTileState();
}

class _FrameTileState extends State<_FrameTile> {
  Future<Uint8List?>? _thumb;
  Timer? _refresh;

  void _scheduleRefresh() {
    _refresh?.cancel();
    _refresh = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() {
        _thumb = widget.controller.thumbnailPng(maxWidth: 180);
      });
    });
  }

  @override
  void initState() {
    super.initState();
    _thumb = widget.controller.thumbnailPng(maxWidth: 180);
    widget.controller.addListener(_scheduleRefresh);
  }

  @override
  void dispose() {
    _refresh?.cancel();
    widget.controller.removeListener(_scheduleRefresh);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _FrameTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_scheduleRefresh);
      widget.controller.addListener(_scheduleRefresh);
    }
    if (oldWidget.index != widget.index ||
        oldWidget.controller != widget.controller) {
      _thumb = widget.controller.thumbnailPng(maxWidth: 180);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: widget.onTap,
      child: Container(
        width: 64,
        height: 84,
        decoration: BoxDecoration(
          color: C.field,
          borderRadius: BorderRadius.circular(M.rMd),
          border: Border.all(
            color: widget.active ? C.accent : C.hairlineSoft,
            width: widget.active ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FutureBuilder<Uint8List?>(
              future: _thumb,
              builder: (context, snapshot) {
                final bytes = snapshot.data;
                if (bytes == null) {
                  return Center(
                    child: Text('${widget.index + 1}', style: T.micro),
                  );
                }
                return Image.memory(bytes, fit: BoxFit.cover,
                    gaplessPlayback: true);
              },
            ),
            Positioned(
              left: 3,
              bottom: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0x99000000),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '${widget.index + 1}',
                  style: T.micro.copyWith(color: const Color(0xFFFFFFFF)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
