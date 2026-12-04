import 'dart:async';
import 'dart:math' as math;

import 'package:co2/i18n/i18n.dart';
import 'package:flutter/foundation.dart';
import 'package:co2/ui_kit.dart';
import 'package:share_plus/share_plus.dart';

import '../design/co2_colors.dart';
import '../design/layout_prefs.dart';
import '../design/performance_prefs.dart';
import '../ui_scope.dart';
import 'document/document_codec.dart';
import 'document/document_store.dart';
import 'animation/video_export.dart';
import 'timelapse/timelapse_recorder.dart';
import '../design/co2_metrics.dart';
import '../design/co2_type.dart';
import 'abr/abr_loader.dart';
import 'abr/abr_parser.dart';
import 'brush_store.dart';
import 'engine/canvas_viewport.dart';
import 'color_memory.dart';
import 'engine/paint_controller.dart';
import 'model/brush.dart';
import 'model/custom_brush.dart';
import 'model/liquify.dart';
import 'model/selection.dart';
import 'model/paint_tool.dart';
import 'model/text_op.dart';
import '../platform_files.dart';
import 'ui/adjust_sheet.dart';
import 'ui/assist_sheet.dart';
import 'ui/brush_dock.dart';
import 'ui/co2_chip.dart';
import 'ui/co2_slider.dart';
import 'ui/layer_filters_sheet.dart';
import 'ui/eraser_icon.dart';
import 'ui/brush_drawer.dart';
import 'ui/brush_maker_sheet.dart';
import 'ui/brush_settings_sheet.dart';
import 'ui/canvas_view.dart';
import 'ui/color_sheet.dart';
import 'ui/effects_sheet.dart';
import 'ui/export_sheet.dart';
import 'ui/layers_sheet.dart';
import 'ui/more_sheet.dart';
import 'ui/paint_stats_hud.dart';
import 'ui/press_scale.dart';
import 'ui/sheet_title_bar.dart';
import 'ui/text_sheet.dart';
import 'ui/tool_bar.dart';
import 'ui/top_bar.dart';

class PaintScreen extends StatefulWidget {
  const PaintScreen({
    super.key,
    this.canvasSize = const Size(1080, 1440),
    this.title = '未命名作品',
    this.initial,
    this.documentPath,
  });

  final Size canvasSize;
  final String title;
  final DecodedDocument? initial;
  final String? documentPath;

  @override
  State<PaintScreen> createState() => _PaintScreenState();
}

class _PaintScreenState extends State<PaintScreen> with WidgetsBindingObserver {
  late final PaintController _controller = widget.initial == null
      ? PaintController(canvasSize: widget.canvasSize)
      : PaintController.fromDecoded(widget.initial!);

  String? _documentPath;
  bool _canPop = false;
  bool _closing = false;

  /// 保存串行化：后一次保存等前一次写完，返回时不会和自动保存抢同一个文件。
  Future<bool> _saveChain = Future.value(true);

  String? _saveAsName;

  String get _documentName =>
      _saveAsName ?? widget.initial?.name ?? widget.title;
  late final CanvasViewport _viewport = CanvasViewport();

  PaintTool _tool = PaintTool.brush;
  BrushType _brushType = BrushType.pen;
  bool _importing = false;
  bool _libraryOpen = false;
  bool _immersive = false;
  SelectionShape _selectShape = SelectionShape.lasso;
  String? _edgeHint;
  Timer? _edgeTimer;
  Timer? _autosaveTimer;
  TimelapseRecorder? _recorder;

  double get _dockInset {
    switch (_tool) {
      case PaintTool.brush:
        return 60;
      case PaintTool.eraser:
        return 56;
      case PaintTool.fill:
        return 104;
      case PaintTool.eyedropper:
      case PaintTool.pan:
      case PaintTool.select:
        return 0;
      case PaintTool.text:
        return 64;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _documentPath = widget.documentPath;
    _controller.addListener(_scheduleAutosave);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        // 后台化时落盘：系统随时可能杀掉进程，这是最后一道保险。
        _save(silent: true);
      case AppLifecycleState.resumed:
        // 回前台强制重绘一帧，避免复用的渲染表面停留在旧内容。
        _viewport.notify();
      case AppLifecycleState.inactive:
        break;
    }
  }

