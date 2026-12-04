import 'dart:ui' as ui;

import 'package:co2/i18n/i18n.dart';

import 'layer_op.dart';
import 'layer_adjustment.dart';
import 'layer_style.dart';
import 'selection.dart';
import 'text_op.dart';

enum LayerBlend { normal, multiply, screen, overlay, softLight, darken, lighten }

extension LayerBlendInfo on LayerBlend {
  String get label => switch (this) {
        LayerBlend.normal => t('正常'),
        LayerBlend.multiply => t('正片叠底'),
        LayerBlend.screen => t('滤色'),
        LayerBlend.overlay => t('叠加'),
        LayerBlend.softLight => t('柔光'),
        LayerBlend.darken => t('变暗'),
        LayerBlend.lighten => t('变亮'),
      };

  ui.BlendMode get mode => switch (this) {
        LayerBlend.normal => ui.BlendMode.srcOver,
        LayerBlend.multiply => ui.BlendMode.multiply,
        LayerBlend.screen => ui.BlendMode.screen,
        LayerBlend.overlay => ui.BlendMode.overlay,
        LayerBlend.softLight => ui.BlendMode.softLight,
        LayerBlend.darken => ui.BlendMode.darken,
        LayerBlend.lighten => ui.BlendMode.lighten,
      };
}

/// 一个图层。
///
/// 内容是操作序列而不是一张位图：笔迹是矢量，填充/导入是位图操作。
/// 每层缓存一张 Picture，绘制时一次 drawPicture 重放，缩放时按当前变换
/// 重新光栅化，所以放大不会像素化。
class PaintLayer {
  PaintLayer({
    required this.id,
    required this.name,
    this.visible = true,
    this.opacity = 1.0,
    this.isBackground = false,
    this.groupId,
  });

  final String id;
  String name;
  bool visible;
  double opacity;
  final bool isBackground;

  /// 锁定透明度（Alpha）：之后的笔迹只作用于已有像素，不会画出新的 alpha。
  bool alphaLock = false;

  /// Photoshop 那组混合模式；opacity 仍是独立可调项。
  LayerBlend blend = LayerBlend.normal;

  /// 剪贴蒙版：只显示在下方同组图层的 alpha 范围内。
  bool clipping = false;

  /// 参考图层：参与预览，但不进导出成品。
  bool reference = false;

  bool get multiply => blend == LayerBlend.multiply;

  /// -1..1 深度。只在倾斜预览里产生视差，导出仍按正视图。
  double z = 0;

  /// 所属组；null 表示在根层级。
  String? groupId;

  final List<LayerOp> ops = [];

  /// 图层蒙版：alpha 通道即可见度（1 显示 / 0 隐藏）。null 表示没有蒙版。
  ui.Image? mask;

  /// 矢量蒙版：用路径裁切整层，非破坏，随时可清。
  SelectionRegion? vectorMask;

  /// 调整图层：非空时这一层不存内容，只对下方图层做颜色调整。
  LayerAdjustment? adjustment;

  /// 图层样式：描边/投影/发光，非破坏。
  LayerStyle? style;

  bool get hasStyle => style?.enabled ?? false;

  bool get isAdjustment => adjustment != null;

  /// 笔触高度图（灰度 + alpha），用于 2.5D 光照。
  ui.Image? height;

  ui.Picture? _picture;
  ui.Rect? _boundsCache;
  bool _dirty = true;
  bool _hasEraser = false;

  bool get canDraw => !isBackground && adjustment == null;
  bool get isEmpty => ops.isEmpty;
  bool get hasEraser => _hasEraser;

  void addOp(LayerOp op) {
    ops.add(op);
    _boundsCache = null;
    if (op is StrokeOp && op.stroke.brush.erase) _hasEraser = true;
    _dirty = true;
  }

  /// 从列表里摘掉一个操作，但不释放它——撤销/重做还要用。
  void detachOp(LayerOp op) {
    ops.remove(op);
    _boundsCache = null;
    _recomputeEraser();
    _dirty = true;
  }

  void clearOps() {
    ops.clear();
    _boundsCache = null;
    _hasEraser = false;
    _dirty = true;
  }

  /// 整体替换操作序列（液化把本层栅格化时用）。
  void replaceOps(List<LayerOp> next) {
    ops
      ..clear()
      ..addAll(next);
    _boundsCache = null;
    _recomputeEraser();
    _dirty = true;
  }

  void invalidate() {
    _dirty = true;
    _boundsCache = null;
  }

  /// 图层内容的文档坐标包围盒。填充/渐变/擦除都覆盖整幅，直接算全幅。
  ui.Rect documentBounds(ui.Size document) {
    final cached = _boundsCache;
    if (cached != null) return cached;
    ui.Rect? result;
    for (final op in ops) {
      final ui.Rect rect;
      switch (op) {
        case StrokeOp():
          rect = op.stroke.bounds;
        case ImageOp() || GradientOp() || EraseRegionOp() || FillRegionOp():
          rect = ui.Offset.zero & document;
        case TextOp():
          rect = op.rotatedBounds(document).inflate(4);
        default:
          rect = ui.Offset.zero & document;
      }
      result = result == null ? rect : result.expandToInclude(rect);
    }
    return _boundsCache = result ?? ui.Rect.zero;
  }

  /// 释放缓存的 Picture；下次可见时按操作重放重建。
  void sleep() {
    _picture?.dispose();
    _picture = null;
    _dirty = true;
  }

  void setAlphaLock(bool value) {
    if (alphaLock == value) return;
    alphaLock = value;
    _dirty = true;
  }

  void _recomputeEraser() {
    _hasEraser = ops.any((op) => op is StrokeOp && op.stroke.brush.erase);
  }

  /// 图层内容重放用的 Picture（文档坐标）。
  ///
  /// 只有带擦除笔迹时才在内部开一个组——擦除是 dstOut，不隔离的话
  /// 会穿透到下面的图层。
  ui.Picture picture(ui.Size documentSize) {
    final cached = _picture;
    if (cached != null && !_dirty) return cached;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    // 擦除和 Alpha 锁定都要把本层隔离成组：dstOut/srcATop 只作用于组内。
    final needsGroup = _hasEraser ||
        alphaLock ||
        ops.any((op) =>
            op is EraseRegionOp || (op is StrokeOp && op.locked));
    if (needsGroup) {
      canvas.saveLayer(ui.Offset.zero & documentSize, ui.Paint());
    }
    for (final op in ops) {
      op.paint(canvas, documentSize);
    }
    if (needsGroup) canvas.restore();

    final picture = recorder.endRecording();
    cached?.dispose();
    _picture = picture;
    _dirty = false;
    return picture;
  }

  void dispose() {
    _picture?.dispose();
    _picture = null;
    mask?.dispose();
    mask = null;
    height?.dispose();
    height = null;
    for (final op in ops) {
      if (op is ImageOp) op.image.dispose();
    }
    ops.clear();
  }
}
