import 'dart:ui';

import 'selection.dart';
import 'stroke.dart';
import 'symmetry.dart';

/// 图层里的一步操作。
///
/// 矢量笔迹保留成路径（缩放任意倍率都清晰、能导出真矢量），
/// 填充/导入这类本质上是像素的内容保留成图像——位图不会被强行矢量化。
abstract class LayerOp {
  const LayerOp();

  void paint(Canvas canvas, Size documentSize);
}

class StrokeOp extends LayerOp {
  const StrokeOp({
    required this.stroke,
    this.symmetry = const Symmetry(),
    this.locked = false,
    this.clip,
  });

  final Stroke stroke;
  final Symmetry symmetry;

  /// 落笔时的选区。存在操作上，之后取消选区也不会改变已有笔迹。
  final SelectionRegion? clip;

  /// 落笔时图层是否开了 Alpha 锁定。锁定只影响之后的笔迹，所以记在操作上，
  /// 而不是每帧看图层当前状态。
  final bool locked;

  @override
  void paint(Canvas canvas, Size documentSize) {
    final region = clip;
    if (region != null) {
      canvas.save();
      canvas.clipPath(region.toPath(documentSize), doAntiAlias: true);
    }
    stroke.paint(
      canvas,
      symmetry: symmetry,
      documentSize: documentSize,
      blendMode: locked ? BlendMode.srcATop : null,
    );
    if (region != null) canvas.restore();
  }
}

/// 把选区里的内容擦成透明。进历史，可撤销。
class EraseRegionOp extends LayerOp {
  const EraseRegionOp(this.region);

  final SelectionRegion region;

  @override
  void paint(Canvas canvas, Size documentSize) {
    canvas.save();
    canvas.clipPath(region.toPath(documentSize), doAntiAlias: true);
    canvas.drawRect(
      Offset.zero & documentSize,
      Paint()..blendMode = BlendMode.dstOut,
    );
    canvas.restore();
  }
}

/// 把整个套索区域直接填成一种颜色。进历史，可撤销。
class FillRegionOp extends LayerOp {
  const FillRegionOp({
    required this.region,
    required this.color,
    this.locked = false,
  });

  final SelectionRegion region;
  final Color color;

  /// 填色时图层是否开了 Alpha 锁定；锁定只影响这一次操作。
  final bool locked;

  @override
  void paint(Canvas canvas, Size documentSize) {
    canvas.save();
    canvas.clipPath(region.toPath(documentSize), doAntiAlias: true);
    canvas.drawRect(
      Offset.zero & documentSize,
      Paint()
        ..color = color
        ..blendMode = locked ? BlendMode.srcATop : BlendMode.srcOver,
    );
    canvas.restore();
  }
}

/// 线性 / 径向渐变，从当前笔色到透明。进历史，可撤销。
class GradientOp extends LayerOp {
  const GradientOp({
    required this.start,
    required this.end,
    required this.color,
    required this.radial,
    this.clip,
  });

  final Offset start;
  final Offset end;
  final Color color;
  final bool radial;
  final SelectionRegion? clip;

  @override
  void paint(Canvas canvas, Size documentSize) {
    final rect = Offset.zero & documentSize;
    final radius = (end - start).distance;
    if (radius < 0.5) return;
    final Shader shader = radial
        ? Gradient.radial(start, radius, [color, color.withValues(alpha: 0)])
        : Gradient.linear(start, end, [color, color.withValues(alpha: 0)]);
    final paint = Paint()..shader = shader;
    final region = clip;
    if (region != null) {
      canvas.save();
      canvas.clipPath(region.toPath(documentSize), doAntiAlias: true);
    }
    canvas.drawRect(rect, paint);
    if (region != null) canvas.restore();
  }
}

class ImageOp extends LayerOp {
  const ImageOp(this.image);

  final Image image;

  @override
  void paint(Canvas canvas, Size documentSize) {
    // 大画布导出后在手机上按 ~35% 显示，最近邻会把位图边缘放大成锯齿方块。
    canvas.drawImage(
      image,
      Offset.zero,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }
}
