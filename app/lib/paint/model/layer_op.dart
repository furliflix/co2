import 'dart:ui';

import 'stroke.dart';
import 'symmetry.dart';

/// 图层里的一步操作。
///
/// 矢量笔迹保留成路径（缩放任意倍率都清晰、能导出真矢量），
/// 填充/导入这类本质上是像素的内容保留成图像——位图不会被强行矢量化。
sealed class LayerOp {
  const LayerOp();

  void paint(Canvas canvas, Size documentSize);
}

class StrokeOp extends LayerOp {
  const StrokeOp({required this.stroke, this.symmetry = const Symmetry()});

  final Stroke stroke;
  final Symmetry symmetry;

  @override
  void paint(Canvas canvas, Size documentSize) {
    stroke.paint(
      canvas,
      symmetry: symmetry,
      documentSize: documentSize,
    );
  }
}

class ImageOp extends LayerOp {
  const ImageOp(this.image);

  final Image image;

  @override
  void paint(Canvas canvas, Size documentSize) {
    canvas.drawImage(image, Offset.zero, Paint());
  }
}
