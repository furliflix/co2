import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../../design/co2_colors.dart';
import '../model/brush.dart';
import '../model/export_format.dart';
import '../model/layer.dart';
import '../model/perspective.dart';
import '../model/stroke.dart';
import '../model/symmetry.dart';

/// 撤销快照指向的槽位：图层内容或图层蒙版。
enum _Slot { content, mask }

/// 一步撤销需要的全部信息：哪一层、哪个槽位、这一步之前是什么样子。
class _Snapshot {
  const _Snapshot(this.layerId, this.slot, this.image);

  final String layerId;
  final _Slot slot;

  /// null 表示该槽位当时还是空的。
  final Image? image;
}

/// 文档状态：图层栈、当前图层的栅格内容、撤销/重做、填充与取样。
///
/// 每落一笔就把目标图层重新栅格化一次。用 `toImageSync` 而不是异步的
/// `toImage`，是因为笔迹提交必须是同步的——否则连笔时后续笔画会落在旧底图上。
class PaintController extends ChangeNotifier {
  PaintController({required this.canvasSize, this.undoLimit = 10})
      : _brush = const Brush() {
    _layers.addAll([
      PaintLayer(id: 'background', name: '背景', isBackground: true),
      PaintLayer(id: _nextId(), name: '图层 1'),
    ]);
    _activeId = _layers.last.id;
  }

  final Size canvasSize;
  final int undoLimit;

  final List<PaintLayer> _layers = [];
  final List<_Snapshot> _undo = [];
  final List<_Snapshot> _redo = [];
  final List<BrushTip> _tips = [];

  Brush _brush;
  Symmetry _symmetry = const Symmetry();
  PerspectiveGuide _perspective = const PerspectiveGuide();
  String _activeId = '';
  String? _maskLayerId;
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
  bool get filling => _filling;
  int get revision => _revision;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  PaintLayer? get activeLayer => layerById(_activeId);

