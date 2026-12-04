import 'dart:async';
import 'dart:math' as math;
import 'package:co2/i18n/i18n.dart';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:image/image.dart' as img;

import '../../design/co2_colors.dart';
import '../../design/performance_prefs.dart';
import '../model/brush.dart';
import '../model/brush_presets.dart';
import '../model/brush_settings.dart';
import '../model/document_effects.dart';
import '../model/export_format.dart';
import '../model/layer.dart';
import '../model/layer_group.dart';
import '../model/layer_filters.dart';
import '../model/fill_mode.dart';
import '../model/layer_op.dart';
import '../model/adjustments.dart';
import '../model/liquify.dart';
import '../model/perspective.dart';
import '../model/selection.dart';
import '../model/stroke.dart';
import '../model/layer_adjustment.dart';
import '../model/layer_style.dart';
import '../model/text_op.dart';
import '../model/symmetry.dart';
import '../document/document_codec.dart';

/// 一条历史记录。
///
/// 笔迹类操作只记「加了哪一笔 / 去掉哪一笔」，不存图像；
/// 蒙版和填充这类像素操作才会带图像，[dispose] 负责在记录被淘汰时释放它们。
class _HistoryEntry {
  const _HistoryEntry({
    required this.layerId,
    required this.undo,
    required this.redo,
    this.dispose,
  });

  final String layerId;
  final void Function() undo;
  final void Function() redo;
  final void Function()? dispose;
}

/// 通道查看：只看某一个通道的灰度，导出不受影响。
enum ChannelView { all, red, green, blue, alpha }

extension ChannelViewMatrix on ChannelView {
  /// Flutter 的 4x5 颜色矩阵，最后一列是 0–255 偏移。
  List<double>? get matrix => switch (this) {
        ChannelView.all => null,
        ChannelView.red => const [
            1, 0, 0, 0, 0,
            1, 0, 0, 0, 0,
            1, 0, 0, 0, 0,
            0, 0, 0, 1, 0,
          ],
        ChannelView.green => const [
            0, 1, 0, 0, 0,
            0, 1, 0, 0, 0,
            0, 1, 0, 0, 0,
            0, 0, 0, 1, 0,
          ],
        ChannelView.blue => const [
            0, 0, 1, 0, 0,
            0, 0, 1, 0, 0,
            0, 0, 1, 0, 0,
            0, 0, 0, 1, 0,
          ],
        ChannelView.alpha => const [
            0, 0, 0, 1, 0,
            0, 0, 0, 1, 0,
            0, 0, 0, 1, 0,
            0, 0, 0, 1, 0,
          ],
      };
}

/// 文档状态。
///
/// 图层内容是操作序列：笔迹保留为矢量，填充/导入保留为位图。
/// 撤销只摘掉操作，不需要每步存一张 6MB 的整层快照。
class PaintController extends ChangeNotifier {
  PaintController.fromDecoded(DecodedDocument document, {int? undoLimit})
      : undoLimit = undoLimit ?? PerformancePrefs.undoLimit.value,
        canvasSize = document.canvasSize,
        _brush = const Brush(settings: BrushSettings(hardness: 1.0, taper: 0.7)) {
    _layers.addAll(document.layers);
    _groups.addAll(document.groups);
    _tips.addAll(document.tips);
    _activeId = document.activeLayerId;
    _effects = document.effects;
    for (final layer in _layers) {
      if (layer.mask != null) _maskImages.add(layer.mask!);
      _rebuildHeightFor(layer);
    }
  }

  PaintController({required this.canvasSize, int? undoLimit})
      : undoLimit = undoLimit ?? PerformancePrefs.undoLimit.value,
        _brush = const Brush(settings: BrushSettings(hardness: 1.0, taper: 0.7)) {
    _layers.addAll([
      PaintLayer(id: 'background', name: t('背景'), isBackground: true),
      PaintLayer(id: _nextId(), name: t('图层 1')),
    ]);
    _activeId = _layers.last.id;
  }

  final Size canvasSize;
  final int undoLimit;

  final List<PaintLayer> _layers = [];
  final List<LayerGroup> _groups = [];

  List<LayerGroup> get groups => List.unmodifiable(_groups);

  LayerGroup? groupById(String? id) {
    if (id == null) return null;
    for (final group in _groups) {
      if (group.id == id) return group;
    }
    return null;
  }

  void addGroup() {
    final layer = activeLayer;
    if (layer == null || layer.isBackground) return;
    final group = LayerGroup(
      id: 'g${DateTime.now().microsecondsSinceEpoch}',
      name: t('组 {n}', {'n': '${_groups.length + 1}'}),
    );
    _groups.add(group);
    layer.groupId = group.id;
    _bump();
  }

  void renameLayer(String id, String name) {
    final layer = layerById(id);
    if (layer == null) return;
    layer.name = name;
    _bump();
  }

  void renameGroup(String id, String name) {
    final group = groupById(id);
    if (group == null) return;
    group.name = name;
    _bump();
  }

  void moveLayerToGroup(String layerId, String? groupId) {
    final layer = layerById(layerId);
    if (layer == null || layer.isBackground) return;
    layer.groupId = groupId;
    _bump();
  }

  void setGroupVisible(String id, bool value) {
    final group = groupById(id);
    if (group == null) return;
    group.visible = value;
    _bump();
  }

  void toggleGroupCollapsed(String id) {
    final group = groupById(id);
    if (group == null) return;
    group.collapsed = !group.collapsed;
    _bump();
  }

  void setGroupOpacity(String id, double value) {
    final group = groupById(id);
    if (group == null) return;
    group.opacity = value.clamp(0.0, 1.0);
    _bump();
  }
  final List<_HistoryEntry> _undo = [];
  final List<_HistoryEntry> _redo = [];
  final List<BrushTip> _tips = [];

  /// 每种笔尖各自记住自己的手感参数。
  final Map<BrushType, BrushSettings> _settingsByType = {};

  /// 所有创建过的蒙版图。蒙版快照会在多个历史记录之间共享，
  /// 逐个记录去释放必然重复释放，所以统一登记、退出时按存活判断释放一次。
  final Set<Image> _maskImages = {};

  Brush _brush;
  Symmetry _symmetry = const Symmetry();
  PerspectiveGuide _perspective = const PerspectiveGuide();
  String _activeId = '';
  String? _maskLayerId;
  DocumentEffects _effects = DocumentEffects.none;
  double _fillTolerance = 0.16;
  int _counter = 0;
  int _revision = 0;
  bool _disposed = false;
  bool _filling = false;

  List<PaintLayer> get layers => List.unmodifiable(_layers);
  List<BrushTip> get tips => List.unmodifiable(_tips);
  Brush get brush => _brush;
  Symmetry get symmetry => _symmetry;
  PerspectiveGuide get perspective => _perspective;
  double get fillTolerance => _fillTolerance;
  DocumentEffects get effects => _effects;
  bool get filling => _filling;
  int get revision => _revision;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  PaintLayer? get activeLayer => layerById(_activeId);
  int get paintLayerCount => _layers.where((l) => l.canDraw).length;

  /// 正在编辑蒙版的图层 id；null 表示正常绘制。
  String? get maskLayerId => _maskLayerId;
  bool get maskEditing => _maskLayerId != null;
  PaintLayer? get maskLayer => layerById(_maskLayerId);

  PaintLayer? layerById(String? id) {
    if (id == null) return null;
    for (final layer in _layers) {
      if (layer.id == id) return layer;
    }
    return null;
  }

  String _nextId() => 'layer-${++_counter}';

  // ---------------------------------------------------------------- 笔刷

  void setBrush(Brush brush) {
    _brush = brush;
    _bump();
  }

  void setType(BrushType type) {
    if (type == BrushType.custom && _brush.tip == null) return;
    _brush = _brush.copyWith(type: type, settings: settingsFor(type));
    _bump();
  }

  BrushSettings settingsFor(BrushType type) =>
      _settingsByType[type] ?? BrushSettings.defaultsFor(type);

  void setSettings(BrushSettings settings) {
    _settingsByType[_brush.type] = settings;
    _brush = _brush.copyWith(settings: settings);
    _bump();
  }

  void setTip(BrushTip tip) {
    _brush = _brush.copyWith(
      type: BrushType.custom,
      tip: tip,
      settings: settingsFor(BrushType.custom),
    );
    _bump();
  }

  void applyPreset(BrushPreset preset) {
    _settingsByType[preset.type] = preset.settings;
    _brush = preset.apply(_brush);
    _bump();
  }

  void setSize(double size) => setBrush(_brush.copyWith(size: size.clamp(0.2, 400)));

  void setOpacity(double opacity) =>
      setBrush(_brush.copyWith(opacity: opacity.clamp(0.02, 1)));

  void setColor(Color color) => setBrush(_brush.copyWith(color: color));

  void setErase(bool erase) => setBrush(_brush.copyWith(erase: erase));

  void setSymmetry(Symmetry symmetry) {
    _symmetry = symmetry;
    _bump();
  }

  void setPerspective(PerspectiveGuide guide) {
    _perspective = guide;
    _bump();
  }

  /// 滤镜和光影是非破坏性的：只改合成，不动像素，所以不进撤销栈。
  void setEffects(DocumentEffects effects) {
    _effects = effects;
    _bump();
  }

  bool _tiltPreview = false;
  bool get tiltPreview => _tiltPreview;
  void setTiltPreview(bool value) {
    _tiltPreview = value;
    _bump();
  }

  void setLayerZ(String id, double value) {
    final layer = layerById(id);
    if (layer == null) return;
    layer.z = value.clamp(-1.0, 1.0);
    _bump();
  }

  FillMode _fillMode = FillMode.solid;
  FillMode get fillMode => _fillMode;

  void setFillMode(FillMode mode) {
    _fillMode = mode;
    _bump();
  }

  /// 从 [start] 到 [end] 的渐变（径向时 [end] 只用来算半径）。
  void addGradient(Offset start, Offset end) {
    final layer = activeLayer;
    if (layer == null || !layer.canDraw || !layer.visible) return;
    if ((end - start).distance < 2) return;
    _clearRedo();
    final op = GradientOp(
      start: start,
      end: end,
      color: _brush.color,
      radial: _fillMode == FillMode.radial,
      clip: _selection,
    );
    layer.addOp(op);
    _push(_HistoryEntry(
      layerId: layer.id,
      undo: () => layer.detachOp(op),
      redo: () => layer.addOp(op),
    ));
    _bump();
  }