  /// 停笔几秒后自动落盘；只在已经有过保存路径的作品上生效。
  ///
  /// 浏览器端保存会弹分享面板，不能静默触发，所以网页版仍只靠手动保存。
  void _scheduleAutosave() {
    if (kIsWeb || _closing) return;
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) _save(silent: true);
    });
  }

  /// 保存成 .co2。第一次保存时生成文件名，之后覆盖同一个文件。
  ///
  /// 保存排队执行，避免自动保存和手动保存同时写同一个文件。
  /// 失败必须让用户看见——静默失败等于作品凭空消失。
  Future<bool> _save({bool silent = false}) {
    final next = _saveChain.then((_) => _writeDocument(silent: silent));
    _saveChain = next;
    return next;
  }

  Future<void> _saveAs() async {
    final input = TextEditingController(text: _documentName);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t('另存为'), style: T.title),
        content: TextField(
          controller: input,
          autofocus: true,
          style: T.body,
          decoration: InputDecoration(hintText: t('文件名')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t('取消'), style: T.label.copyWith(color: C.ink)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, input.text),
            child: Text(t('保存'), style: T.label.copyWith(color: C.accent)),
          ),
        ],
      ),
    );
    input.dispose();
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty || !mounted) return;
    setState(() {
      _saveAsName = trimmed;
      _documentPath = null;
    });
    await _save();
  }

  Future<bool> _writeDocument({required bool silent}) async {
    try {
      final bytes = await DocumentCodec.encode(_controller, name: _documentName);

      if (kIsWeb) {
        // 浏览器没有可写目录：走系统分享，用户存到「文件」即可。
        final now = DateTime.now();
        String two(int value) => value.toString().padLeft(2, '0');
        final safe = _documentName
            .replaceAll(RegExp(r'[^\w\u4e00-\u9fa5-]'), '_');
        final name = '$safe-${now.year}${two(now.month)}${two(now.day)}'
            '-${two(now.hour)}${two(now.minute)}.co2';
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                bytes,
                mimeType: 'application/octet-stream',
                name: name,
              ),
            ],
            text: 'Canvas of Our Own',
          ),
        );
        return true;
      }

      final path = _documentPath ??= await DocumentStore.newPath(_documentName);
      await DocumentStore.write(path, bytes);
      final thumb = await _controller.thumbnailPng();
      if (thumb != null) await DocumentStore.writeThumb(path, thumb);
      if (!silent) _toast(t('已保存'));
      return true;
    } catch (error) {
      debugPrint('CO2 保存失败：$error');
      _toast(t('保存失败：{error}', {'error': '$error'}));
      return false;
    }
  }

  /// 先保存再退出。
  ///
  /// 不能直接 maybePop：PopScope 的 canPop 是 false 时会把这次 pop 再次拦下来，
  /// 又回到这里，形成死循环。所以保存完先放开 canPop，再 pop。
  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    _autosaveTimer?.cancel();
    await _save(silent: true);
    if (!mounted) return;
    setState(() => _canPop = true);
    Navigator.of(context).pop();
  }

  void _showEdge(String text) {
    _edgeTimer?.cancel();
    setState(() => _edgeHint = text);
    _edgeTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _edgeHint = null);
    });
  }

  @override
  void dispose() {
    _edgeTimer?.cancel();
    _autosaveTimer?.cancel();
    _recorder?.dispose();
    _controller.removeListener(_scheduleAutosave);
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    _viewport.dispose();
    super.dispose();
  }

  void _selectTool(PaintTool tool) {
    if (_controller.liquifyActive) _controller.exitLiquify();
    if (tool == PaintTool.text) {
      setState(() {
        _tool = tool;
        _libraryOpen = false;
      });
      return;
    }
    setState(() {
      _tool = tool;
      _libraryOpen = false;
    });
    final erasing = tool == PaintTool.eraser;
    _controller.setBrush(_controller.brush.copyWith(
      erase: erasing,
      // 橡皮固定用软圆笔尖，界面上的笔尖选择留给画笔。
      type: erasing ? BrushType.brush : _brushType,
    ));
  }

  void _selectBrushType(BrushType type) {
    setState(() {
      _brushType = type;
      _libraryOpen = false;
    });
    _controller.setType(type);
  }

  void _selectTip(BrushTip tip) {
    setState(() {
      _brushType = BrushType.custom;
      _libraryOpen = false;
    });
    _controller.setTip(tip);
  }

  Future<void> _openLayers() => showLayersSheet(context, _controller);

  Future<void> _openTools() => showToolSheet(
        context,
        _controller,
        onSelection: () {
          if (!mounted) return;
          setState(() => _tool = PaintTool.select);
        },
        onText: _startText,
        onLiquify: () {
          if (!mounted) return;
          _controller.enterLiquify();
          setState(() {});
        },
        onSmudge: () {
          if (!mounted) return;
          _controller.enterSmudge();
          setState(() {});
        },
        onTransform: _startTransform,
        onEffects: () => showEffectsSheet(context, _controller),
        onAdjust: () => showAdjustSheet(context, _controller),
        onLayerFilters: () => showLayerFiltersSheet(context, _controller),
        viewport: _viewport,
      );

  Future<void> _startText({Offset? at, TextOp? initial}) async {
    if (initial != null) {
      _controller.selectText(initial);
      setState(() => _tool = PaintTool.text);
    }
    final result = await showTextSheet(
      context,
      canvasSize: widget.canvasSize,
      color: _controller.brush.color,
      initial: initial,
      at: at,
      onDelete: initial == null ? null : () => _controller.deleteText(initial),
    );
    if (!mounted) return;
    if (result != null) {
      if (initial == null) {
        _controller.addText(result);
      } else {
        _controller.updateText(initial, result);
      }
      setState(() => _tool = PaintTool.text);
    }
  }

  /// 打开一个 .co2。手机上用于导入分享来的文档，web 上用于从「文件」重开。
  Future<void> _openDocument() async {
    try {
      final bytes = await PlatformFiles.pickBytes(const ['co2']);
      if (bytes == null) return;
      final document = await DocumentCodec.decode(bytes);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PaintScreen(
            initial: document,
            title: document.name,
          ),
        ),
      );
    } catch (error) {
      _toast(t('打开失败：{error}', {'error': '$error'}));
    }
  }

  Future<void> _openMore() async {
    await showMoreSheet(
      context,
      _controller,
      onSave: () => _save(),
      onSaveAs: _saveAs,
      onOpen: _openDocument,
      onExport: _export,
      onRecord: _recorder != null ? _stopRecording : _startRecording,
      recording: _recorder != null,
      onTransform: _startTransform,
      onEffects: () => showEffectsSheet(context, _controller),
      onAdjust: () => showAdjustSheet(context, _controller),
      onLayerFilters: () => showLayerFiltersSheet(context, _controller),
      onImmersive: () => setState(() => _immersive = true),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openBrushMaker() async {
    setState(() => _libraryOpen = false);
    final tip = await _controller.captureBrushTip();
    if (!mounted) {
      tip?.dispose();
      return;
    }
    if (tip == null) {
      _toast(t('先在画布上圈出笔尖'));
      return;
    }
    final saved = await showBrushMakerSheet(
      context,
      controller: _controller,
      tip: tip,
    );
    if (saved == null) {
      tip.dispose();
      return;
    }
    _applyCustomBrush(saved);
    _toast(t('笔刷已保存'));
  }

  Future<void> _importCustomBrush() async {
    try {
      final bytes = await PlatformFiles.pickBytes(const ['co2p']);
      if (bytes == null) return;
      final saved = await BrushStore.importBytes(bytes);
      if (!mounted) return;
      _applyCustomBrush(saved);
      _toast(t('笔刷已保存'));
    } catch (error) {
      if (mounted) {
        _toast(t('导入笔刷失败：{error}', {'error': '$error'}));
      }
    }
  }

  void _applyCustomBrush(CustomBrush brush) {
    final tip = brush.tip;
    if (tip != null) {
      _controller.setTip(tip);
      _controller.setSettings(brush.settings);
      _controller.setSize(brush.size);
      _controller.setOpacity(brush.opacity);
    } else {
      _controller.applyPreset(brush.toPreset());
    }
  }

  Future<void> _startRecording() async {
    if (_recorder != null) {
      await _stopRecording();
      return;
    }
    final recorder = TimelapseRecorder(_controller);
    await recorder.start();
    if (!mounted) {
      recorder.dispose();
      return;
    }
    setState(() => _recorder = recorder);
    _toast(t('开始录制画布'));
  }

  Future<void> _stopRecording() async {
    final recorder = _recorder;
    if (recorder == null) return;
    final recording = await recorder.stop();
    if (!mounted) {
      recorder.dispose();
      return;
    }
    setState(() => _recorder = null);
    recorder.dispose();
    if (recording.frames.length < 2) {
      _toast(t('没有录到过程'));
      return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitleBar(title: t('导出录屏')),
            Text(
              '${recording.frames.length} ${t('帧')} · '
              '${recording.duration.inSeconds}s',
              style: T.caption,
            ),
            const SizedBox(height: M.sm),
            _RecordingAction(
              icon: Icons.gif_box_outlined,
              label: t('导出 GIF'),
              onTap: () => Navigator.pop(sheetContext, 'gif'),
            ),
            if (VideoExport.supported)
              _RecordingAction(
                icon: Icons.movie_outlined,
                label: t('导出视频'),
                onTap: () => Navigator.pop(sheetContext, 'mp4'),
              ),
            _RecordingAction(
              icon: Icons.delete_outline,
              label: t('丢弃'),
              danger: true,
              onTap: () => Navigator.pop(sheetContext, 'discard'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null || choice == 'discard') return;
    await _exportRecording(recording, choice == 'mp4');
  }

  Future<void> _exportRecording(
    TimelapseRecording recording,
    bool video,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(t('导出录屏中…'), style: T.body),
        duration: const Duration(seconds: 20),
      ),
    );
    try {
      if (video) {
        final path = await VideoExport.export(
          count: recording.frames.length,
          fps: recording.fps,
          size: recording.size,
          framePng: (index) async => recording.frames[index],
        );
        messenger.hideCurrentSnackBar();
        if (path == null) {
          messenger.showSnackBar(
            SnackBar(content: Text(t('导出失败'), style: T.body)),
          );
          return;
        }
        await SharePlus.instance.share(
          ShareParams(files: [XFile(path, mimeType: 'video/mp4')]),
        );
      } else {
        final bytes = await recording.toGif();
        messenger.hideCurrentSnackBar();
        if (bytes == null) {
          messenger.showSnackBar(
            SnackBar(content: Text(t('导出失败'), style: T.body)),
          );
          return;
        }
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                bytes,
                name: 'timelapse.gif',
                mimeType: 'image/gif',
              ),
            ],
          ),
        );
      }
    } catch (error) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(t('导出失败：{error}', {'error': '$error'}), style: T.body),
        ),
      );
    }
  }

  void _startTransform() {
    if (!_controller.beginTransform()) {
      _toast(t('当前图层没有内容'));
      return;
    }
    setState(() => _tool = PaintTool.pan);
  }

  Future<void> _openColor() async {
    final picked = await showColorSheet(
      context,
      initial: _controller.brush.color,
      onChanged: _controller.setColor,
    );
    if (picked != null) {
      _controller.setColor(picked);
      ColorMemory.remember(picked);
    }
  }

  Future<void> _importAbr() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final bytes = await PlatformFiles.pickBytes(const ['abr']);
      if (bytes == null) return;

      final tips = await importAbr(bytes);
      _controller.addTips(tips);
      _selectTip(tips.first);
      _toast(t('导入了 {n} 支笔尖', {'n': '${tips.length}'}));
    } on AbrException catch (error) {
      _toast(error.message);
    } catch (error) {
      _toast(t('导入失败：{error}', {'error': '$error'}));
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _export() => showExportSheet(context, _controller);

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message, style: T.body)),
    );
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
                  controller: _controller,
                  viewport: _viewport,
                  tool: _tool,
                  onToggleImmersive: () =>
                      setState(() => _immersive = false),
                  onTextCreate: (point) => _startText(at: point),
                  onTextEdit: (op) => _startText(initial: op),
                ),
              ),
              if (!_controller.liquifyActive &&
                  (_tool == PaintTool.brush || _tool == PaintTool.eraser))
                ..._edgeSliders(),
              if (_recorder != null)
                Positioned(
                  top: 10,
                  right: 56,
                  child: AnimatedBuilder(
                    animation: _recorder!,
                    builder: (context, _) => _RecordPill(
                      elapsed: _recorder!.elapsed,
                      frames: _recorder!.frameCount,
                      onStop: _stopRecording,
                    ),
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
                    child: Icon(Icons.fullscreen_exit, size: 20, color: C.muted),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final liquify = _controller.liquifyActive;
    final transforming = _controller.transformActive;
    final showBrushDock = !liquify &&
        !transforming &&
        (_tool == PaintTool.brush || _tool == PaintTool.eraser);
    final tablet = LayoutPrefs.isTabletOf(context);

    return PopScope(
      canPop: _canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _close();
      },
      child: Scaffold(
        backgroundColor: C.ground,
        body: ColoredBox(
          // 状态栏与导航栏区域延续面板色，和栏位连成一体。
          color: C.panel,
          child: SafeArea(
            child: tablet
                ? Row(
                    children: [
                      _ToolRail(
                        controller: _controller,
                        tool: _tool,
                        onTool: _selectTool,
                        onColor: _openColor,
                        onTools: _openTools,
                      ),
                      Expanded(
                        child: _canvasArea(
                          context,
                          liquify: liquify,
                          showBrushDock: showBrushDock,
                          tablet: true,
                        ),
                      ),
                      _ActionRail(
                        controller: _controller,
                        onBack: _close,
                        onUndo: _controller.undo,
                        onRedo: _controller.redo,
                        onLayers: _openLayers,
                        onExport: _export,
                        onMore: _openMore,
                      ),
                    ],
                  )
                : Column(
                    children: [
                      AnimatedBuilder(
                        animation: _controller,
                        builder: (context, _) => TopBar(
                          title: t(_documentName),
                          subtitle: '${widget.canvasSize.width.round()} × '
                              '${widget.canvasSize.height.round()}',
                          canUndo: _controller.canUndo,
                          canRedo: _controller.canRedo,
                          onUndo: _controller.undo,
                          onRedo: _controller.redo,
                          onLayers: _openLayers,
                          onMore: _openMore,
                          onBack: _close,
                        ),
                      ),
                      Expanded(
                        child: _canvasArea(
                          context,
                          liquify: liquify,
                          showBrushDock: showBrushDock,
                          tablet: false,
                        ),
                      ),
                      AnimatedBuilder(
                        animation: Listenable.merge([
                          _controller,
                          LayoutPrefs.quickTools,
                        ]),
                        builder: (context, _) => liquify
                            ? _liquifyDock()
                            : transforming
                                ? _transformDock()
                                : ToolBar(
                                tool: _tool,
                                color: _controller.brush.color,
                                onTool: _selectTool,
                                onColor: _openColor,
                                onTools: _openTools,
                                extras: _quickEntries(),
                              ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _transformDock() => AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: C.panel,
            border: Border(top: BorderSide(color: C.hairline, width: 1)),
          ),
          child: Row(
            children: [
              Icon(Icons.open_with, size: 20, color: C.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      t('自由变换'),
                      style: T.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${(_controller.transformScale * 100).round()}% · '
                      '${(_controller.transformRotation * 180 / math.pi).round()}°',
                      style: T.micro,
                    ),
                  ],
                ),
              ),
              PressScale(
                onTap: () => _controller.resetTransform(),
                child: SizedBox(
                  width: 34,
                  height: 34,
                  child: Center(
                    child: Icon(Icons.refresh, size: 18, color: C.muted),
                  ),
                ),
              ),
              Co2Chip(
                label: t('取消'),
                active: false,
                onTap: () {
                  _controller.cancelTransform();
                  setState(() => _tool = PaintTool.brush);
                },
              ),
              const SizedBox(width: 6),
              Co2Chip(
                label: t('完成'),
                active: true,
                onTap: () {
                  _controller.commitTransform();
                  setState(() => _tool = PaintTool.brush);
                },
              ),
            ],
          ),
        ),
      );

  List<QuickToolEntry> _quickEntries() {
    final entries = <QuickToolEntry>[];
    for (final id in LayoutPrefs.quickTools.value) {
      switch (id) {
        case 'fill':
          entries.add(QuickToolEntry(
            label: t('填充'),
            icon: Icons.format_color_fill,
            active: _tool == PaintTool.fill,
            onTap: () => _selectTool(PaintTool.fill),
          ));
        case 'select':
          entries.add(QuickToolEntry(
            label: t('选区'),
            icon: Icons.crop_free,
            active: _tool == PaintTool.select,
            onTap: () => _selectTool(PaintTool.select),
          ));
        case 'text':
          entries.add(QuickToolEntry(
            label: t('文字'),
            icon: Icons.text_fields,
            active: _tool == PaintTool.text,
            onTap: _startText,
          ));
        case 'smudge':
          entries.add(QuickToolEntry(
            label: t('涂抹'),
            icon: Icons.water_drop_outlined,
            active: _controller.liquifyActive && _controller.liquifySmudge,
            onTap: () {
              _controller.enterSmudge();
              setState(() {});
            },
          ));
        case 'liquify':
          entries.add(QuickToolEntry(
            label: t('液化'),
            icon: Icons.blur_on,
            active: _controller.liquifyActive && !_controller.liquifySmudge,
            onTap: () {
              _controller.enterLiquify();
              setState(() {});
            },
          ));
      }
    }
    return entries;
  }

  Widget _liquifyDock() => _LiquifyDock(
        controller: _controller,
        smudge: _controller.liquifySmudge,
        onDone: () {
          _controller.exitLiquify();
          setState(() {});
        },
      );

  /// 画布左右边缘的隐形滑杆：上下拖动调大小/不透明度。
  ///
  /// 全屏模式也保留，否则退出全屏才能调笔触，画起来很别扭。
  List<Widget> _edgeSliders() => [
        Positioned(
          left: 0,
          top: 90,
          bottom: 90,
          child: _EdgeDrag(
            label: t('大小'),
            onDelta: (dy) {
              final next =
                  (_controller.brush.size - dy * 0.8).clamp(0.2, 400.0);
              _controller.setSize(next);
              _showEdge(next < 2 ? '${next.toStringAsFixed(1)} px' : '${next.round()} px');
            },
          ),
        ),
        Positioned(
          right: 0,
          top: 90,
          bottom: 90,
          child: _EdgeDrag(
            label: t('不透明度'),
            onDelta: (dy) {
              final next =
                  (_controller.brush.opacity - dy * 0.004).clamp(0.02, 1.0);
              _controller.setOpacity(next);
              _showEdge('${(next * 100).round()}%');
            },
          ),
        ),
        if (_edgeHint != null)
          Positioned(
            left: 0,
            right: 0,
            top: 12,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: C.raised,
                  borderRadius: BorderRadius.circular(M.rMd),
                  border: Border.all(color: C.hairline, width: 1),
                ),
                child: Text(_edgeHint!, style: T.caption),
              ),
            ),
          ),
      ];

  Widget _canvasArea(
    BuildContext context, {
    required bool liquify,
    required bool showBrushDock,
    required bool tablet,
  }) {
    return Stack(
      children: [
        Positioned.fill(
          child: CanvasView(
            controller: _controller,
            viewport: _viewport,
            tool: _tool,
            fitBottomInset: _dockInset,
            onToggleImmersive: () => setState(() => _immersive = true),
            selectionShape: _selectShape,
            onTextCreate: (point) => _startText(at: point),
            onTextEdit: (op) => _startText(initial: op),
          ),
        ),
        if (_recorder != null)
          Positioned(
            top: 72,
            right: 40,
            child: AnimatedBuilder(
              animation: _recorder!,
              builder: (context, _) => _RecordPill(
                elapsed: _recorder!.elapsed,
                frames: _recorder!.frameCount,
                onStop: _stopRecording,
              ),
            ),
          ),
        Positioned(
          left: 8,
          top: 8,
          child: AnimatedBuilder(
            animation: PerformancePrefs.diagnostics,
            builder: (context, _) => PerformancePrefs.diagnostics.value
                ? PaintStatsHud(
                    controller: _controller,
                    viewport: _viewport,
                  )
                : const SizedBox.shrink(),
          ),
        ),
        if (showBrushDock) ..._edgeSliders(),
        if (showBrushDock)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: BrushDock(
                  controller: _controller,
                  onOpenLibrary: () => setState(() => _libraryOpen = true),
                  onOpenSettings: () => showBrushSettingsSheet(
                    context,
                    _controller,
                  ),
                  showBrushButton: _tool == PaintTool.brush,
                ),
              ),
            ),
          ),
        if (_tool == PaintTool.fill && !liquify)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: FillDock(controller: _controller),
              ),
            ),
          ),
        if (_tool == PaintTool.text && !liquify)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: _TextDock(onNew: () => _startText()),
              ),
            ),
          ),
        if (liquify && tablet)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: _liquifyDock(),
              ),
            ),
          ),
        Positioned(
          top: 10,
          left: 12,
          right: 12,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              if (_controller.maskEditing ||
                  (_controller.selection == null &&
                      _tool != PaintTool.select)) {
                return const SizedBox.shrink();
              }
              return _SelectionBanner(
                region: _controller.selection,
                shape: _selectShape,
                onShape: (shape) => setState(() => _selectShape = shape),
                onFill: () =>
                    _controller.fillSelection(color: _controller.brush.color),
                onExpand: () => _controller.expandSelection(8),
                onContract: () => _controller.contractSelection(8),
                onSmooth: _controller.smoothSelection,
                onInvert: _controller.invertSelection,
                onErase: _controller.eraseSelection,
                onClear: () {
                  _controller.clearSelection();
                  setState(() => _tool = PaintTool.brush);
                },
              );
            },
          ),
        ),
        Positioned(
          top: 10,
          left: 12,
          right: 12,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              if (!_controller.maskEditing) {
                return const SizedBox.shrink();
              }
              return _MaskBanner(
                layerName: _controller.maskLayer?.name ?? '',
                onExit: _controller.exitMaskEditing,
              );
            },
          ),
        ),
        Positioned.fill(
          child: BrushDrawer(
            controller: _controller,
            open: _libraryOpen,
            onClose: () => setState(() => _libraryOpen = false),
            onImport: _importAbr,
            onCreateBrush: _openBrushMaker,
            onImportCustom: _importCustomBrush,
            importing: _importing,
            onTypeSelected: _selectBrushType,
            onTipSelected: _selectTip,
          ),
        ),
      ],
    );
  }

}

