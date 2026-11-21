import 'dart:math' as math;
import 'dart:ui';

enum SymmetryMode { none, vertical, horizontal, quad, radial }

/// 对称绘画：同一笔绕画布中心再做若干份镜像/旋转。
///
/// 变换只改绘制矩阵，不改笔迹数据——所以实时预览、提交、撤销都自动一致。
class Symmetry {
  const Symmetry({this.mode = SymmetryMode.none, this.segments = 6});

  final SymmetryMode mode;
  final int segments;

  bool get active => mode != SymmetryMode.none;

  Symmetry copyWith({SymmetryMode? mode, int? segments}) => Symmetry(
        mode: mode ?? this.mode,
        segments: (segments ?? this.segments).clamp(2, 16),
      );

  /// 原图之外的副本变换。[draw] 会被调用若干次（含 0 次）。
  void forEachExtraTransform(
    Canvas canvas,
    Size documentSize,
    void Function() draw,
  ) {
    switch (mode) {
      case SymmetryMode.none:
        return;
      case SymmetryMode.vertical:
        _mirrored(canvas, documentSize.width, 0, -1, 1, draw);
      case SymmetryMode.horizontal:
        _mirrored(canvas, 0, documentSize.height, 1, -1, draw);
      case SymmetryMode.quad:
        _mirrored(canvas, documentSize.width, 0, -1, 1, draw);
        _mirrored(canvas, 0, documentSize.height, 1, -1, draw);
        _mirrored(canvas, documentSize.width, documentSize.height, -1, -1, draw);
      case SymmetryMode.radial:
        final count = segments.clamp(2, 16);
        final center = Offset(documentSize.width / 2, documentSize.height / 2);
        for (var i = 1; i < count; i++) {
          canvas.save();
          canvas.translate(center.dx, center.dy);
          canvas.rotate(2 * math.pi * i / count);
          canvas.translate(-center.dx, -center.dy);
          draw();
          canvas.restore();
        }
    }
  }

  void _mirrored(
    Canvas canvas,
    double translateX,
    double translateY,
    double scaleX,
    double scaleY,
    void Function() draw,
  ) {
    canvas.save();
    canvas.translate(translateX, translateY);
    canvas.scale(scaleX, scaleY);
    draw();
    canvas.restore();
  }
}