  /// 正在编辑蒙版的图层 id；null 表示正常绘制。
  String? get maskLayerId => _maskLayerId;
  bool get maskEditing => _maskLayerId != null;
  PaintLayer? get maskLayer => layerById(_maskLayerId);
  int get paintLayerCount => _layers.where((l) => l.canDraw).length;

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
    // 切到导入笔尖时如果还没有笔尖，落回钢笔，避免画出空笔迹。
    if (type == BrushType.custom && _brush.tip == null) return;
    _brush = _brush.copyWith(type: type);
    _bump();
  }

  void setTip(BrushTip tip) {
    _brush = _brush.copyWith(type: BrushType.custom, tip: tip);
    _bump();
  }

  void setSize(double size) => setBrush(_brush.copyWith(size: size.clamp(1, 400)));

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

  void setFillTolerance(double value) {
    _fillTolerance = value.clamp(0.0, 1.0);
    _bump();
  }

  void addTips(List<BrushTip> tips) {
    if (tips.isEmpty) return;
    _tips.addAll(tips);
    _bump();
  }

  // ---------------------------------------------------------------- 绘制

  /// 把一笔合并进 [layerId]（默认当前图层）。
  void applyStroke(Stroke stroke, {String? layerId}) {
    final target = layerById(layerId) ?? activeLayer;
    if (target == null || !target.canDraw || stroke.isEmpty) return;

    final editingMask = _maskLayerId == target.id && target.mask != null;
    final slot = editingMask ? _Slot.mask : _Slot.content;
    final before = editingMask ? target.mask : target.content;

    _clearRedo();

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    if (before != null) {
      canvas.drawImage(before, Offset.zero, Paint());
    }

    // 蒙版里语义相反：画笔「遮住」（擦掉 alpha），橡皮「恢复」（画回白色）。
    final override = !editingMask
        ? null
        : stroke.brush.erase
            ? stroke.brush.copyWith(color: const Color(0xFFFFFFFF), erase: false)
            : stroke.brush.copyWith(color: const Color(0xFFFFFFFF), erase: true);

    stroke.paint(
      canvas,
      brushOverride: override,
      symmetry: _symmetry,
      documentSize: canvasSize,
    );

    final rastered = _snapshot(recorder, before, target.id, slot);
    if (slot == _Slot.mask) {
      target.mask = rastered;
    } else {
      target.content = rastered;
    }
    _bump();
  }

  /// 用模板把当前图层重新栅格化，并把上一张图交给撤销栈。
  Image _snapshot(
    PictureRecorder recorder,
    Image? before,
    String layerId,
    _Slot slot,
  ) {
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      canvasSize.width.round(),
      canvasSize.height.round(),
    );
    picture.dispose();

    _undo.add(_Snapshot(layerId, slot, before));
    while (_undo.length > undoLimit) {
      _undo.removeAt(0).image?.dispose();
    }
    return image;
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
      );
      if (mask == null) return;

      final before = layer.content;
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      if (before != null) {
        canvas.drawImage(before, Offset.zero, Paint());
      }
      canvas.drawImage(mask, Offset.zero, Paint());
      mask.dispose();
      layer.content = _snapshot(recorder, before, layer.id, _Slot.content);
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
      if (visited[index] != 0 || !matches(index)) return;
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
        if (visited[next] != 0 || !matches(next)) break;
        visited[next] = 1;
        left--;
      }
      while (right + 1 < width) {
        final next = rowStart + right + 1;
        if (visited[next] != 0 || !matches(next)) break;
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
              matches(ny * width + x);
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

    final flat = await _flatten();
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

  /// 导出的 PNG 字节。合成结果含白纸底。
  Future<Uint8List?> exportPng() async {
    final flat = await _flatten();
    final data = await flat.toByteData(format: ImageByteFormat.png);
    flat.dispose();
    return data?.buffer.asUint8List();
  }

  /// 导出指定格式。SVG 是位图内嵌（本 App 是栅格产品，不做矢量化）。
  Future<Uint8List?> exportBytes(
    ExportFormat format, {
    int quality = 92,
  }) async {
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

    if (format == ExportFormat.png) return exportPng();

    final flat = await _flatten();
    final raw = await flat.toByteData(format: ImageByteFormat.rawRgba);
    flat.dispose();
    if (raw == null) return null;

    // 合成结果始终带白纸底，alpha 全不透明，预乘与非预乘一致。
    final source = img.Image.fromBytes(
      width: canvasSize.width.round(),
      height: canvasSize.height.round(),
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

  Future<Image> _flatten() async {
    final width = canvasSize.width.round();
    final height = canvasSize.height.round();
    final rect = Offset.zero & canvasSize;

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(rect, Paint()..color = C.paper);

    for (final layer in _layers) {
      if (!layer.visible || layer.isBackground) continue;
      final image = layer.content;
      if (image == null) continue;
      if (layer.opacity >= 0.999 && layer.mask == null) {
        canvas.drawImage(image, Offset.zero, Paint());
      } else {
        canvas.saveLayer(
          rect,
          Paint()..color = Color.fromRGBO(0, 0, 0, layer.opacity),
        );
        canvas.drawImage(image, Offset.zero, Paint());
        if (layer.mask != null) {
          canvas.drawImage(
            layer.mask!,
            Offset.zero,
            Paint()..blendMode = BlendMode.dstIn,
          );
        }
        canvas.restore();
      }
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

  void undo() {
    while (_undo.isNotEmpty) {
      final snapshot = _undo.removeLast();
      final layer = layerById(snapshot.layerId);
      if (layer == null) {
        snapshot.image?.dispose();
        continue;
      }
      final current =
          snapshot.slot == _Slot.mask ? layer.mask : layer.content;
      _redo.add(_Snapshot(layer.id, snapshot.slot, current));
      if (snapshot.slot == _Slot.mask) {
        layer.mask = snapshot.image;
      } else {
        layer.content = snapshot.image;
      }
      if (layer.mask == null && _maskLayerId == layer.id) {
        _maskLayerId = null;
      }
      _activeId = layer.id;
      _bump();
      return;
    }
  }

  void redo() {
    while (_redo.isNotEmpty) {
      final snapshot = _redo.removeLast();
      final layer = layerById(snapshot.layerId);
      if (layer == null) {
        snapshot.image?.dispose();
        continue;
      }
      final current =
          snapshot.slot == _Slot.mask ? layer.mask : layer.content;
      _undo.add(_Snapshot(layer.id, snapshot.slot, current));
      if (snapshot.slot == _Slot.mask) {
        layer.mask = snapshot.image;
      } else {
        layer.content = snapshot.image;
      }
      if (layer.mask == null && _maskLayerId == layer.id) {
        _maskLayerId = null;
      }
      _activeId = layer.id;
      _bump();
      return;
    }
  }

  /// 清空当前图层的内容（可撤销）。
  void clearLayer() {
    final layer = activeLayer;
    if (layer == null || !layer.canDraw || layer.content == null) return;
    _clearRedo();
    final before = layer.content;
    layer.content = null;
    _undo.add(_Snapshot(layer.id, _Slot.content, before));
    while (_undo.length > undoLimit) {
      _undo.removeAt(0).image?.dispose();
    }
    _bump();
  }

  /// 清空所有图层的内容和蒙版（不可撤销，调用方必须先确认）。
  void clearCanvas() {
    for (final layer in _layers) {
      if (!layer.canDraw) continue;
      layer.content?.dispose();
      layer.content = null;
      layer.mask?.dispose();
      layer.mask = null;
    }
    for (final snapshot in _undo) {
      snapshot.image?.dispose();
    }
    for (final snapshot in _redo) {
      snapshot.image?.dispose();
    }
    _undo.clear();
    _redo.clear();
    _maskLayerId = null;
    _activeId = _layers.lastWhere((l) => l.canDraw).id;
    _bump();
  }

  void _clearRedo() {
    for (final snapshot in _redo) {
      snapshot.image?.dispose();
    }
    _redo.clear();
  }

  // ---------------------------------------------------------------- 图层

  void selectLayer(String id) {
    if (_activeId == id) return;
    final layer = layerById(id);
    if (layer == null || !layer.canDraw) return;
    _activeId = id;
    _bump();
  }

  /// 给当前图层加蒙版并进入蒙版编辑；已有蒙版则切换进入/退出。
  void toggleMaskEditing(String id) {
    final layer = layerById(id);
    if (layer == null || !layer.canDraw) return;

    if (layer.mask == null) {
      _clearRedo();
      layer.mask = _whiteMask();
      // 新建蒙版本身是一步可撤销的操作（before 为 null）。
      _undo.add(_Snapshot(layer.id, _Slot.mask, null));
      while (_undo.length > undoLimit) {
        _undo.removeAt(0).image?.dispose();
      }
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
    return image;
  }

  void toggleVisibility(String id) {
    final layer = layerById(id);
    if (layer == null) return;
    layer.visible = !layer.visible;
    _bump();
  }

  void setLayerOpacity(String id, double opacity) {
    final layer = layerById(id);
    if (layer == null) return;
    layer.opacity = opacity.clamp(0.0, 1.0);
    _bump();
  }

  PaintLayer? addLayer() {
    final layer = PaintLayer(
      id: _nextId(),
      name: '图层 ${paintLayerCount + 1}',
    );
    _layers.add(layer);
    _activeId = layer.id;
    _clearRedo();
    _bump();
    return layer;
  }

  void removeLayer(String id) {
    final index = _layers.indexWhere((l) => l.id == id);
    if (index < 0) return;
    final layer = _layers[index];
    if (!layer.canDraw || paintLayerCount <= 1) return;

    _layers.removeAt(index);
    layer.content?.dispose();
    layer.mask?.dispose();
    if (_maskLayerId == id) _maskLayerId = null;

    for (final snapshot in _undo.where((s) => s.layerId == id)) {
      snapshot.image?.dispose();
    }
    _undo.removeWhere((s) => s.layerId == id);
    for (final snapshot in _redo.where((s) => s.layerId == id)) {
      snapshot.image?.dispose();
    }
    _redo.removeWhere((s) => s.layerId == id);

    if (_activeId == id) {
      _activeId = _layers.lastWhere((l) => l.canDraw).id;
    }
    _bump();
  }

  void _bump() {
    _revision++;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final layer in _layers) {
      layer.content?.dispose();
      layer.mask?.dispose();
    }
    for (final snapshot in _undo) {
      snapshot.image?.dispose();
    }
    for (final snapshot in _redo) {
      snapshot.image?.dispose();
    }
    for (final tip in _tips) {
      tip.image.dispose();
    }
    _undo.clear();
    _redo.clear();
    super.dispose();
  }
}