class _RecordPill extends StatelessWidget {
  const _RecordPill({
    required this.elapsed,
    required this.frames,
    required this.onStop,
  });

  final Duration elapsed;
  final int frames;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final seconds = elapsed.inSeconds;
    final time = '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
        '${(seconds % 60).toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(
        color: C.raised,
        borderRadius: BorderRadius.circular(M.rPill),
        border: Border.all(color: C.hairline, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: C.danger,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text('REC $time', style: T.micro.copyWith(color: C.ink)),
          const SizedBox(width: 6),
          Text('$frames', style: T.micro),
          SizedBox(
            width: 30,
            height: 30,
            child: PressScale(
              onTap: onStop,
              child: Center(
                child: Icon(Icons.stop_circle, size: 18, color: C.danger),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordingAction extends StatelessWidget {
  const _RecordingAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final tint = danger ? C.danger : C.ink;
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 52,
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: C.field,
          borderRadius: BorderRadius.circular(M.rMd),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: tint),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label, style: T.label.copyWith(color: tint)),
            ),
            Icon(Icons.chevron_right, size: 18, color: C.muted),
          ],
        ),
      ),
    );
  }
}

/// 液化模式的底部控制条：四种形变、笔刷大小、强度、完成。
class _LiquifyDock extends StatelessWidget {
  const _LiquifyDock({
    required this.controller,
    required this.onDone,
    this.smudge = false,
  });