  // ---------------------------------------------------------------- 矢量蒙版

  /// 把当前选区收成图层的矢量蒙版（非破坏，随时可清）。
  void applyVectorMaskFromSelection(String layerId) {
    final layer = layerById(layerId);
    final region = _selection;
    if (layer == null || region == null || !region.isActive) return;
    final before = layer.vectorMask;
    layer.vectorMask = region;
    layer.invalidate();
    _push(_HistoryEntry(
      layerId: layer.id,
      undo: () {
        layer.vectorMask = before;
        layer.invalidate();
        _bump();
      },
      redo: () {
        layer.vectorMask = region;
        layer.invalidate();
        _bump();
      },
    ));
    _bump();
  }

  void clearVectorMask(String layerId) {
    final layer = layerById(layerId);
    if (layer == null || layer.vectorMask == null) return;
    final before = layer.vectorMask;
    layer.vectorMask = null;
    layer.invalidate();
    _push(_HistoryEntry(
      layerId: layer.id,
      undo: () {
        layer.vectorMask = before;
        layer.invalidate();
        _bump();
      },
      redo: () {
        layer.vectorMask = null;
        layer.invalidate();
        _bump();
      },
    ));
    _bump();
  }

  // ---------------------------------------------------------------- 文字

  TextOp? _selectedText;

  TextOp? get selectedText => _selectedText;

  void selectText(TextOp? op) {
    if (identical(_selectedText, op)) return;
    _selectedText = op;
    _bump();
  }

  /// 当前图层里离点击最近、且命中的文字。
  TextOp? textAt(Offset point) {
    final layer = activeLayer;
    if (layer == null) return null;
    for (final op in layer.ops.reversed) {
      if (op is TextOp && op.hitTest(point, canvasSize)) return op;
    }
    return null;
  }

  PaintLayer? _layerOfOp(LayerOp op) {
    for (final layer in _layers) {
      if (layer.ops.contains(op)) return layer;
    }
    return null;
  }

  void addText(TextOp op) {
    final layer = activeLayer;
    if (layer == null || !layer.canDraw) return;
    _clearRedo();
    layer.addOp(op);
    _selectedText = op;
    _push(_HistoryEntry(
      layerId: layer.id,
      undo: () {
        layer.detachOp(op);
        if (identical(_selectedText, op)) _selectedText = null;
      },
      redo: () {
        layer.addOp(op);
        _selectedText = op;
      },
    ));
    _bump();
  }

  /// 拖动文字时的即时替换，不进历史。
  void previewText(TextOp before, TextOp after) {
    final layer = _layerOfOp(before);
    if (layer == null) return;
    final next = List<LayerOp>.of(layer.ops);
    final index = next.indexOf(before);
    if (index < 0) return;
    next[index] = after;
    layer.replaceOps(next);
    _selectedText = after;
    _bump();
  }

  /// 拖完/改完落一次历史。
  void commitTextEdit(TextOp before, TextOp after) {
    final layer = _layerOfOp(after);
    if (layer == null) return;
    _clearRedo();
    _push(_HistoryEntry(
      layerId: layer.id,
      undo: () => _swapText(layer, after, before),
      redo: () => _swapText(layer, before, after),
    ));
    _bump();
  }

  void _swapText(PaintLayer layer, LayerOp from, LayerOp to) {
    final list = List<LayerOp>.of(layer.ops);
    final index = list.indexOf(from);
    if (index < 0) return;
    list[index] = to;
    layer.replaceOps(list);
    if (to is TextOp) _selectedText = to;
    _bump();
  }

  void updateText(TextOp before, TextOp after) {
    if (identical(before, after)) return;
    previewText(before, after);
    commitTextEdit(before, after);
  }

  void deleteText(TextOp op) {
    final layer = _layerOfOp(op);
    if (layer == null) return;
    _clearRedo();
    layer.detachOp(op);
    if (identical(_selectedText, op)) _selectedText = null;
    _push(_HistoryEntry(
      layerId: layer.id,
      undo: () => layer.addOp(op),
      redo: () => layer.detachOp(op),
    ));
    _bump();
  }

  void setFillTolerance(double value) {
    _fillTolerance = value.clamp(0.0, 1.0);
    _bump();
  }

  bool get fillGapDetection => PerformancePrefs.fillGap.value;

  void setFillGapDetection(bool value) {
    PerformancePrefs.fillGap.value = value;
    PerformancePrefs.save();
    _bump();
  }

  bool get sampleMerged => PerformancePrefs.sampleMerged.value;

  void setSampleMerged(bool value) {
    PerformancePrefs.sampleMerged.value = value;
    PerformancePrefs.save();
    _bump();
  }

  void addTips(List<BrushTip> tips) {
    if (tips.isEmpty) return;
    _tips.addAll(tips);
    _bump();
  }

  // ---------------------------------------------------------------- 选区

  SelectionRegion? _selection;

  SelectionRegion? get selection => _selection;

  void setSelectionPoints(List<Offset> points) {
    if (points.length < 3) {
      _selection = null;
    } else {
      _selection = SelectionRegion.points(points, inverted: _selection?.inverted ?? false);
    }
    _bump();
  }

  /// 魔棒：从点击处按颜色相近做四连通扩散，输出成水平扫描段选区。
  Future<void> magicWandAt(
    Offset point, {
    double tolerance = 0.2,
  }) async {
    final layer = activeLayer;
    if (layer == null || layer.isEmpty) return;
    final width = canvasSize.width.round();
    final height = canvasSize.height.round();
    final x0 = point.dx.floor();
    final y0 = point.dy.floor();
    if (x0 < 0 || y0 < 0 || x0 >= width || y0 >= height) return;

    final image = layer.picture(canvasSize).toImageSync(width, height);
    final data = await image.toByteData(format: ImageByteFormat.rawRgba);
    image.dispose();
    if (data == null) return;
    final pixels = data.buffer.asUint8List();
    final start = (y0 * width + x0) * 4;
    final r0 = pixels[start];
    final g0 = pixels[start + 1];
    final b0 = pixels[start + 2];
    final a0 = pixels[start + 3];
    final threshold = (tolerance.clamp(0.0, 1.0) * 255).round();

    bool similar(int index) {
      final o = index * 4;
      return (pixels[o] - r0).abs() <= threshold &&
          (pixels[o + 1] - g0).abs() <= threshold &&
          (pixels[o + 2] - b0).abs() <= threshold &&
          (pixels[o + 3] - a0).abs() <= threshold;
    }

    final visited = Uint8List(width * height);
    final stack = <int>[y0 * width + x0];
    visited[y0 * width + x0] = 1;
    while (stack.isNotEmpty) {
      final index = stack.removeLast();
      final px = index % width;
      final py = index ~/ width;
      if (px > 0) {
        final next = index - 1;
        if (visited[next] == 0 && similar(next)) {
          visited[next] = 1;
          stack.add(next);
        }
      }
      if (px + 1 < width) {
        final next = index + 1;
        if (visited[next] == 0 && similar(next)) {
          visited[next] = 1;
          stack.add(next);
        }
      }
      if (py > 0) {
        final next = index - width;
        if (visited[next] == 0 && similar(next)) {
          visited[next] = 1;
          stack.add(next);
        }
      }
      if (py + 1 < height) {
        final next = index + width;
        if (visited[next] == 0 && similar(next)) {
          visited[next] = 1;
          stack.add(next);
        }
      }
    }

    final runs = <Rect>[];
    var left = 0.0, top = 0.0, right = 0.0, bottom = 0.0;
    var hasBounds = false;
    for (var y = 0; y < height; y++) {
      var x = 0;
      while (x < width) {
        if (visited[y * width + x] == 0) {
          x++;
          continue;
        }
        final startX = x;
        while (x < width && visited[y * width + x] == 1) {
          x++;
        }
        final run = Rect.fromLTRB(
          startX.toDouble(),
          y.toDouble(),
          x.toDouble(),
          (y + 1).toDouble(),
        );
        runs.add(run);
        if (!hasBounds) {
          left = run.left;
          top = run.top;
          right = run.right;
          bottom = run.bottom;
          hasBounds = true;
        } else {
          if (run.left < left) left = run.left;
          if (run.top < top) top = run.top;
          if (run.right > right) right = run.right;
          if (run.bottom > bottom) bottom = run.bottom;
        }
      }
    }
    if (runs.isEmpty) return;
    _selection = SelectionRegion.runs(
      runs,
      bounds: Rect.fromLTRB(left, top, right, bottom),
    );
    _bump();
  }

  /// 选区整体外扩/内收（像素）。用二值蒙版做可分离的最大/最小滤波。
  Future<void> expandSelection(double pixels) => _morphSelection(pixels.abs());
  Future<void> contractSelection(double pixels) =>
      _morphSelection(-pixels.abs());

  /// 平滑：1px 外扩再 1px 内收，去掉锯齿，近似 Photoshop 的 Smooth。
  Future<void> smoothSelection() async {
    await expandSelection(1);
    await contractSelection(1);
  }

