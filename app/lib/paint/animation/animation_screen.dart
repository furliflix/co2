import 'dart:async';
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
import '../ui/brush_settings_sheet.dart';
import '../ui/canvas_view.dart';
import '../ui/color_sheet.dart';
import '../ui/layers_sheet.dart';
import '../ui/press_scale.dart';
import '../ui/tool_bar.dart';
import 'animation_codec.dart';
import 'audio_url.dart';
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
          _project.nextFrame();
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
                      referenceImage: hideReference
                          ? null
                          : _project.activeReference,
                      suppressEffects:
                          _playing && level.pausesEffectsDuringPlayback,
                      onion: hideOnion || !_onion || _project.frameCount < 2
                          ? const []
                          : [
                              if (_project.activeIndex > 0)
                                (
                                  controller:
                                      _project.frames[_project.activeIndex - 1],
                                  tint: const Color(0xFFFF453A),
                                ),
                              if (_project.activeIndex + 1 < _project.frameCount)
                                (
                                  controller:
                                      _project.frames[_project.activeIndex + 1],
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
    if (action == 'mp4') {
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
    required this.playing,
    required this.onSelect,
    required this.onAdd,
    required this.onDuplicate,
    required this.onDelete,
  });

  final AnimationProject project;
  final Duration? audioDuration;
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
    return Container(
      height: 104,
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
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              itemCount: project.frameCount,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final active = index == project.activeIndex;
                return Center(
                  child: PressScale(
                    onTap: () => onSelect(index),
                    child: Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active ? C.accent : C.field,
                        borderRadius: BorderRadius.circular(M.rMd),
                        border: Border.all(
                          color: active ? C.accent : C.hairlineSoft,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        '${index + 1}',
                        style: T.value.copyWith(
                          color: active
                              ? const Color(0xFFFFFFFF)
                              : C.muted,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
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