  final PaintController controller;
  final VoidCallback onDone;
  final bool smudge;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: C.panel,
        border: Border(top: BorderSide(color: C.hairline, width: 1)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(t(smudge ? '涂抹' : '液化'), style: T.label),
              const Spacer(),
              Co2Chip(label: t('完成'), active: true, onTap: onDone),
            ],
          ),
          if (!smudge) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final mode in LiquifyMode.values)
                  Co2Chip(
                    label: mode.label,
                    active: controller.liquifyMode == mode,
                    onTap: () => controller.setLiquifyMode(mode),
                  ),
              ],
            ),
          ] else
            const SizedBox(height: 6),
          Row(
            children: [
              SizedBox(width: 44, child: Text(t('大小'), style: T.caption)),
              Expanded(
                child: Co2Slider(
                  value: controller.liquifySize,
                  min: 20,
                  max: 800,
                  height: 34,
                  onChanged: controller.setLiquifySize,
                ),
              ),
              SizedBox(
                width: 48,
                child: Text(
                  '${controller.liquifySize.round()}',
                  style: T.value,
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
          Row(
            children: [
              SizedBox(width: 44, child: Text(t('强度'), style: T.caption)),
              Expanded(
                child: Co2Slider(
                  value: controller.liquifyStrength,
                  min: 0.05,
                  max: 1,
                  height: 34,
                  onChanged: controller.setLiquifyStrength,
                ),
              ),
              SizedBox(
                width: 48,
                child: Text(
                  '${(controller.liquifyStrength * 100).round()}%',
                  style: T.value,
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TextDock extends StatelessWidget {
  const _TextDock({required this.onNew});

  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: C.raised,
        borderRadius: BorderRadius.circular(M.rLg),
        border: Border.all(color: C.hairline, width: 1),
      ),
      child: Row(
        children: [
          Icon(Icons.text_fields, size: 18, color: C.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              t('点画布添加文字，点已有文字编辑'),
              style: T.caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Co2Chip(label: t('新文字'), active: true, onTap: onNew),
        ],
      ),
    );
  }
}

/// 选区提示条：反选、清除选区内容、取消。
class _SelectionBanner extends StatelessWidget {
  const _SelectionBanner({
    required this.region,
    required this.shape,
    required this.onShape,
    required this.onFill,
    required this.onExpand,
    required this.onContract,
    required this.onSmooth,
    required this.onInvert,
    required this.onErase,
    required this.onClear,
  });

  final SelectionRegion? region;
  final SelectionShape shape;
  final ValueChanged<SelectionShape> onShape;
  final VoidCallback onFill;
  final VoidCallback onExpand;
  final VoidCallback onContract;
  final VoidCallback onSmooth;
  final VoidCallback onInvert;
  final VoidCallback onErase;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final active = region;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: C.raised,
        borderRadius: BorderRadius.circular(M.rSm),
        border: Border.all(color: C.hairline, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.crop_free, size: 18, color: C.accent),
              const SizedBox(width: 8),
              Text(
                switch (shape) {
                  SelectionShape.rectangle => t('矩形选区'),
                  SelectionShape.ellipse => t('椭圆选区'),
                  SelectionShape.wand => t('魔棒选区'),
                  SelectionShape.colorRange => t('色彩范围'),
                  SelectionShape.lasso => t('套索'),
                },
                style: T.button.copyWith(color: C.ink),
              ),
              if (active != null) ...[
                const SizedBox(width: 8),
                Text(
                  '${active.rect.width.round()} × '
                  '${active.rect.height.round()}',
                  style: T.value,
                ),
              ],
              const Spacer(),
              SizedBox(
                width: 34,
                height: 34,
                child: PressScale(
                  onTap: onClear,
                  child: Center(
                    child: Icon(Icons.close, size: 18, color: C.muted),
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              Co2Chip(
                label: t('套索'),
                active: shape == SelectionShape.lasso,
                onTap: () => onShape(SelectionShape.lasso),
              ),
              Co2Chip(
                label: t('矩形选区'),
                active: shape == SelectionShape.rectangle,
                onTap: () => onShape(SelectionShape.rectangle),
              ),
              Co2Chip(
                label: t('椭圆选区'),
                active: shape == SelectionShape.ellipse,
                onTap: () => onShape(SelectionShape.ellipse),
              ),
              Co2Chip(
                label: t('魔棒'),
                active: shape == SelectionShape.wand,
                onTap: () => onShape(SelectionShape.wand),
              ),
              Co2Chip(
                label: t('色彩范围'),
                active: shape == SelectionShape.colorRange,
                onTap: () => onShape(SelectionShape.colorRange),
              ),
              if (active != null) ...[
                Co2Chip(label: t('填充'), active: false, onTap: onFill),
                Co2Chip(label: t('扩大 8px'), active: false, onTap: onExpand),
                Co2Chip(label: t('缩小 8px'), active: false, onTap: onContract),
                Co2Chip(label: t('平滑'), active: false, onTap: onSmooth),
                Co2Chip(
                  label: t('反选'),
                  active: active.inverted,
                  onTap: onInvert,
                ),
                Co2Chip(label: t('清除'), active: false, onTap: onErase),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// 蒙版编辑中浮在画布顶部的提示条。
///
/// 蒙版里画笔和橡皮的语义是反的（画笔遮住、橡皮恢复），
/// 这条提示必须一直可见，否则用户会以为画笔坏了。
class _MaskBanner extends StatelessWidget {
  const _MaskBanner({required this.layerName, required this.onExit});

  final String layerName;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: C.raised,
        borderRadius: BorderRadius.circular(M.rMd),
        border: Border.all(color: C.hairline, width: 1),
      ),
      child: Row(
        children: [
          Icon(Icons.contrast, size: 18, color: C.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('编辑蒙版 · {layer}', {'layer': layerName}),
                  style: T.caption.copyWith(color: C.ink),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          SizedBox(
            width: 36,
            height: 36,
            child: PressScale(
              onTap: onExit,
              child: Center(
                child: Icon(Icons.close, size: 16, color: C.muted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 平板左侧工具栏：只留图标，一列到底。
class _ToolRail extends StatelessWidget {
  const _ToolRail({
    required this.controller,
    required this.tool,
    required this.onTool,
    required this.onColor,
    required this.onTools,
  });

  final PaintController controller;
  final PaintTool tool;
  final ValueChanged<PaintTool> onTool;
  final VoidCallback onColor;
  final VoidCallback onTools;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final color = controller.brush.color;
        Widget icon(IconData data, bool active) => Icon(
              data,
              size: 22,
              color: active ? C.accent : C.muted,
            );
        return Container(
          width: 60,
          decoration: BoxDecoration(
            color: C.panel,
            border: Border(
              right: BorderSide(color: C.hairline, width: 1),
            ),
          ),
          child: Column(
            children: [
              const SizedBox(height: 8),
              _RailButton(
                label: t('画笔'),
                active: tool == PaintTool.brush,
                onTap: () => onTool(PaintTool.brush),
                child: icon(Icons.brush_outlined, tool == PaintTool.brush),
              ),
              _RailButton(
                label: t('橡皮'),
                active: tool == PaintTool.eraser,
                onTap: () => onTool(PaintTool.eraser),
                child: EraserIcon(
                  color: tool == PaintTool.eraser ? C.accent : C.muted,
                ),
              ),
              _RailButton(
                label: t('填充'),
                active: tool == PaintTool.fill,
                onTap: () => onTool(PaintTool.fill),
                child: icon(Icons.format_color_fill, tool == PaintTool.fill),
              ),
              _RailButton(
                label: t('吸管'),
                active: tool == PaintTool.eyedropper,
                onTap: () => onTool(PaintTool.eyedropper),
                child: icon(Icons.colorize, tool == PaintTool.eyedropper),
              ),
              _RailButton(
                label: t('移动'),
                active: tool == PaintTool.pan,
                onTap: () => onTool(PaintTool.pan),
                child: icon(Icons.pan_tool_outlined, tool == PaintTool.pan),
              ),
              _RailButton(
                label: t('颜色'),
                active: false,
                onTap: onColor,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: C.field,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0x33000000),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ),
              _RailButton(
                label: t('工具'),
                active: tool == PaintTool.text,
                onTap: onTools,
                child: icon(Icons.handyman_outlined, false),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 平板右侧动作栏：返回、撤销重做、图层、导出、更多。
class _ActionRail extends StatelessWidget {
  const _ActionRail({
    required this.controller,
    required this.onBack,
    required this.onUndo,
    required this.onRedo,
    required this.onLayers,
    required this.onExport,
    required this.onMore,
  });

  final PaintController controller;
  final VoidCallback onBack;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onLayers;
  final VoidCallback onExport;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Container(
        width: 60,
        decoration: BoxDecoration(
          color: C.panel,
          border: Border(
            left: BorderSide(color: C.hairline, width: 1),
          ),
        ),
        child: Column(
          children: [
            const SizedBox(height: 8),
            _RailButton(
              label: t('返回'),
              active: false,
              onTap: onBack,
              child: Icon(Icons.arrow_back, size: 22, color: C.ink),
            ),
            const SizedBox(height: 6),
            _RailButton(
              label: t('撤销'),
              active: false,
              onTap: controller.canUndo ? onUndo : null,
              child: Icon(
                Icons.undo,
                size: 22,
                color: controller.canUndo ? C.muted : C.disabled,
              ),
            ),
            _RailButton(
              label: t('重做'),
              active: false,
              onTap: controller.canRedo ? onRedo : null,
              child: Icon(
                Icons.redo,
                size: 22,
                color: controller.canRedo ? C.muted : C.disabled,
              ),
            ),
            _RailButton(
              label: t('图层'),
              active: false,
              onTap: onLayers,
              child: Icon(
                Icons.layers_outlined,
                size: 22,
                color: C.muted,
              ),
            ),
            _RailButton(
              label: t('导出'),
              active: false,
              onTap: onExport,
              child: Icon(
                Icons.share_outlined,
                size: 22,
                color: C.muted,
              ),
            ),
            const Spacer(),
            _RailButton(
              label: t('更多'),
              active: false,
              onTap: onMore,
              child: Icon(Icons.more_vert, size: 22, color: C.muted),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton({
    required this.label,
    required this.child,
    required this.active,
    required this.onTap,
  });

  final String label;
  final Widget child;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: true,
      selected: active,
      enabled: onTap != null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
        child: PressScale(
          onTap: onTap,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: active ? C.field : Colors.transparent,
              borderRadius: BorderRadius.circular(M.rMd),
            ),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}


class _EdgeDrag extends StatefulWidget {
  const _EdgeDrag({required this.label, required this.onDelta});

  final String label;
  final ValueChanged<double> onDelta;

  @override
  State<_EdgeDrag> createState() => _EdgeDragState();
}

class _EdgeDragState extends State<_EdgeDrag> {
  bool _active = false;

  void _setActive(bool value) {
    if (_active == value) return;
    setState(() => _active = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragStart: (_) => _setActive(true),
        onVerticalDragUpdate: (details) => widget.onDelta(details.delta.dy),
        onVerticalDragEnd: (_) => _setActive(false),
        onVerticalDragCancel: () => _setActive(false),
        child: SizedBox(
          width: 26,
          child: Center(
            child: AnimatedOpacity(
              opacity: _active ? 1 : 0,
              duration: const Duration(milliseconds: 120),
              child: Container(
                width: 3,
                height: 96,
                decoration: BoxDecoration(
                  color: C.accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