  Future<void> _morphSelection(double delta) async {
    final region = _selection;
    if (region == null || !region.isActive) return;
    final width = canvasSize.width.round();
    final height = canvasSize.height.round();
    final r = delta.abs().round().clamp(1, 64);
    final grow = delta > 0;

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawPath(
      region.toPath(canvasSize),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    final data = await image.toByteData(format: ImageByteFormat.rawRgba);
    image.dispose();
    if (data == null) return;
    final rgba = data.buffer.asUint8List();
    final mask = Uint8List(width * height);
    for (var i = 0; i < mask.length; i++) {
      mask[i] = rgba[i * 4 + 3] > 127 ? 1 : 0;
    }

    void filterAxis(Uint8List src, Uint8List dst, {required bool horizontal}) {
      final outer = horizontal ? height : width;
      final inner = horizontal ? width : height;
      final full = r * 2 + 1;
      final prefix = List<int>.filled(inner + 1, 0);
      for (var o = 0; o < outer; o++) {
        prefix[0] = 0;
        for (var i = 0; i < inner; i++) {
          final index = horizontal ? o * width + i : i * width + o;
          prefix[i + 1] = prefix[i] + src[index];
        }
        for (var i = 0; i < inner; i++) {
          final a = i - r < 0 ? 0 : i - r;
          final b = i + r + 1 > inner ? inner : i + r + 1;
          final count = prefix[b] - prefix[a];
          final value = grow ? (count > 0 ? 1 : 0) : (count == full ? 1 : 0);
          final index = horizontal ? o * width + i : i * width + o;
          dst[index] = value;
        }
      }
    }

    final horizontal = Uint8List(mask.length);
    filterAxis(mask, horizontal, horizontal: true);
    final result = Uint8List(mask.length);
    filterAxis(horizontal, result, horizontal: false);

    final runs = <Rect>[];
    var left = 0.0, top = 0.0, right = 0.0, bottom = 0.0;
    var hasBounds = false;
    for (var y = 0; y < height; y++) {
      var x = 0;
      while (x < width) {
        if (result[y * width + x] == 0) {
          x++;
          continue;
        }
        final startX = x;
        while (x < width && result[y * width + x] == 1) {
          x++;
        }
        final run = Rect.fromLTRB(
          startX.toDouble(),
          y.toDouble(),
          x.toDouble(),
          (y + 1).toDouble(),
        );
        runs.add(run);
        if (!hasBounds) {
          left = run.left;
          top = run.top;
          right = run.right;
          bottom = run.bottom;
          hasBounds = true;
        } else {
          if (run.left < left) left = run.left;
          if (run.top < top) top = run.top;
          if (run.right > right) right = run.right;
          if (run.bottom > bottom) bottom = run.bottom;
        }
      }
    }
    if (runs.isEmpty) {
      _selection = null;
    } else {
      _selection = SelectionRegion.runs(
        runs,
        bounds: Rect.fromLTRB(left, top, right, bottom),
      );
    }
    _bump();
  }

  /// 色彩范围：不要求连通，整张画布上所有相近颜色一起选中。
  Future<void> colorRangeAt(
    Offset point, {
    double tolerance = 0.2,
  }) async {
    final layer = activeLayer;
    if (layer == null || layer.isEmpty) return;
    final width = canvasSize.width.round();
    final height = canvasSize.height.round();
    final x0 = point.dx.floor();
    final y0 = point.dy.floor();
    if (x0 < 0 || y0 < 0 || x0 >= width || y0 >= height) return;

    final image = layer.picture(canvasSize).toImageSync(width, height);
    final data = await image.toByteData(format: ImageByteFormat.rawRgba);
    image.dispose();
    if (data == null) return;
    final pixels = data.buffer.asUint8List();
    final start = (y0 * width + x0) * 4;
    final r0 = pixels[start];
    final g0 = pixels[start + 1];
    final b0 = pixels[start + 2];
    final a0 = pixels[start + 3];
    final threshold = (tolerance.clamp(0.0, 1.0) * 255).round();

    final runs = <Rect>[];
    var left = 0.0, top = 0.0, right = 0.0, bottom = 0.0;
    var hasBounds = false;
    for (var y = 0; y < height; y++) {
      var x = 0;
      while (x < width) {
        bool matches(int xx) {
          final o = (y * width + xx) * 4;
          return (pixels[o] - r0).abs() <= threshold &&
              (pixels[o + 1] - g0).abs() <= threshold &&
              (pixels[o + 2] - b0).abs() <= threshold &&
              (pixels[o + 3] - a0).abs() <= threshold;
        }

        if (!matches(x)) {
          x++;
          continue;
        }
        final startX = x;
        while (x < width && matches(x)) {
          x++;
        }
        final run = Rect.fromLTRB(
          startX.toDouble(),
          y.toDouble(),
          x.toDouble(),
          (y + 1).toDouble(),
        );
        runs.add(run);
        if (!hasBounds) {
          left = run.left;
          top = run.top;
          right = run.right;
          bottom = run.bottom;
          hasBounds = true;
        } else {
          if (run.left < left) left = run.left;
          if (run.top < top) top = run.top;
          if (run.right > right) right = run.right;
          if (run.bottom > bottom) bottom = run.bottom;
        }
      }
    }
    if (runs.isEmpty) return;
    _selection = SelectionRegion.runs(
      runs,
      bounds: Rect.fromLTRB(left, top, right, bottom),
    );
    _bump();
  }

  void setSelection(Rect rect) {
    final normalized = Rect.fromLTRB(
      math.min(rect.left, rect.right),
      math.min(rect.top, rect.bottom),
      math.max(rect.left, rect.right),
      math.max(rect.top, rect.bottom),
    );
    if (normalized.width < 1 || normalized.height < 1) {
      _selection = null;
    } else {
      _selection = SelectionRegion(normalized);
    }
    _bump();
  }

  void invertSelection() {
    final current = _selection;
    if (current == null) return;
    _selection = SelectionRegion(current.rect, inverted: !current.inverted);
    _bump();
  }

  void clearSelection() {
    if (_selection == null) return;
    _selection = null;
    _bump();
  }

  /// 把整个套索区域直接填成当前笔色，可撤销。
  void fillSelection({Color? color}) {
    final layer = activeLayer;
    final region = _selection;
    if (layer == null || !layer.canDraw || region == null || !region.isActive) {
      return;
    }
    _clearRedo();
    final op = FillRegionOp(
      region: region,
      color: color ?? _brush.color,
      locked: layer.alphaLock,
    );
    layer.addOp(op);
    _rebuildHeightFor(layer);
    _push(_HistoryEntry(
      layerId: layer.id,
      undo: () => layer.detachOp(op),
      redo: () => layer.addOp(op),
    ));
    _bump();
  }

  /// 把选区里的内容擦成透明，可撤销。
  void eraseSelection() {
    final layer = activeLayer;
    final region = _selection;
    if (layer == null || !layer.canDraw || region == null) return;
    _clearRedo();
    final op = EraseRegionOp(region);
    layer.addOp(op);
    _rebuildHeightFor(layer);
    _push(_HistoryEntry(
      layerId: layer.id,
      undo: () => layer.detachOp(op),
      redo: () => layer.addOp(op),
    ));
    _bump();
  }

  void setLayerClipping(String id, bool value) {
    final layer = layerById(id);
    if (layer == null || layer.clipping == value) return;
    layer.clipping = value;
    _bump();
  }

  void setLayerBlend(String id, LayerBlend blend) {
    final layer = layerById(id);
    if (layer == null) return;
    layer.blend = blend;
    layer.invalidate();
    _bump();
  }

  void setLayerMultiply(String id, bool value) {
    setLayerBlend(id, value ? LayerBlend.multiply : LayerBlend.normal);
  }

  // ---------------------------------------------------------------- 图层滤镜

  /// 破坏性但可撤销：把当前图层栅格化，跑一次滤镜，写回成位图操作。
  /// 当前图层的 RGB 直方图（每通道 256 桶），供色阶面板显示。
  Future<List<int>> activeLayerHistogram() async {
    final layer = activeLayer;
    if (layer == null || layer.isEmpty) return List<int>.filled(768, 0);
    final width = canvasSize.width.round();
    final height = canvasSize.height.round();
    final image = layer.picture(canvasSize).toImageSync(width, height);
    final data = await image.toByteData(format: ImageByteFormat.rawRgba);
    image.dispose();
    if (data == null) return List<int>.filled(768, 0);
    return Adjustments.histogram(
      data.buffer.asUint8List(),
      width * height,
    );
  }

  /// 专业调色：作用在当前图层像素上，可撤销，受选区裁切。
  Future<void> applyAdjustment(AdjustmentParams params) async {
    final layer = activeLayer;
    if (layer == null || !layer.canDraw || !layer.visible || layer.isEmpty) {
      return;
    }
    final width = canvasSize.width.round();
    final height = canvasSize.height.round();
    final base = layer.picture(canvasSize).toImageSync(width, height);
    final data = await base.toByteData(format: ImageByteFormat.rawRgba);
    base.dispose();
    if (data == null) return;

    final original = List<LayerOp>.of(layer.ops);
    final job = params.toJob()
      ..['bytes'] = data.buffer.asUint8List()
      ..['w'] = width
      ..['h'] = height;
    final bytes = await compute(runAdjustmentJob, job);

    final completer = Completer<Image>();
    decodeImageFromPixels(
      bytes,
      width,
      height,
      PixelFormat.rgba8888,
      completer.complete,
    );
    var image = await completer.future;
    final region = _selection;
    if (region != null) {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.clipPath(region.toPath(canvasSize), doAntiAlias: true);
      canvas.drawImage(image, Offset.zero, Paint());
      final picture = recorder.endRecording();
      final clipped = picture.toImageSync(width, height);
      picture.dispose();
      image.dispose();
      image = clipped;
    }
    layer.replaceOps([ImageOp(image)]);
    _rebuildHeightFor(layer);
    _clearRedo();
    _push(_HistoryEntry(
      layerId: layer.id,
      undo: () {
        layer.replaceOps(original);
        _rebuildHeightFor(layer);
      },
      redo: () {
        layer.replaceOps([ImageOp(image)]);
        _rebuildHeightFor(layer);
      },
      dispose: () {
        final stillUsed = layer.ops.any(
          (op) => op is ImageOp && identical(op.image, image),
        );
        if (!stillUsed) image.dispose();
      },
    ));
    _bump();
  }

  Future<void> applyLayerFilter({
    required LayerFilterKind kind,
    double amount = 0.5,
    double angle = 0,
    int block = 12,
    CurvePreset curve = CurvePreset.sCurve,
  }) async {
    final layer = activeLayer;
    if (layer == null || !layer.canDraw || !layer.visible || layer.isEmpty) {
      return;
    }
    final width = canvasSize.width.round();
    final height = canvasSize.height.round();
    final picture = layer.picture(canvasSize);
    final base = picture.toImageSync(width, height);
    final data = await base.toByteData(format: ImageByteFormat.rawRgba);
    base.dispose();
    if (data == null) return;

    final original = List<LayerOp>.of(layer.ops);
    final bytes = await compute(runLayerFilterJob, <String, Object?>{
      'bytes': data.buffer.asUint8List(),
      'w': width,
      'h': height,
      'kind': kind.name,
      'amount': amount,
      'angle': angle,
      'block': block,
      'curve': curve.name,
    });

    final completer = Completer<Image>();
    decodeImageFromPixels(bytes, width, height, PixelFormat.rgba8888, completer.complete);
    var image = await completer.future;
    final region = _selection;
    if (region != null) {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.clipPath(region.toPath(canvasSize), doAntiAlias: true);
      canvas.drawImage(image, Offset.zero, Paint());
      final picture = recorder.endRecording();
      final clipped = picture.toImageSync(width, height);
      picture.dispose();
      image.dispose();
      image = clipped;
    }
    layer.replaceOps([ImageOp(image)]);
    _clearRedo();
    _push(_HistoryEntry(
      layerId: layer.id,
      undo: () => layer.replaceOps(original),
      redo: () => layer.replaceOps([ImageOp(image)]),
      dispose: () {
        final stillUsed = layer.ops.any(
          (op) => op is ImageOp && identical(op.image, image),
        );
        if (!stillUsed) image.dispose();
      },
    ));
    _bump();
  }

  // ---------------------------------------------------------------- 液化

  ChannelView _channelView = ChannelView.all;

  ChannelView get channelView => _channelView;

  void setChannelView(ChannelView value) {
    if (_channelView == value) return;
    _channelView = value;
    _bump();
  }

  bool _liquifyActive = false;
  bool _liquifySmudge = false;
  LiquifyMode _liquifyMode = LiquifyMode.push;
  double _liquifySize = 240;
  double _liquifyStrength = 0.5;
  String? _liquifyLayerId;
  List<LayerOp>? _liquifyOriginalOps;
  Uint8List? _liquifyPixels;
  Image? _liquifyPreview;
  Offset? _liquifyLast;
  Timer? _liquifyTimer;
  bool _liquifyChanged = false;
  int _liquifyVersion = 0;
  int _liquifyWidth = 0;
  int _liquifyHeight = 0;

  // ------------------------------------------------------------ 自由变换

  bool _transformActive = false;
  String? _transformLayerId;
  Image? _transformSource;
  List<LayerOp>? _transformOriginalOps;
  Image? _transformOriginalMask;
  Image? _transformOriginalHeight;
  double _transformScale = 1;
  double _transformRotation = 0;
  Offset _transformOffset = Offset.zero;

  bool get transformActive => _transformActive;
  String? get transformLayerId => _transformLayerId;
  Image? get transformSource => _transformSource;
  double get transformScale => _transformScale;
  double get transformRotation => _transformRotation;
  Offset get transformOffset => _transformOffset;

  bool beginTransform() {
    final layer = activeLayer;
    if (layer == null || !layer.canDraw || layer.isEmpty) return false;
    _cancelTransformSession();

    final width = canvasSize.width.round();
    final height = canvasSize.height.round();
    var source = layer.picture(canvasSize).toImageSync(width, height);
    final mask = layer.mask;
    if (mask != null) {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImage(source, Offset.zero, Paint());
      canvas.drawImage(mask, Offset.zero, Paint()..blendMode = BlendMode.dstIn);
      final picture = recorder.endRecording();
      final masked = picture.toImageSync(width, height);
      picture.dispose();
      source.dispose();
      source = masked;
    }

    _transformActive = true;
    _transformLayerId = layer.id;
    _transformSource = source;
    _transformOriginalOps = List<LayerOp>.of(layer.ops);
    _transformOriginalMask = layer.mask;
    _transformOriginalHeight = layer.height;
    _transformScale = 1;
    _transformRotation = 0;
    _transformOffset = Offset.zero;
    _bump();
    return true;
  }

  void transformBy({
    Offset translate = Offset.zero,
    double scaleFactor = 1,
    double rotation = 0,
  }) {
    if (!_transformActive) return;
    _transformOffset += translate;
    if (scaleFactor.isFinite && scaleFactor > 0) {
      _transformScale = (_transformScale * scaleFactor).clamp(0.05, 10.0);
    }
    if (rotation.isFinite) {
      _transformRotation = (_transformRotation + rotation) % (math.pi * 2);
    }
    _bump();
  }

  void resetTransform() {
    if (!_transformActive) return;
    _transformScale = 1;
    _transformRotation = 0;
    _transformOffset = Offset.zero;
    _bump();
  }

  void cancelTransform() {
    if (!_transformActive) return;
    _cancelTransformSession();
    _bump();
  }

  void commitTransform() {
    if (!_transformActive) return;
    final layer = layerById(_transformLayerId);
    final originalOps = _transformOriginalOps;
    if (layer == null || originalOps == null) {
      _cancelTransformSession();
      _bump();
      return;
    }
    final unchanged = (_transformScale - 1).abs() < 1e-3 &&
        _transformRotation.abs() < 1e-3 &&
        _transformOffset.distance < 0.5;
    if (unchanged) {
      _cancelTransformSession();
      _bump();
      return;
    }

    final width = canvasSize.width.round();
    final height = canvasSize.height.round();
    final source = _transformSource;
    final originalMask = _transformOriginalMask;
    final originalHeight = _transformOriginalHeight;
    final baked = source == null
        ? null
        : _renderTransformed(source, width, height);
    final bakedHeight = originalHeight == null
        ? null
        : _renderTransformed(originalHeight, width, height);
    if (baked == null) {
      _cancelTransformSession();
      _bump();
      return;
    }

    layer.replaceOps([ImageOp(baked)]);
    layer.mask = null;
    layer.height = bakedHeight;
    _cancelTransformSession();
    _clearRedo();
    _push(_HistoryEntry(
      layerId: layer.id,
      undo: () {
        layer.replaceOps(originalOps);
        layer.mask = originalMask;
        layer.height = originalHeight;
        _bump();
      },
      redo: () {
        layer.replaceOps([ImageOp(baked)]);
        layer.mask = null;
        layer.height = bakedHeight;
        _bump();
      },
      dispose: () {
        final imageUsed = layer.ops.any(
          (op) => op is ImageOp && identical(op.image, baked),
        );
        if (!imageUsed) baked.dispose();
        if (bakedHeight != null && !identical(layer.height, bakedHeight)) {
          bakedHeight.dispose();
        }
      },
    ));
    _bump();
  }

  Image _renderTransformed(Image source, int width, int height) {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final center = Offset(width / 2, height / 2);
    canvas.translate(
      center.dx + _transformOffset.dx,
      center.dy + _transformOffset.dy,
    );
    canvas.rotate(_transformRotation);
    canvas.scale(_transformScale);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawImage(source, Offset.zero, Paint());
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    return image;
  }

  void _cancelTransformSession() {
    _transformActive = false;
    _transformLayerId = null;
    _transformSource?.dispose();
    _transformSource = null;
    _transformOriginalOps = null;
    _transformOriginalMask = null;
    _transformOriginalHeight = null;
    _transformScale = 1;
    _transformRotation = 0;
    _transformOffset = Offset.zero;
  }

  bool get liquifyActive => _liquifyActive;
  bool get liquifySmudge => _liquifySmudge;
  Image? get liquifyPreview => _liquifyPreview;
  String? get liquifyPreviewLayerId => _liquifyLayerId;
  LiquifyMode get liquifyMode => _liquifyMode;
  double get liquifySize => _liquifySize;
  double get liquifyStrength => _liquifyStrength;

  void enterLiquify() {
    if (_maskLayerId != null) exitMaskEditing();
    _liquifySmudge = false;
    _liquifyActive = true;
    _bump();
  }

  /// 涂抹：和液化共用同一套栅格拖拽，只是固定为推挤、按笔刷大小取范围。
  void enterSmudge() {
    if (_maskLayerId != null) exitMaskEditing();
    _liquifySmudge = true;
    _liquifyMode = LiquifyMode.push;
    _liquifySize = brush.size.clamp(40.0, 800.0);
    _liquifyStrength = 0.65;
    _liquifyActive = true;
    _bump();
  }

  void exitLiquify() {
    cancelLiquify();
    _liquifyActive = false;
    _liquifySmudge = false;
    _bump();
  }

  void setLiquifyMode(LiquifyMode mode) {
    _liquifyMode = mode;
    _bump();
  }

  void setLiquifySize(double value) {
    _liquifySize = value.clamp(20.0, 800.0);
    _bump();
  }

  void setLiquifyStrength(double value) {
    _liquifyStrength = value.clamp(0.05, 1.0);
    _bump();
  }

  /// 起手：把当前图层栅格化，保留原矢量操作用于撤销。
  Future<void> beginLiquify(Offset point) async {
    final layer = activeLayer;
    if (!_liquifyActive ||
        layer == null ||
        layer.isEmpty ||
        !layer.canDraw ||
        !layer.visible ||
        _liquifyPixels != null) {
      return;
    }

    _liquifyLayerId = layer.id;
    _liquifyOriginalOps = List<LayerOp>.of(layer.ops);
    _liquifyWidth = canvasSize.width.round();
    _liquifyHeight = canvasSize.height.round();

    final picture = layer.picture(canvasSize);
    final base = picture.toImageSync(_liquifyWidth, _liquifyHeight);
    final data = await base.toByteData(format: ImageByteFormat.rawRgba);
    base.dispose();
    if (data == null) {
      _liquifyOriginalOps = null;
      _liquifyLayerId = null;
      return;
    }

    _liquifyPixels = data.buffer.asUint8List();
    _liquifyLast = point;
    _liquifyChanged = false;
    _liquifyVersion++;

    final preview = await _decodeLiquifyPixels();
    if (_liquifyPixels == null || !_liquifyActive) {
      preview.dispose();
      return;
    }
    _presentLiquify(preview);
  }

  /// 拖动采样：只重映射笔刷半径内的像素，预览按 ~60ms 节流。
  void liquifyTo(Offset point) {
    final pixels = _liquifyPixels;
    if (pixels == null) return;
    final last = _liquifyLast ?? point;
    final delta = point - last;
    _liquifyLast = point;

    // 快速拖动时按半径的 1/4 拆步，避免一次位移跨过大半把画面整块撕开。
    final radius = _liquifySize / 2;
    final steps = (delta.distance / (radius * 0.25))
        .ceil()
        .clamp(1, 16);
    for (var i = 1; i <= steps; i++) {
      final center = last + delta * (i / steps);
      LiquifyWarp.apply(
        pixels,
        _liquifyWidth,
        _liquifyHeight,
        center: center,
        radius: radius,
        strength: _liquifyStrength,
        mode: _liquifyMode,
        delta: delta / steps.toDouble(),
      );
    }
    _liquifyChanged = true;
    _liquifyVersion++;
    _scheduleLiquifyPreview();
  }

  /// 抬笔：把结果写成一张位图操作，历史里保留原来的矢量操作。
  Future<void> endLiquify() async {
    _liquifyTimer?.cancel();
    _liquifyTimer = null;
    final layer = layerById(_liquifyLayerId ?? '');
    final original = _liquifyOriginalOps;
    if (layer == null || original == null || _liquifyPixels == null) {
      _resetLiquify(restore: false);
      return;
    }
    if (!_liquifyChanged) {
      _resetLiquify(restore: true);
      return;
    }

    _liquifyVersion++;
    final image = await _decodeLiquifyPixels();
    final previous = _liquifyPreview;
    layer.replaceOps([ImageOp(image)]);
    _liquifyPreview = image;
    if (previous != null && !identical(previous, image)) {
      _retireImage(previous);
    }

    _clearRedo();
    _push(_HistoryEntry(
      layerId: layer.id,
      undo: () => layer.replaceOps(original),
      redo: () => layer.replaceOps([ImageOp(image)]),
      dispose: () {
        // 结果图还挂在图层上时不能释放（撤销栈满了被丢弃的情况）。
        final stillUsed = layer.ops.any(
          (op) => op is ImageOp && identical(op.image, image),
        );
        if (!stillUsed) image.dispose();
      },
    ));

    _liquifyPixels = null;
    _liquifyOriginalOps = null;
    _liquifyLast = null;
    _liquifyPreview = null;
    _liquifyLayerId = null;
    _liquifyChanged = false;
    _bump();
  }

  void cancelLiquify() {
    if (_liquifyPixels == null && _liquifyPreview == null) return;
    _resetLiquify(restore: true);
  }

  void _resetLiquify({required bool restore}) {
    _liquifyTimer?.cancel();
    _liquifyTimer = null;
    final preview = _liquifyPreview;
    if (preview != null) _retireImage(preview);
    _liquifyPreview = null;
    _liquifyPixels = null;
    _liquifyOriginalOps = null;
    _liquifyLast = null;
    _liquifyLayerId = null;
    _liquifyChanged = false;
    _bump();
  }

  void _scheduleLiquifyPreview() {
    if (_liquifyTimer != null) return;
    _liquifyTimer = Timer(const Duration(milliseconds: 80), () async {
      _liquifyTimer = null;
      if (!_liquifyActive || _liquifyPixels == null) return;
      final version = _liquifyVersion;
      final image = await _decodeLiquifyPixels();
      if (!_liquifyActive ||
          _liquifyPixels == null ||
          version != _liquifyVersion) {
        // 解码期间又拖了一笔：这张已经过期，丢掉，等最新的那张。
        image.dispose();
        return;
      }
      _presentLiquify(image);
    });
  }

  Future<Image> _decodeLiquifyPixels() {
    final pixels = _liquifyPixels!;
    final completer = Completer<Image>();
    decodeImageFromPixels(
      pixels,
      _liquifyWidth,
      _liquifyHeight,
      PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  void _presentLiquify(Image image) {
    if (layerById(_liquifyLayerId ?? '') == null) {
      image.dispose();
      return;
    }
    final previous = _liquifyPreview;
    _liquifyPreview = image;
    if (previous != null && !identical(previous, image)) {
      _retireImage(previous);
    }
    _bump();
  }

  /// 渲染器可能还握着上一帧的图，等这一帧画完再释放，避免花屏。
  void _retireImage(Image image) {
    SchedulerBinding.instance.addPostFrameCallback((_) => image.dispose());
    SchedulerBinding.instance.scheduleFrame();
  }

  // ---------------------------------------------------------------- 绘制

  /// 把一笔合并进 [layerId]（默认当前图层）。
  void applyStroke(Stroke stroke, {String? layerId}) {
    final target = layerById(layerId) ?? activeLayer;
    if (target == null || !target.canDraw || stroke.isEmpty) return;

    if (_maskLayerId == target.id && target.mask != null) {
      _applyMaskStroke(stroke, target);
      _bump();
      return;
    }

    _clearRedo();
    final tolerance = PerformancePrefs.simplifyTolerance;
    final stored = tolerance > 0 ? stroke.simplified(tolerance) : stroke;
    final op = StrokeOp(
      stroke: stored,
      symmetry: _symmetry,
      // 橡皮会改 alpha，不受锁定约束；画笔按落笔时的状态记下来。
      locked: target.alphaLock && !stroke.brush.erase,
      clip: _selection,
    );
    target.addOp(op);
    _push(_HistoryEntry(
      layerId: target.id,
      undo: () => target.detachOp(op),
      redo: () => target.addOp(op),
    ));
    _applyHeight(target, stored);
    _sleepHiddenLayers();
    _bump();
  }

  void _applyHeight(PaintLayer layer, Stroke stroke) {
    final amount = stroke.brush.settings.height;
    if (amount <= 0.01) return;
    final width = canvasSize.width.round();
    final height = canvasSize.height.round();
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final existing = layer.height;
    if (existing != null) {
      canvas.drawImage(existing, Offset.zero, Paint());
    }
    stroke.paint(
      canvas,
      brushOverride: stroke.brush.copyWith(
        color: const Color(0xFFFFFFFF),
        erase: false,
        opacity: amount.clamp(0.0, 1.0),
      ),
      symmetry: _symmetry,
      documentSize: canvasSize,
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    existing?.dispose();
    layer.height = image;
    layer.invalidate();
    _invalidateDocumentHeight();
  }

  Image? _documentHeight;

  /// 所有图层高度合并成一张文档级高度图，供 shader 采样。
  Image? documentHeightMap() {
    final cached = _documentHeight;
    if (cached != null) return cached;
    Image? result;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    var any = false;
    for (final layer in _layers) {
      final height = layer.height;
      if (height == null) continue;
      any = true;
      canvas.drawImage(height, Offset.zero, Paint());
    }
    if (!any) return null;
    final picture = recorder.endRecording();
    result = picture.toImageSync(
      canvasSize.width.round(),
      canvasSize.height.round(),
    );
    picture.dispose();
    _documentHeight = result;
    return result;
  }

  void _invalidateDocumentHeight() {
    _documentHeight?.dispose();
    _documentHeight = null;
  }

  /// 从矢量笔迹重放高度图：打开文档、撤销/重做后都走这里。
  void _rebuildHeightFor(PaintLayer layer) {
    layer.height?.dispose();
    layer.height = null;
    _invalidateDocumentHeight();
    final strokes = layer.ops
        .whereType<StrokeOp>()
        .where((op) => op.stroke.brush.settings.height > 0.01)
        .toList();
    if (strokes.isEmpty) return;
    final width = canvasSize.width.round();
    final height = canvasSize.height.round();
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    for (final op in strokes) {
      op.stroke.paint(
        canvas,
        brushOverride: op.stroke.brush.copyWith(
          color: const Color(0xFFFFFFFF),
          erase: false,
          opacity: op.stroke.brush.settings.height.clamp(0.0, 1.0),
        ),
        symmetry: op.symmetry,
        documentSize: canvasSize,
      );
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    layer.height = image;
    layer.invalidate();
    _invalidateDocumentHeight();
  }

  void _sleepHiddenLayers() {
    if (!PerformancePrefs.effectiveSleepHidden) return;
    for (final layer in _layers) {
      if (!layer.visible) layer.sleep();
    }
  }

  /// 蒙版里画笔「遮住」（擦 alpha）、橡皮「恢复」（画回白色）。
  void _applyMaskStroke(Stroke stroke, PaintLayer layer) {
    final before = layer.mask;
    if (before == null) return;

    final override = stroke.brush.erase
        ? stroke.brush.copyWith(color: const Color(0xFFFFFFFF), erase: false)
        : stroke.brush.copyWith(color: const Color(0xFFFFFFFF), erase: true);

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImage(before, Offset.zero, Paint());
    stroke.paint(
      canvas,
      brushOverride: override,
      symmetry: _symmetry,
      documentSize: canvasSize,
    );
    final picture = recorder.endRecording();
    final after = picture.toImageSync(
      canvasSize.width.round(),
      canvasSize.height.round(),
    );
    picture.dispose();

    _maskImages.add(after);
    _clearRedo();
    layer.mask = after;
    _push(_HistoryEntry(
      layerId: layer.id,
      undo: () => layer.mask = before,
      redo: () => layer.mask = after,
    ));
  }

  // ------------------------------------------------------------ 油漆桶

  /// 以 [point] 为种子做容差填充，参考的是「眼睛看到的合成结果」。
  Future<void> fillAt(
    Offset point, {
    required Color color,
    required double tolerance,
  }) async {
    final layer = activeLayer;
    if (layer == null || !layer.canDraw || _filling) return;

    final width = canvasSize.width.round();
    final height = canvasSize.height.round();
    final seedX = point.dx.floor();
    final seedY = point.dy.floor();
    if (seedX < 0 || seedY < 0 || seedX >= width || seedY >= height) return;
    final region = _selection;
    if (region != null && !region.contains(point)) return;

    _filling = true;
    try {
      final flat = await _flatten();
      final data = await flat.toByteData(format: ImageByteFormat.rawRgba);
      flat.dispose();
      if (data == null) return;
      final pixels = data.buffer.asUint8List();

      final mask = await _floodFill(
        pixels: pixels,
        width: width,
        height: height,
        seedX: seedX,
        seedY: seedY,
        tolerance: (tolerance.clamp(0.0, 1.0) * 255).round(),
        color: color,
        gap: fillGapDetection,
      );
      if (mask == null) return;

      var result = mask;
      if (region != null) {
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.clipPath(region.toPath(canvasSize), doAntiAlias: true);
        canvas.drawImage(mask, Offset.zero, Paint());
        final picture = recorder.endRecording();
        result = picture.toImageSync(width, height);
        picture.dispose();
        mask.dispose();
      }

      _clearRedo();
      final op = ImageOp(result);
      layer.addOp(op);
      _push(_HistoryEntry(
        layerId: layer.id,
        undo: () => layer.detachOp(op),
        redo: () => layer.addOp(op),
        dispose: () {
          if (!layer.ops.contains(op)) op.image.dispose();
        },
      ));
      _bump();
    } finally {
      _filling = false;
    }
  }

  /// 扫描线填充。返回一张只有填充区域不透明的图；整张都是种子色时返回 null。
  Future<Image?> _floodFill({
    required Uint8List pixels,
    required int width,
    required int height,
    required int seedX,
    required int seedY,
    required int tolerance,
    required Color color,
    required bool gap,
  }) async {
    final total = width * height;
    final visited = Uint8List(total);
    final filled = Uint8List(total * 4);

    final seedOffset = (seedY * width + seedX) * 4;
    final sr = pixels[seedOffset];
    final sg = pixels[seedOffset + 1];
    final sb = pixels[seedOffset + 2];
    final sa = pixels[seedOffset + 3];

    bool matches(int index) {
      final o = index * 4;
      return (pixels[o] - sr).abs() <= tolerance &&
          (pixels[o + 1] - sg).abs() <= tolerance &&
          (pixels[o + 2] - sb).abs() <= tolerance &&
          (pixels[o + 3] - sa).abs() <= tolerance;
    }

    Uint8List? blocked;
    if (gap) {
      final barrier = Uint8List(total);
      for (var i = 0; i < total; i++) {
        if (!matches(i)) barrier[i] = 1;
      }
      final horizontal = Uint8List(total);
      for (var y = 0; y < height; y++) {
        final row = y * width;
        for (var x = 0; x < width; x++) {
          final i = row + x;
          if (barrier[i] == 1 ||
              (x > 0 && barrier[i - 1] == 1) ||
              (x + 1 < width && barrier[i + 1] == 1)) {
            horizontal[i] = 1;
          }
        }
      }
      blocked = Uint8List(total);
      for (var y = 0; y < height; y++) {
        final row = y * width;
        for (var x = 0; x < width; x++) {
          final i = row + x;
          if (horizontal[i] == 1 ||
              (y > 0 && horizontal[i - width] == 1) ||
              (y + 1 < height && horizontal[i + width] == 1)) {
            blocked[i] = 1;
          }
        }
      }
      blocked[seedY * width + seedX] = 0;
    }

    bool allowed(int index) =>
        (blocked == null || blocked[index] == 0) && matches(index);

    // decodeImageFromPixels 要的是预乘 alpha。
    final alpha = (color.a * 255).round();
    final pr = (color.r * 255 * alpha / 255).round();
    final pg = (color.g * 255 * alpha / 255).round();
    final pb = (color.b * 255 * alpha / 255).round();

    final stack = <int>[];
    var filledCount = 0;

    void push(int x, int y) {
      if (y < 0 || y >= height) return;
      final index = y * width + x;
      if (visited[index] != 0 || !allowed(index)) return;
      visited[index] = 1;
      stack.add(index);
    }

    push(seedX, seedY);

    while (stack.isNotEmpty) {
      final index = stack.removeLast();
      final y = index ~/ width;
      final rowStart = y * width;
      var left = index % width;
      var right = left;

      while (left - 1 >= 0) {
        final next = rowStart + left - 1;
        if (visited[next] != 0 || !allowed(next)) break;
        visited[next] = 1;
        left--;
      }
      while (right + 1 < width) {
        final next = rowStart + right + 1;
        if (visited[next] != 0 || !allowed(next)) break;
        visited[next] = 1;
        right++;
      }

      for (var x = left; x <= right; x++) {
        final i = rowStart + x;
        visited[i] = 1;
        final o = i * 4;
        filled[o] = pr;
        filled[o + 1] = pg;
        filled[o + 2] = pb;
        filled[o + 3] = alpha;
        filledCount++;
      }

      for (var dy = -1; dy <= 1; dy += 2) {
        final ny = y + dy;
        if (ny < 0 || ny >= height) continue;
        var span = -1;
        for (var x = left; x <= right + 1; x++) {
          final inside = x <= right &&
              visited[ny * width + x] == 0 &&
              allowed(ny * width + x);
          if (inside && span < 0) {
            span = x;
          } else if (!inside && span >= 0) {
            stack.add(ny * width + span);
            span = -1;
          }
        }
      }
    }

    if (filledCount == 0) return null;
    return _imageFromPixels(filled, width, height);
  }

  // ---------------------------------------------------------------- 取样

  /// 读取画面上某一点的颜色（含图层不透明度和混合结果）。
  Future<Color?> sampleAt(Offset point) async {
    final width = canvasSize.width.round();
    final height = canvasSize.height.round();
    final x = point.dx.floor();
    final y = point.dy.floor();
    if (x < 0 || y < 0 || x >= width || y >= height) return null;

    final Image flat;
    if (sampleMerged) {
      flat = await _flatten();
    } else {
      final layer = activeLayer;
      if (layer == null || layer.isEmpty) return null;
      flat = layer.picture(canvasSize).toImageSync(width, height);
    }
    final data = await flat.toByteData(format: ImageByteFormat.rawRgba);
    flat.dispose();
    if (data == null) return null;

    final pixels = data.buffer.asUint8List();
    final o = (y * width + x) * 4;
    final a = pixels[o + 3];
    if (a == 0) return null;
    // 读回来的是预乘色，还原成直通色。
    return Color.fromARGB(
      a,
      ((pixels[o] * 255) ~/ a).clamp(0, 255),
      ((pixels[o + 1] * 255) ~/ a).clamp(0, 255),
      ((pixels[o + 2] * 255) ~/ a).clamp(0, 255),
    );
  }

  /// 给 AI 的结构化画布参数：只有坐标、图层、帧和效果参数，没有像素。
  Map<String, Object?> aiContext() {
    List<double> rect(Rect value) =>
        [value.left, value.top, value.right, value.bottom];

    final layers = <Map<String, Object?>>[];
    var totalStrokes = 0;
    for (final layer in _layers) {
      if (layer.isBackground || layer.isEmpty) continue;
      final strokes = <Map<String, Object?>>[];
      for (final op in layer.ops) {
        if (op is! StrokeOp) continue;
        final simplified = op.stroke.simplified(2.0);
        final points = simplified.points;
        final step = math.max(1, (points.length / 32).ceil());
        strokes.add({
          'brush': op.stroke.brush.type.name,
          'size': op.stroke.brush.size,
          'erase': op.stroke.brush.erase,
          'points': [
            for (var i = 0; i < points.length; i += step)
              [
                points[i].position.dx,
                points[i].position.dy,
                points[i].pressure,
              ],
          ],
          'bounds': rect(op.stroke.bounds),
        });
        if (strokes.length >= 80) break;
      }
      totalStrokes += strokes.length;
      layers.add({
        'name': layer.name,
        'visible': layer.visible,
        'opacity': layer.opacity,
        'blend': layer.blend.name,
        'alphaLock': layer.alphaLock,
        'clipping': layer.clipping,
        'bounds': rect(layer.documentBounds(canvasSize)),
        'strokes': strokes,
      });
    }

    final selection = _selection;
    final selectionData = selection == null
        ? null
        : {
            'bounds': rect(selection.rect),
            'inverted': selection.inverted,
            'points': [
              for (var i = 0;
                  i < selection.points.length;
                  i += math.max(1, (selection.points.length / 64).ceil()))
                [selection.points[i].dx, selection.points[i].dy],
            ],
          };

    return {
      'source': 'vector-coordinates',
      'canvas': {
        'width': canvasSize.width,
        'height': canvasSize.height,
      },
      'activeLayer': activeLayer?.name,
      'layers': layers,
      'totalStrokes': totalStrokes,
      'selection': selectionData,
      'effects': {
        'light': effects.hasLight,
        'lightAngle': effects.lightAngle,
        'lightIntensity': effects.lightIntensity,
        'bands': effects.lightBands,
        'relief': effects.relief,
      },
    };
  }

  // ---------------------------------------------------------------- 导出

  /// 文档缩略图（PNG），主界面「最近」列表用。
  Future<Uint8List?> thumbnailPng({int maxWidth = 240}) async {
    final scale = (maxWidth / canvasSize.width).clamp(0.02, 1.0);
    final image = await _flatten(scale: scale);
    final data = await image.toByteData(format: ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  }

  /// 把当前选区里的内容裁出来当笔尖。返回的 Image 由调用方负责释放。
  Future<Image?> captureBrushTip({int maxSize = 512}) async {
    final region = _selection;
    final layer = activeLayer;
    if (region == null || layer == null || layer.isEmpty) return null;
    final rect = region.rect.intersect(Offset.zero & canvasSize);
    if (rect.width < 2 || rect.height < 2) return null;
    final longest = math.max(rect.width, rect.height);
    final scale = math.min(1.0, maxSize / longest);
    final width = math.max(1, (rect.width * scale).round());
    final height = math.max(1, (rect.height * scale).round());
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(scale);
    canvas.translate(-rect.left, -rect.top);
    canvas.clipPath(region.toPath(canvasSize), doAntiAlias: true);
    canvas.drawPicture(layer.picture(canvasSize));
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    return image;
  }

  Future<Uint8List?> exportPng() async {
    final flat = await _flatten();
    final data = await flat.toByteData(format: ImageByteFormat.png);
    flat.dispose();
    return data?.buffer.asUint8List();
  }

  /// 导出指定格式。SVG 由矢量笔迹生成真正的路径。
  Future<Uint8List?> exportBytes(
    ExportFormat format, {
    int quality = 92,
    double scale = 1,
    double bleedPx = 0,
    bool cropMarks = false,
  }) async {
    final withBleed = bleedPx > 0.5 || cropMarks;
    if (format == ExportFormat.svg) {
      final png = await exportPng();
      if (png == null) return null;
      final width = canvasSize.width.round();
      final height = canvasSize.height.round();
      final svg = '<svg xmlns="http://www.w3.org/2000/svg" width="$width" '
          'height="$height" viewBox="0 0 $width $height">'
          '<image width="$width" height="$height" '
          'href="data:image/png;base64,${base64Encode(png)}"/></svg>';
      return Uint8List.fromList(utf8.encode(svg));
    }

    if (format == ExportFormat.png && scale == 1 && !withBleed) {
      return exportPng();
    }

    var flat = await _flatten(scale: scale);
    if (withBleed) {
      flat = await _withBleed(flat, bleedPx, cropMarks);
    }
    final width = flat.width;
    final height = flat.height;

    if (format == ExportFormat.png) {
      final data = await flat.toByteData(format: ImageByteFormat.png);
      flat.dispose();
      return data?.buffer.asUint8List();
    }

    final raw = await flat.toByteData(format: ImageByteFormat.rawRgba);
    flat.dispose();
    if (raw == null) return null;

    // 合成结果始终带白纸底，alpha 全不透明，预乘与非预乘一致。
    final source = img.Image.fromBytes(
      width: width,
      height: height,
      bytes: raw.buffer,
      numChannels: 4,
      order: img.ChannelOrder.rgba,
    );
    final rgb = source.convert(numChannels: 3);
    return switch (format) {
      ExportFormat.jpeg => img.encodeJpg(rgb, quality: quality.clamp(40, 100)),
      ExportFormat.tiff => img.encodeTiff(rgb),
      _ => null,
    };
  }

  /// 把画布切成 rows×cols 张图。只支持 PNG/JPEG，返回文件名、MIME 和字节。
  Future<List<({String name, Uint8List bytes, String mime, String ext})>?>
      exportSlices({
    required int rows,
    required int cols,
    ExportFormat format = ExportFormat.png,
    int quality = 92,
  }) async {
    if (rows < 1 || cols < 1 || rows * cols <= 1) return null;
    final flat = await _flatten();
    final width = flat.width;
    final height = flat.height;
    final out = <({String name, Uint8List bytes, String mime, String ext})>[];
    try {
      for (var r = 0; r < rows; r++) {
        final y0 = (height * r / rows).round();
        final y1 = (height * (r + 1) / rows).round();
        for (var c = 0; c < cols; c++) {
          final x0 = (width * c / cols).round();
          final x1 = (width * (c + 1) / cols).round();
          final tw = (x1 - x0).clamp(1, width);
          final th = (y1 - y0).clamp(1, height);
          final recorder = PictureRecorder();
          final canvas = Canvas(recorder);
          canvas.drawImageRect(
            flat,
            Rect.fromLTWH(
              x0.toDouble(),
              y0.toDouble(),
              tw.toDouble(),
              th.toDouble(),
            ),
            Offset.zero & Size(tw.toDouble(), th.toDouble()),
            Paint()..filterQuality = FilterQuality.medium,
          );
          final picture = recorder.endRecording();
          final tile = await picture.toImage(tw, th);
          picture.dispose();
          Uint8List? bytes;
          if (format == ExportFormat.jpeg) {
            final raw = await tile.toByteData(format: ImageByteFormat.rawRgba);
            if (raw != null) {
              final source = img.Image.fromBytes(
                width: tw,
                height: th,
                bytes: raw.buffer,
                numChannels: 4,
                order: img.ChannelOrder.rgba,
              );
              bytes = img.encodeJpg(
                source.convert(numChannels: 3),
                quality: quality.clamp(40, 100),
              );
            }
          } else {
            final data = await tile.toByteData(format: ImageByteFormat.png);
            bytes = data?.buffer.asUint8List();
          }
          tile.dispose();
          if (bytes == null) return null;
          final ext =
              format == ExportFormat.jpeg ? 'jpg' : 'png';
          out.add((
            name: 'slice-r${r + 1}c${c + 1}.$ext',
            bytes: bytes,
            mime: format == ExportFormat.jpeg ? 'image/jpeg' : 'image/png',
            ext: ext,
          ));
        }
      }
    } finally {
      flat.dispose();
    }
    return out;
  }

  /// 给成品加出血边和白边裁切线。裁切线画在出血区里，不会压到画面。
  Future<Image> _withBleed(Image source, double bleed, bool cropMarks) async {
    final pad = bleed.round().clamp(0, 400);
    final width = source.width + pad * 2;
    final height = source.height + pad * 2;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..color = C.paper,
    );
    canvas.drawImage(source, Offset(pad.toDouble(), pad.toDouble()), Paint());
    if (cropMarks && pad > 2) {
      final mark = Paint()
        ..color = const Color(0xFF000000)
        ..strokeWidth = 1.5;
      final len = pad.toDouble().clamp(6.0, 24.0);
      final left = pad.toDouble();
      final top = pad.toDouble();
      final right = left + source.width;
      final bottom = top + source.height;
      for (final corner in [
        (left, top, 1.0, 1.0),
        (right, top, -1.0, 1.0),
        (left, bottom, 1.0, -1.0),
        (right, bottom, -1.0, -1.0),
      ]) {
        final dx = corner.$3;
        final dy = corner.$4;
        canvas.drawLine(
          Offset(corner.$1 + dx * 2, corner.$2),
          Offset(corner.$1 + dx * len, corner.$2),
          mark,
        );
        canvas.drawLine(
          Offset(corner.$1, corner.$2 + dy * 2),
          Offset(corner.$1, corner.$2 + dy * len),
          mark,
        );
      }
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    source.dispose();
    return image;
  }

  Future<Image> _flatten({double scale = 1}) async {
    final width = (canvasSize.width * scale).round();
    final height = (canvasSize.height * scale).round();
    final rect = Offset.zero & canvasSize;

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(scale);
    // 纸张本身不参与滤镜：它是「表面」，不是作品内容。
    canvas.drawRect(rect, Paint()..color = C.paper);

    final effects = _effects;
    if (!effects.isNeutral) {
      canvas.saveLayer(
        rect,
        Paint()
          ..colorFilter = effects.colorFilter
          ..imageFilter = effects.imageFilter,
      );
    }

    final adjustments = _layers
        .where((layer) => layer.isAdjustment && layer.visible)
        .toList();
    for (final adjustment in adjustments.reversed) {
      canvas.saveLayer(
        rect,
        Paint()..colorFilter = ColorFilter.matrix(adjustment.adjustment!.matrix),
      );
    }
    for (final layer in _layers) {
      if (layer.isAdjustment) {
        if (layer.visible) canvas.restore();
        continue;
      }
      if (!layer.visible ||
          layer.isBackground ||
          layer.reference ||
          layer.isEmpty) {
        continue;
      }
      canvas.saveLayer(
        rect,
        Paint()..color = Color.fromRGBO(0, 0, 0, layer.opacity),
      );
      final style = layer.style;
      if (style != null && style.enabled) {
        paintLayerStyle(canvas, layer.picture(canvasSize), rect, style);
      }
      canvas.drawPicture(layer.picture(canvasSize));
      if (layer.mask != null) {
        canvas.drawImage(
          layer.mask!,
          Offset.zero,
          Paint()..blendMode = BlendMode.dstIn,
        );
      }
      canvas.restore();
    }

    if (!effects.isNeutral) {
      effects.paintLight(canvas, rect);
      canvas.restore();
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    return image;
  }

  Future<Image> _imageFromPixels(Uint8List pixels, int width, int height) {
    final completer = Completer<Image>();
    decodeImageFromPixels(
      pixels,
      width,
      height,
      PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  // ---------------------------------------------------------------- 历史

  void _push(_HistoryEntry entry) {
    _undo.add(entry);
    while (_undo.length > undoLimit) {
      _undo.removeAt(0).dispose?.call();
    }
  }

  void _clearRedo() {
    for (final entry in _redo) {
      entry.dispose?.call();
    }
    _redo.clear();
  }

  void undo() {
    while (_undo.isNotEmpty) {
      final entry = _undo.removeLast();
      if (layerById(entry.layerId) == null) {
        entry.dispose?.call();
        continue;
      }
      entry.undo();
      final layer = layerById(entry.layerId);
      if (layer != null) _rebuildHeightFor(layer);
      _redo.add(entry);
      if (entry.layerId == _maskLayerId &&
          layerById(entry.layerId)?.mask == null) {
        _maskLayerId = null;
      }
      _bump();
      return;
    }
  }

  void redo() {
    while (_redo.isNotEmpty) {
      final entry = _redo.removeLast();
      if (layerById(entry.layerId) == null) {
        entry.dispose?.call();
        continue;
      }
      entry.redo();
      final layer = layerById(entry.layerId);
      if (layer != null) _rebuildHeightFor(layer);
      _undo.add(entry);
      _bump();
      return;
    }
  }

  // ---------------------------------------------------------------- 图层

  void selectLayer(String id) {
    if (_activeId == id) return;
    if (_liquifyPixels != null) cancelLiquify();
    final layer = layerById(id);
    if (layer == null || (!layer.canDraw && !layer.isAdjustment)) return;
    _activeId = id;
    if (_maskLayerId != id) _maskLayerId = null;
    _bump();
  }

  void toggleVisibility(String id) {
    final layer = layerById(id);
    if (layer == null) return;
    layer.visible = !layer.visible;
    if (!layer.visible && PerformancePrefs.effectiveSleepHidden) {
      layer.sleep();
    }
    _bump();
  }

  void setLayerStyle(String id, LayerStyle? style) {
    final layer = layerById(id);
    if (layer == null || !layer.canDraw) return;
    layer.style = (style != null && style.enabled) ? style : null;
    layer.invalidate();
    _bump();
  }

  void setLayerReference(String id, bool value) {
    final layer = layerById(id);
    if (layer == null || layer.isBackground) return;
    layer.reference = value;
    _bump();
  }

  void setLayerOpacity(String id, double opacity) {
    final layer = layerById(id);
    if (layer == null) return;
    layer.opacity = opacity.clamp(0.0, 1.0);
    _bump();
  }

  void setAlphaLock(String id, bool value) {
    final layer = layerById(id);
    if (layer == null || !layer.canDraw) return;
    layer.setAlphaLock(value);
    _bump();
  }

  /// 给当前图层加蒙版并进入蒙版编辑；已有蒙版则切换进入/退出。
  void toggleMaskEditing(String id) {
    final layer = layerById(id);
    if (layer == null || !layer.canDraw) return;

    if (layer.mask == null) {
      final mask = _whiteMask();
      layer.mask = mask;
      _clearRedo();
      _push(_HistoryEntry(
        layerId: layer.id,
        undo: () {
          layer.mask = null;
          if (_maskLayerId == layer.id) _maskLayerId = null;
        },
        redo: () => layer.mask = mask,
      ));
      _activeId = layer.id;
      _maskLayerId = layer.id;
      _bump();
      return;
    }

    _maskLayerId = _maskLayerId == id ? null : id;
    _activeId = id;
    _bump();
  }

  void exitMaskEditing() {
    if (_maskLayerId == null) return;
    _maskLayerId = null;
    _bump();
  }

  Image _whiteMask() {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Offset.zero & canvasSize,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      canvasSize.width.round(),
      canvasSize.height.round(),
    );
    picture.dispose();
    _maskImages.add(image);
    return image;
  }

  PaintLayer? addLayer() {
    final layer = PaintLayer(
      id: _nextId(),
      name: t('图层 {n}', {'n': '${paintLayerCount + 1}'}),
      groupId: activeLayer?.groupId,
    );
    _layers.add(layer);
    _activeId = layer.id;
    _maskLayerId = null;
    _clearRedo();
    _bump();
    return layer;
  }

  /// 复制图层：位图操作复制出独立图像，矢量/文字操作直接复用（不可变）。
  Future<PaintLayer?> duplicateLayer(String id) async {
    final source = layerById(id);
    if (source == null || source.isBackground) return null;
    final ops = <LayerOp>[];
    for (final op in source.ops) {
      switch (op) {
        case ImageOp():
          final data = await op.image.toByteData(
            format: ImageByteFormat.png,
          );
          if (data == null) continue;
          final codec = await instantiateImageCodec(data.buffer.asUint8List());
          final frame = await codec.getNextFrame();
          ops.add(ImageOp(frame.image));
        case _:
          ops.add(op);
      }
    }
    Image? mask;
    final sourceMask = source.mask;
    if (sourceMask != null) {
      final data = await sourceMask.toByteData(format: ImageByteFormat.png);
      if (data != null) {
        final codec = await instantiateImageCodec(data.buffer.asUint8List());
        final frame = await codec.getNextFrame();
        mask = frame.image;
      }
    }
    final copy = PaintLayer(
      id: _nextId(),
      name: '${source.name} ${t('副本')}',
      visible: source.visible,
      opacity: source.opacity,
      groupId: source.groupId,
    )
      ..alphaLock = source.alphaLock
      ..clipping = source.clipping
      ..blend = source.blend
      ..z = source.z
      ..vectorMask = source.vectorMask
      ..adjustment = source.adjustment
      ..style = source.style;
    if (mask != null) {
      copy.mask = mask;
      _maskImages.add(mask);
    }
    copy.replaceOps(ops);
    final index = _layers.indexOf(source);
    _layers.insert(index + 1, copy);
    _activeId = copy.id;
    _maskLayerId = null;
    _clearRedo();
    _bump();
    return copy;
  }

  /// 向下合并：只处理相邻、普通混合的绘制层。返回是否成功。
  Future<bool> mergeDown(String id) async {
    final index = _layers.indexWhere((l) => l.id == id);
    if (index <= 0) return false;
    final upper = _layers[index];
    final lower = _layers[index - 1];
    if (!upper.canDraw ||
        !lower.canDraw ||
        upper.adjustment != null ||
        lower.adjustment != null) {
      return false;
    }
    if (upper.blend != LayerBlend.normal ||
        lower.blend != LayerBlend.normal ||
        upper.clipping ||
        upper.reference ||
        lower.reference) {
      return false;
    }

    final rect = Offset.zero & canvasSize;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    void drawLayer(PaintLayer layer) {
      canvas.saveLayer(
        rect,
        Paint()..color = Color.fromRGBO(0, 0, 0, layer.opacity),
      );
      final vectorMask = layer.vectorMask;
      if (vectorMask != null) {
        canvas.clipPath(vectorMask.toPath(canvasSize), doAntiAlias: true);
      }
      final style = layer.style;
      if (style != null && style.enabled) {
        paintLayerStyle(canvas, layer.picture(canvasSize), rect, style);
      }
      canvas.drawPicture(layer.picture(canvasSize));
      final mask = layer.mask;
      if (mask != null) {
        canvas.drawImage(
          mask,
          Offset.zero,
          Paint()..blendMode = BlendMode.dstIn,
        );
      }
      canvas.restore();
    }

    drawLayer(lower);
    drawLayer(upper);
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      canvasSize.width.round(),
      canvasSize.height.round(),
    );
    picture.dispose();

    final lowerOps = List<LayerOp>.of(lower.ops);
    final lowerOpacity = lower.opacity;
    final lowerMask = lower.mask;
    final lowerVectorMask = lower.vectorMask;
    final lowerStyle = lower.style;
    final lowerHeight = lower.height;
    final upperIndex = index;

    lower.replaceOps([ImageOp(image)]);
    lower.opacity = 1;
    lower.mask = null;
    lower.vectorMask = null;
    lower.style = null;
    lower.height = null;
    _layers.removeAt(index);
    _activeId = lower.id;
    _maskLayerId = null;
    _clearRedo();
    _push(_HistoryEntry(
      layerId: lower.id,
      undo: () {
        lower.replaceOps(lowerOps);
        lower.opacity = lowerOpacity;
        lower.mask = lowerMask;
        lower.vectorMask = lowerVectorMask;
        lower.style = lowerStyle;
        lower.height = lowerHeight;
        if (!_layers.contains(upper)) {
          _layers.insert(upperIndex, upper);
        }
        _bump();
      },
      redo: () {
        lower.replaceOps([ImageOp(image)]);
        lower.opacity = 1;
        lower.mask = null;
        lower.vectorMask = null;
        lower.style = null;
        lower.height = null;
        _layers.remove(upper);
        _activeId = lower.id;
        _bump();
      },
    ));
    _bump();
    return true;
  }

  /// 展平：把所有绘制层合成一张位图，调整层保留。组/剪贴层先不处理。
  Future<bool> flattenLayers() async {
    final paints = _layers
        .where((l) => l.canDraw && l.adjustment == null && !l.reference)
        .toList();
    if (paints.length <= 1) return false;
    if (paints.any((l) => l.groupId != null || l.clipping)) return false;

    final rect = Offset.zero & canvasSize;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    void drawLayer(PaintLayer layer) {
      if (!layer.visible) return;
      canvas.saveLayer(
        rect,
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, layer.opacity)
          ..blendMode = layer.blend.mode,
      );
      final vectorMask = layer.vectorMask;
      if (vectorMask != null) {
        canvas.clipPath(vectorMask.toPath(canvasSize), doAntiAlias: true);
      }
      final style = layer.style;
      if (style != null && style.enabled) {
        paintLayerStyle(canvas, layer.picture(canvasSize), rect, style);
      }
      canvas.drawPicture(layer.picture(canvasSize));
      final mask = layer.mask;
      if (mask != null) {
        canvas.drawImage(
          mask,
          Offset.zero,
          Paint()..blendMode = BlendMode.dstIn,
        );
      }
      canvas.restore();
    }

    for (final layer in paints) {
      drawLayer(layer);
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      canvasSize.width.round(),
      canvasSize.height.round(),
    );
    picture.dispose();

    final host = paints.first;
    final originalLayers = List<PaintLayer>.of(_layers);
    final hostOps = List<LayerOp>.of(host.ops);
    final hostOpacity = host.opacity;
    final hostMask = host.mask;
    final hostVectorMask = host.vectorMask;
    final hostStyle = host.style;
    final hostHeight = host.height;
    void applyMerged() {
      _layers
        ..clear()
        ..addAll(originalLayers.where(
          (l) => !paints.contains(l) || identical(l, host),
        ));
      host
        ..replaceOps([ImageOp(image)])
        ..opacity = 1
        ..mask = null
        ..vectorMask = null
        ..style = null
        ..height = null;
      _activeId = host.id;
      _maskLayerId = null;
    }

    void restoreOriginal() {
      _layers
        ..clear()
        ..addAll(originalLayers);
      host
        ..replaceOps(hostOps)
        ..opacity = hostOpacity
        ..mask = hostMask
        ..vectorMask = hostVectorMask
        ..style = hostStyle
        ..height = hostHeight;
      _activeId = host.id;
      _maskLayerId = null;
    }

    applyMerged();
    _clearRedo();
    _push(_HistoryEntry(
      layerId: host.id,
      undo: () {
        restoreOriginal();
        _bump();
      },
      redo: () {
        applyMerged();
        _bump();
      },
    ));
    _bump();
    return true;
  }

  PaintLayer? addAdjustmentLayer() {
    final count = _layers.where((l) => l.isAdjustment).length + 1;
    final layer = PaintLayer(
      id: _nextId(),
      name: t('调整 {n}', {'n': '$count'}),
    )..adjustment = const LayerAdjustment();
    _layers.add(layer);
    _activeId = layer.id;
    _maskLayerId = null;
    _clearRedo();
    _bump();
    return layer;
  }

  void setAdjustment(String id, LayerAdjustment value) {
    final layer = layerById(id);
    if (layer == null || !layer.isAdjustment) return;
    layer.adjustment = value;
    layer.invalidate();
    _bump();
  }

  void removeLayer(String id) {
    final index = _layers.indexWhere((l) => l.id == id);
    if (index < 0) return;
    final layer = _layers[index];
    if (layer.isBackground) return;
    if (!layer.isAdjustment && paintLayerCount <= 1) return;

    // 先清掉这一层的历史（此时图层还在，能判断哪些图像仍被引用），再释放图层。
    _purgeLayerHistory(id);
    _layers.removeAt(index);
    _maskImages.remove(layer.mask);
    layer.dispose();
    if (_maskLayerId == id) _maskLayerId = null;
    if (_activeId == id) {
      _activeId = _layers.lastWhere((l) => l.canDraw).id;
    }
    _bump();
  }

  void _purgeLayerHistory(String id) {
    for (final entry in _undo.where((e) => e.layerId == id)) {
      entry.dispose?.call();
    }
    for (final entry in _redo.where((e) => e.layerId == id)) {
      entry.dispose?.call();
    }
    _undo.removeWhere((e) => e.layerId == id);
    _redo.removeWhere((e) => e.layerId == id);
  }

  /// 清空当前图层的内容（可撤销）。
  void clearLayer() {
    final layer = activeLayer;
    if (layer == null || !layer.canDraw || layer.isEmpty) return;
    _clearRedo();

    final removed = List<LayerOp>.of(layer.ops);
    layer.clearOps();
    _push(_HistoryEntry(
      layerId: layer.id,
      undo: () {
        for (final op in removed) {
          layer.addOp(op);
        }
      },
      redo: () => layer.clearOps(),
      dispose: () {
        for (final op in removed) {
          if (!layer.ops.contains(op) && op is ImageOp) op.image.dispose();
        }
      },
    ));
    _bump();
  }

  /// 清空所有图层的内容和蒙版（不可撤销，调用方必须先确认）。
  void clearCanvas() {
    for (final layer in _layers) {
      _purgeLayerHistory(layer.id);
      for (final op in layer.ops) {
        if (op is ImageOp) op.image.dispose();
      }
      layer.clearOps();
      _maskImages.remove(layer.mask);
      layer.mask?.dispose();
      layer.mask = null;
      layer.invalidate();
    }
    _undo.clear();
    _redo.clear();
    _maskLayerId = null;
    _activeId = _layers.lastWhere((l) => l.canDraw).id;
    _bump();
  }

  void _bump() {
    _revision++;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _liquifyTimer?.cancel();
    _liquifyTimer = null;
    _liquifyPreview?.dispose();
    _liquifyPreview = null;
    _disposed = true;
    final liveMasks = <Image>{
      for (final layer in _layers)
        if (layer.mask != null) layer.mask!,
    };
    for (final layer in _layers) {
      _purgeLayerHistory(layer.id);
      _maskImages.remove(layer.mask);
      layer.dispose();
    }
    for (final image in _maskImages) {
      if (!liveMasks.contains(image)) image.dispose();
    }
    _maskImages.clear();
    for (final tip in _tips) {
      tip.image.dispose();
    }
    _undo.clear();
    _redo.clear();
    super.dispose();
  }
}
