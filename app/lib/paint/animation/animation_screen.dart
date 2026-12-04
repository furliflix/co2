import 'dart:async';
import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:co2/i18n/i18n.dart';
import 'package:co2/ui_kit.dart';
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
import '../../platform_files.dart';
import '../engine/paint_controller.dart';
import 'animation_project.dart';
import 'animation_store.dart';
import '../ui/assist_sheet.dart';
import 'video_export.dart';

/// M1 手书动画编辑器：逐帧绘制、翻帧、播放。
///
/// 复用绘画工具与画布；时间线按剪辑软件的轨道/播放头组织。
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
        final index = _frameAtTick((seconds * _project.fps).floor());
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
    _holdTick = 0;
    _audio?.pause();
  }

  void _selectFrame(int index) {
    if (_playing) _togglePlay();
    _holdTick = 0;
    _viewport.live = null;
    _project.selectFrame(index);
  }

  int get _totalTicks {
    var ticks = 0;
    for (var i = 0; i < _project.frameCount; i++) {
      ticks += _project.holdFor(i);
    }
    return ticks;
  }

  int _tickOfFrame(int index) {
    var ticks = 0;
    for (var i = 0; i < index && i < _project.frameCount; i++) {
      ticks += _project.holdFor(i);
    }
    return ticks;
  }

  int _frameAtTick(int tick) {
    final total = _totalTicks;
    if (total <= 0) return 0;
    var t = tick % total;
    var acc = 0;
    for (var i = 0; i < _project.frameCount; i++) {
      acc += _project.holdFor(i);
      if (t < acc) return i;
    }
    return _project.frameCount - 1;
  }

  double get _playheadSeconds {
    final audio = _audio;
    if (_playing && audio != null) {
      return audio.position.inMilliseconds / 1000;
    }
    return (_tickOfFrame(_project.activeIndex) + _holdTick) / _project.fps;
  }

  double get _durationSeconds {
    final animation = _totalTicks / _project.fps;
    final audio = _audioDuration?.inMilliseconds;
    final audioSeconds = audio == null ? 0.0 : audio / 1000;
    return math.max(animation, audioSeconds);
  }

  void _seekTo(double seconds) {
    if (_playing) _stopPlayback();
    _holdTick = 0;
    final tick = (seconds * _project.fps).round();
    _viewport.live = null;
    _project.selectFrame(_frameAtTick(tick));
    setState(() {});
  }

  void _stepFrame(int delta) {
    if (_playing) _stopPlayback();
    final last = _project.frameCount - 1;
    _project.selectFrame((_project.activeIndex + delta).clamp(0, last));
    setState(() {});
  }

  void _cyclePlayMode() {
    _project.playMode = switch (_project.playMode) {
      PlayMode.loop => PlayMode.once,
      PlayMode.once => PlayMode.pingPong,
      PlayMode.pingPong => PlayMode.loop,
    };
    setState(() {});
  }

  void _addMarker() {
    _project.addMarker(_playheadSeconds);
    setState(() {});
  }

  Future<void> _editHold(int index) async {
    var hold = _project.holdFor(index);
    final picked = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(t('停留帧'), style: T.title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('第 {n} 帧', {'n': '${index + 1}'}), style: T.caption),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final value in const [1, 2, 3, 4, 6, 8, 12])
                    Co2Chip(
                      label: '$value',
                      active: hold == value,
                      onTap: () => setDialog(() => hold = value),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(t('取消'), style: T.label.copyWith(color: C.ink)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, hold),
              child: Text(t('完成'), style: T.label.copyWith(color: C.accent)),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    _project.setHold(index, picked);
    setState(() {});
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
                      borderRadius: BorderRadius.circular(M.rSm),
                      border: Border.all(color: C.hairline, width: 1),
                    ),
                    child: Icon(
                      Icons.fullscreen_exit,
                      size: 20,
                      color: C.muted,
                    ),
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
    final hideReference = _playing && level.hidesReferenceDuringPlayback;
    return Scaffold(
      backgroundColor: C.ground,
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              fps: _project.fps,
              canUndo: _project.controller.canUndo,
              canRedo: _project.controller.canRedo,
              onBack: () => Navigator.of(context).maybePop(),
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
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CanvasView(
                      controller: _project.controller,
                      viewport: _viewport,
                      tool: _tool,
                      fitBottomInset: showBrush ? 60 : 0,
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
            AnimatedBuilder(
              animation: _project,
              builder: (context, _) => ToolBar(
                tool: _tool,
                color: _project.controller.brush.color,
                onTool: (tool) {
                  setState(() => _tool = tool);
                  final controller = _project.controller;
                  controller.setBrush(controller.brush.copyWith(
                    erase: tool == PaintTool.eraser,
                  ));
                },
                onColor: _openColor,
                onTools: () => showToolSheet(
                  context,
                  _project.controller,
                  onSelection: () => setState(() => _tool = PaintTool.select),
                ),
              ),
            ),
            _EditorTimeline(
              project: _project,
              audioDuration: _audioDuration,
              open: _timelineOpen,
              playing: _playing,
              onion: _onion,
              playheadSeconds: _playheadSeconds,
              durationSeconds: _durationSeconds,
              onToggleOpen: () =>
                  setState(() => _timelineOpen = !_timelineOpen),
              onPlayPause: _togglePlay,
              onPrevFrame: () => _stepFrame(-1),
              onNextFrame: () => _stepFrame(1),
              onSeek: _seekTo,
              onSelectFrame: _selectFrame,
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
              onHold: _editHold,
              onOnion: () => setState(() => _onion = !_onion),
              onSettings: _openFrameSettings,
              onImportAudio: _importAudio,
              onAddMarker: _addMarker,
              onRemoveMarker: (seconds) {
                _project.removeMarkerNear(seconds);
                setState(() {});
              },
              onCycleMode: _cyclePlayMode,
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
      useSafeArea: true,
      backgroundColor: C.panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(M.rSm)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(t('导出与工程'), style: T.title)),
                SizedBox(
                  width: 36,
                  height: 36,
                  child: PressScale(
                    onTap: () => Navigator.pop(sheetContext),
                    child: Center(
                      child: Icon(Icons.close, size: 18, color: C.muted),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.55,
              children: [
                _ProjectAction(
                  icon: Icons.save_outlined,
                  label: t('保存工程'),
                  onTap: () => Navigator.pop(sheetContext, 'save'),
                ),
                _ProjectAction(
                  icon: Icons.folder_open,
                  label: t('打开工程'),
                  onTap: () => Navigator.pop(sheetContext, 'open'),
                ),
                _ProjectAction(
                  icon: Icons.music_note_outlined,
                  label: t('导入音频'),
                  onTap: () => Navigator.pop(sheetContext, 'audio'),
                ),
                _ProjectAction(
                  icon: Icons.image_outlined,
                  label: t('参考序列'),
                  onTap: () => Navigator.pop(sheetContext, 'ref'),
                ),
                _ProjectAction(
                  icon: Icons.photo_library_outlined,
                  label: t('序列帧'),
                  onTap: () => Navigator.pop(sheetContext, 'zip'),
                ),
                _ProjectAction(
                  icon: Icons.gif_box_outlined,
                  label: 'GIF',
                  onTap: () => Navigator.pop(sheetContext, 'gif'),
                ),
                _ProjectAction(
                  icon: Icons.animation,
                  label: 'APNG',
                  onTap: () => Navigator.pop(sheetContext, 'apng'),
                ),
                _ProjectAction(
                  icon: Icons.movie_outlined,
                  label: t('导出视频'),
                  onTap: () => Navigator.pop(sheetContext, 'mp4'),
                ),
                _ProjectAction(
                  icon: Icons.fullscreen,
                  label: t('沉浸模式'),
                  onTap: () => Navigator.pop(sheetContext, 'immersive'),
                ),
              ],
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
    } else if (action == 'apng') {
      final bytes = await AnimationStore.apngBytes(_project);
      if (bytes == null || !mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              name: 'animation.apng',
              mimeType: 'image/apng',
            ),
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
      if (isHarmony) {
        await PlatformFiles.saveBytes(bytes, 'frames.zip');
        if (mounted) _toast(t('已保存序列帧'));
        return;
      }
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

  String _audioName(List<int> bytes) {
    if (bytes.length > 4) {
      final head = String.fromCharCodes(bytes.take(4));
      if (head == 'RIFF') return 'audio.wav';
      if (head == 'OggS') return 'audio.ogg';
      if (head == 'fLaC') return 'audio.flac';
      if (head.length >= 3 && bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33) {
        return 'audio.mp3';
      }
      if (bytes.length > 8) {
        final ftyp = String.fromCharCodes(bytes.skip(4).take(4));
        if (ftyp == 'ftyp') return 'audio.m4a';
      }
    }
    return 'audio.mp3';
  }

  Future<void> _importReference() async {
    try {
      final bytes = await PlatformFiles.pickBytes(
        const ['png', 'jpg', 'jpeg', 'webp'],
      );
      if (bytes == null) return;
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final images = <ui.Image>[frame.image];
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
      final bytes = await PlatformFiles.pickBytes(
        const ['mp3', 'm4a', 'wav', 'aac', 'ogg'],
      );
      if (bytes == null) return;
      final name = _audioName(bytes);
      _project.setAudio(bytes, name);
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
      final bytes = await PlatformFiles.pickBytes(const ['co2m']);
      if (bytes == null) return;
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
                    child: Text(
                      t('背景色'),
                      style: T.micro.copyWith(color: C.disabled),
                    ),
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
                      onChanged: (v) =>
                          setSheet(() => _project.onionBefore = v.round()),
                    ),
                  ),
                  SizedBox(
                    width: 20,
                    child: Text('${_project.onionBefore}', style: T.value),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(width: 28, child: Text(t('后'), style: T.caption)),
                  Expanded(
                    child: Co2Slider(
                      value: _project.onionAfter.toDouble(),
                      min: 0,
                      max: 3,
                      onChanged: (v) =>
                          setSheet(() => _project.onionAfter = v.round()),
                    ),
                  ),
                  SizedBox(
                    width: 20,
                    child: Text('${_project.onionAfter}', style: T.value),
                  ),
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
                    child: Text(
                      '${(_project.onionOpacity * 100).round()}%',
                      style: T.value,
                    ),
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
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message, style: T.body)));
  }
}

class _ProjectAction extends StatelessWidget {
  const _ProjectAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: C.field,
          borderRadius: BorderRadius.circular(M.rMd),
          border: Border.all(color: C.hairlineSoft, width: 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: C.ink),
            const SizedBox(height: 6),
            Text(
              label,
              style: T.micro.copyWith(color: C.ink),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.fps,
    required this.canUndo,
    required this.canRedo,
    required this.onBack,
    required this.onUndo,
    required this.onRedo,
    required this.onLayers,
    required this.onMore,
  });

  final int fps;
  final bool canUndo;
  final bool canRedo;
  final VoidCallback onBack;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onLayers;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: M.topBar,
      padding: const EdgeInsets.only(right: 6),
      decoration: BoxDecoration(
        color: C.chrome,
        border: Border(bottom: BorderSide(color: C.chromeHairline, width: 1)),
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
          Expanded(
            child: Text(
              '${t('动画')} · $fps fps',
              style: T.label.copyWith(color: C.onChrome),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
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
          _Action(icon: Icons.more_vert, label: t('更多'), onTap: onMore),
          const SizedBox(width: 2),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tint = onTap == null ? C.chromeDisabled : C.onChrome;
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

/// 剪辑软件式时间线：传输条、全局进度、刻度尺、画面/音频轨道和播放头。
class _EditorTimeline extends StatefulWidget {
  const _EditorTimeline({
    required this.project,
    required this.audioDuration,
    required this.open,
    required this.playing,
    required this.onion,
    required this.playheadSeconds,
    required this.durationSeconds,
    required this.onToggleOpen,
    required this.onPlayPause,
    required this.onPrevFrame,
    required this.onNextFrame,
    required this.onSeek,
    required this.onSelectFrame,
    required this.onAdd,
    required this.onDuplicate,
    required this.onDelete,
    required this.onHold,
    required this.onOnion,
    required this.onSettings,
    required this.onImportAudio,
    required this.onAddMarker,
    required this.onRemoveMarker,
    required this.onCycleMode,
  });

  final AnimationProject project;
  final Duration? audioDuration;
  final bool open;
  final bool playing;
  final bool onion;
  final double playheadSeconds;
  final double durationSeconds;
  final VoidCallback onToggleOpen;
  final VoidCallback onPlayPause;
  final VoidCallback onPrevFrame;
  final VoidCallback onNextFrame;
  final ValueChanged<double> onSeek;
  final ValueChanged<int> onSelectFrame;
  final VoidCallback onAdd;
  final Future<void> Function() onDuplicate;
  final VoidCallback onDelete;
  final ValueChanged<int> onHold;
  final VoidCallback onOnion;
  final VoidCallback onSettings;
  final VoidCallback onImportAudio;
  final VoidCallback onAddMarker;
  final ValueChanged<double> onRemoveMarker;
  final VoidCallback onCycleMode;

  @override
  State<_EditorTimeline> createState() => _EditorTimelineState();
}

class _EditorTimelineState extends State<_EditorTimeline> {
  static const double _pxPerTick = 44;
  static const double _rulerHeight = 20;
  static const double _videoHeight = 56;
  static const double _audioTop = 80;
  static const double _audioHeight = 22;
  static const double _trackHeight = 104;

  final ScrollController _scroll = ScrollController();

  int get _totalTicks {
    var ticks = 0;
    for (var i = 0; i < widget.project.frameCount; i++) {
      ticks += widget.project.holdFor(i);
    }
    return ticks;
  }

  @override
  void didUpdateWidget(covariant _EditorTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.open) return;
    if (oldWidget.playheadSeconds != widget.playheadSeconds ||
        oldWidget.project.activeIndex != widget.project.activeIndex) {
      _follow();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _follow() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final x = widget.playheadSeconds * widget.project.fps * _pxPerTick;
      final offset = _scroll.offset;
      final viewport = _scroll.position.viewportDimension;
      if (x < offset + 8 || x > offset + viewport - 28) {
        final target = (x - viewport * 0.25).clamp(
          0.0,
          _scroll.position.maxScrollExtent,
        );
        _scroll.animateTo(
          target,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.open) return _collapsed();
    final project = widget.project;
    final fps = project.fps;
    final audioTicks = widget.audioDuration == null
        ? 0
        : (widget.audioDuration!.inMilliseconds / 1000 * fps).ceil();
    final contentTicks = math.max(_totalTicks, audioTicks);
    final playheadX = widget.playheadSeconds * fps * _pxPerTick;

    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: C.panel,
        border: Border(top: BorderSide(color: C.hairline, width: 1)),
      ),
      child: Column(
        children: [
          _transport(fps),
          _actions(),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 3),
            child: _Minimap(
              progress: widget.durationSeconds <= 0
                  ? 0
                  : (widget.playheadSeconds / widget.durationSeconds).clamp(
                      0.0,
                      1.0,
                    ),
              markers: project.markers,
              duration: widget.durationSeconds,
              onSeek: widget.onSeek,
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final scrollWidth = math.max(1.0, constraints.maxWidth - 56);
                final contentWidth = math.max(
                  scrollWidth,
                  contentTicks * _pxPerTick + 48,
                );
                return Row(
                  children: [
                    SizedBox(
                      width: 56,
                      child: Column(
                        children: [
                          const SizedBox(height: _rulerHeight),
                          SizedBox(
                            height: _videoHeight,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                t('画面'),
                                style: T.micro.copyWith(color: C.muted),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            height: _audioHeight,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.music_note_outlined,
                                  size: 12,
                                  color: project.hasAudio
                                      ? C.accent
                                      : C.disabled,
                                ),
                                const SizedBox(width: 2),
                                Expanded(
                                  child: Text(
                                    t('音频'),
                                    style: T.micro.copyWith(color: C.muted),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _scroll,
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: contentWidth,
                          height: _trackHeight,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: Container(
                                  color: C.field.withValues(alpha: 0.45),
                                ),
                              ),
                              Positioned(
                                left: 0,
                                right: 0,
                                top: 0,
                                height: _rulerHeight,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTapDown: (details) => widget.onSeek(
                                    _secondsAt(details.localPosition.dx, fps),
                                  ),
                                  onHorizontalDragUpdate: (details) =>
                                      widget.onSeek(
                                        _secondsAt(
                                          details.localPosition.dx,
                                          fps,
                                        ),
                                      ),
                                  onLongPressStart: (details) =>
                                      widget.onRemoveMarker(
                                        _secondsAt(
                                          details.localPosition.dx,
                                          fps,
                                        ),
                                      ),
                                  child: CustomPaint(
                                    painter: _RulerPainter(
                                      ticks: contentTicks,
                                      fps: fps,
                                      pxPerTick: _pxPerTick,
                                      markers: project.markers,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 0,
                                top: _rulerHeight,
                                height: _videoHeight,
                                child: Row(
                                  children: [
                                    for (var i = 0; i < project.frameCount; i++)
                                      SizedBox(
                                        width: project.holdFor(i) * _pxPerTick,
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            right: 1,
                                          ),
                                          child: _FrameTile(
                                            controller: project.frames[i],
                                            index: i,
                                            hold: project.holdFor(i),
                                            active: i == project.activeIndex,
                                            width:
                                                project.holdFor(i) * _pxPerTick,
                                            height: _videoHeight,
                                            onTap: () =>
                                                widget.onSelectFrame(i),
                                            onLongPress: () => widget.onHold(i),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Positioned(
                                left: 0,
                                top: _audioTop,
                                height: _audioHeight,
                                width: contentWidth,
                                child: _audioBar(contentTicks, audioTicks, fps),
                              ),
                              for (final marker in project.markers)
                                Positioned(
                                  left: marker * fps * _pxPerTick,
                                  top: _rulerHeight,
                                  height: _videoHeight + _audioHeight + 4,
                                  width: 1,
                                  child: Container(
                                    color: C.accent.withValues(alpha: 0.45),
                                  ),
                                ),
                              Positioned(
                                left: playheadX - 1,
                                top: 0,
                                height: _trackHeight,
                                width: 2,
                                child: Container(color: C.accent),
                              ),
                              Positioned(
                                left: playheadX - 7,
                                top: 0,
                                child: Icon(
                                  Icons.arrow_drop_down,
                                  size: 14,
                                  color: C.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  double _secondsAt(double x, int fps) {
    final seconds = x / _pxPerTick / fps;
    return seconds.clamp(0.0, widget.durationSeconds);
  }

  Widget _audioBar(int contentTicks, int audioTicks, int fps) {
    final project = widget.project;
    final hasAudio = project.hasAudio;
    return Container(
      margin: const EdgeInsets.only(top: 2, bottom: 2),
      decoration: BoxDecoration(
        color: C.field,
        borderRadius: BorderRadius.circular(M.rXs),
        border: Border.all(color: C.hairlineSoft, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (hasAudio)
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: audioTicks * _pxPerTick,
              child: ColoredBox(color: C.accent.withValues(alpha: 0.16)),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                Icon(
                  Icons.graphic_eq,
                  size: 12,
                  color: hasAudio ? C.accent : C.disabled,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    hasAudio ? (project.audioName ?? t('音频')) : t('未导入音频'),
                    style: T.micro,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!hasAudio)
                  PressScale(
                    onTap: widget.onImportAudio,
                    child: Text(
                      t('导入'),
                      style: T.micro.copyWith(color: C.accent),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _collapsed() {
    final project = widget.project;
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: C.panel,
        border: Border(top: BorderSide(color: C.hairline, width: 1)),
      ),
      child: Row(
        children: [
          _TimelineAction(
            icon: widget.playing ? Icons.pause : Icons.play_arrow,
            label: widget.playing ? t('暂停') : t('播放'),
            onTap: widget.onPlayPause,
            color: C.accent,
          ),
          const SizedBox(width: 4),
          Text(
            '${_timecode(widget.playheadSeconds, project.fps)} / '
            '${_timecode(widget.durationSeconds, project.fps)}',
            style: T.caption,
          ),
          const Spacer(),
          Text(
            '${project.activeIndex + 1} / ${project.frameCount} ${t('帧')}',
            style: T.micro,
          ),
          const SizedBox(width: 4),
          _TimelineAction(
            icon: Icons.expand_less,
            label: t('展开时间线'),
            onTap: widget.onToggleOpen,
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _transport(int fps) {
    final project = widget.project;
    return SizedBox(
      height: 42,
      child: Row(
        children: [
          const SizedBox(width: 4),
          _TransportButton(
            icon: Icons.skip_previous,
            label: t('上一帧'),
            onTap: widget.onPrevFrame,
          ),
          SizedBox(
            width: 40,
            height: 40,
            child: PressScale(
              onTap: widget.onPlayPause,
              child: Container(
                decoration: BoxDecoration(
                  color: C.accent,
                  borderRadius: BorderRadius.circular(M.rSm),
                ),
                child: Icon(
                  widget.playing ? Icons.pause : Icons.play_arrow,
                  size: 22,
                  color: C.onAccent,
                ),
              ),
            ),
          ),
          _TransportButton(
            icon: Icons.skip_next,
            label: t('下一帧'),
            onTap: widget.onNextFrame,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '${_timecode(widget.playheadSeconds, fps)}'
                ' / ${_timecode(widget.durationSeconds, fps)}',
                style: T.caption.copyWith(color: C.ink),
                maxLines: 1,
              ),
            ),
          ),
          _TimelineAction(
            icon: switch (project.playMode) {
              PlayMode.loop => Icons.repeat,
              PlayMode.once => Icons.arrow_right_alt,
              PlayMode.pingPong => Icons.swap_horiz,
            },
            label: switch (project.playMode) {
              PlayMode.loop => t('循环'),
              PlayMode.once => t('一次'),
              PlayMode.pingPong => t('往返'),
            },
            onTap: widget.onCycleMode,
            color: C.accent,
          ),
          Text('$fps fps', style: T.micro),
          _TimelineAction(
            icon: Icons.expand_more,
            label: t('收起时间线'),
            onTap: widget.onToggleOpen,
          ),
          const SizedBox(width: 2),
        ],
      ),
    );
  }

  Widget _actions() {
    return SizedBox(
      height: 38,
      child: Row(
        children: [
          const SizedBox(width: 6),
          _TimelineAction(
            icon: Icons.add,
            label: t('添加帧'),
            onTap: widget.onAdd,
          ),
          _TimelineAction(
            icon: Icons.copy_outlined,
            label: t('复制帧'),
            onTap: () => widget.onDuplicate(),
          ),
          _TimelineAction(
            icon: Icons.delete_outline,
            label: t('删除帧'),
            onTap: widget.project.frameCount > 1 ? widget.onDelete : null,
          ),
          _TimelineAction(
            icon: Icons.hourglass_empty,
            label: t('停留帧'),
            onTap: () => widget.onHold(widget.project.activeIndex),
          ),
          _TimelineAction(
            icon: Icons.filter_none,
            label: t('洋葱皮'),
            onTap: widget.onOnion,
            color: widget.onion ? C.accent : null,
          ),
          _TimelineAction(
            icon: Icons.flag_outlined,
            label: t('添加标记'),
            onTap: widget.onAddMarker,
          ),
          _TimelineAction(
            icon: Icons.music_note_outlined,
            label: t('导入音频'),
            onTap: widget.onImportAudio,
          ),
          _TimelineAction(
            icon: Icons.tune,
            label: t('帧设置'),
            onTap: widget.onSettings,
          ),
        ],
      ),
    );
  }
}

String _timecode(double seconds, int fps) {
  final total = seconds.isFinite && seconds > 0 ? seconds : 0.0;
  final whole = total.floor();
  final frames = ((total - whole) * fps).floor().clamp(0, fps - 1);
  final minutes = whole ~/ 60;
  final secs = whole % 60;
  return '$minutes:${secs.toString().padLeft(2, '0')}'
      '.${frames.toString().padLeft(2, '0')}';
}

class _TransportButton extends StatelessWidget {
  const _TransportButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        button: true,
        child: SizedBox(
          width: 40,
          height: 40,
          child: PressScale(
            onTap: onTap,
            child: Center(child: Icon(icon, size: 22, color: C.ink)),
          ),
        ),
      ),
    );
  }
}

class _TimelineAction extends StatelessWidget {
  const _TimelineAction({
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
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        button: true,
        enabled: onTap != null,
        child: SizedBox(
          width: 40,
          height: 38,
          child: PressScale(
            onTap: onTap,
            child: Center(child: Icon(icon, size: 20, color: tint)),
          ),
        ),
      ),
    );
  }
}

class _Minimap extends StatelessWidget {
  const _Minimap({
    required this.progress,
    required this.markers,
    required this.duration,
    required this.onSeek,
  });

  final double progress;
  final List<double> markers;
  final double duration;
  final ValueChanged<double> onSeek;

  void _seek(Offset position, double width) {
    if (width <= 0) return;
    onSeek((position.dx / width).clamp(0.0, 1.0) * duration);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 8,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) => _seek(details.localPosition, width),
            onHorizontalDragUpdate: (details) =>
                _seek(details.localPosition, width),
            child: CustomPaint(
              painter: _MinimapPainter(
                progress: progress,
                markers: duration <= 0
                    ? const []
                    : [for (final m in markers) m / duration],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MinimapPainter extends CustomPainter {
  const _MinimapPainter({required this.progress, required this.markers});

  final double progress;
  final List<double> markers;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, radius),
      Paint()..color = C.hairlineSoft,
    );
    if (progress > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width * progress, size.height),
          radius,
        ),
        Paint()..color = C.accent,
      );
    }
    for (final marker in markers) {
      final x = size.width * marker.clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(x, size.height / 2),
        2.5,
        Paint()..color = C.muted,
      );
    }
  }

  @override
  bool shouldRepaint(_MinimapPainter old) =>
      old.progress != progress || old.markers.length != markers.length;
}

class _RulerPainter extends CustomPainter {
  const _RulerPainter({
    required this.ticks,
    required this.fps,
    required this.pxPerTick,
    required this.markers,
  });

  final int ticks;
  final int fps;
  final double pxPerTick;
  final List<double> markers;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = C.hairlineSoft
      ..strokeWidth = 1;
    final second = Paint()
      ..color = C.hairline
      ..strokeWidth = 1;
    for (var tick = 0; tick <= ticks; tick++) {
      final x = tick * pxPerTick;
      if (x > size.width) break;
      final isSecond = tick % fps == 0;
      canvas.drawLine(
        Offset(x, isSecond ? 2 : size.height - 5),
        Offset(x, size.height),
        isSecond ? second : grid,
      );
      if (isSecond) {
        final label =
            '${tick ~/ fps ~/ 60}:'
            '${(tick ~/ fps % 60).toString().padLeft(2, '0')}';
        final painter = TextPainter(
          text: TextSpan(
            text: label,
            style: T.micro.copyWith(color: C.muted),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(canvas, Offset(x + 3, 2));
      }
    }
    final markerPaint = Paint()..color = C.accent;
    for (final marker in markers) {
      final x = marker * fps * pxPerTick;
      if (x < 0 || x > size.width) continue;
      final path = Path()
        ..moveTo(x - 3, 0)
        ..lineTo(x + 3, 0)
        ..lineTo(x, 6)
        ..close();
      canvas.drawPath(path, markerPaint);
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.ticks != ticks ||
      old.fps != fps ||
      old.pxPerTick != pxPerTick ||
      old.markers.length != markers.length;
}

class _FrameTile extends StatefulWidget {
  const _FrameTile({
    required this.controller,
    required this.index,
    required this.hold,
    required this.active,
    required this.width,
    required this.height,
    required this.onTap,
    required this.onLongPress,
  });

  final PaintController controller;
  final int index;
  final int hold;
  final bool active;
  final double width;
  final double height;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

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
      onLongPress: widget.onLongPress,
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: C.field,
          borderRadius: BorderRadius.circular(M.rSm),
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
                return Image.memory(
                  bytes,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                );
              },
            ),
            Positioned(
              left: 3,
              top: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0x99000000),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: Text(
                  '${widget.index + 1}',
                  style: T.micro.copyWith(color: const Color(0xFFFFFFFF)),
                ),
              ),
            ),
            if (widget.hold > 1)
              Positioned(
                right: 3,
                bottom: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x99000000),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Text(
                    '×${widget.hold}',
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
