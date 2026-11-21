import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../design/co2_colors.dart';
import '../model/brush.dart';
import '../model/stroke.dart';

/// 笔迹预览：用这支笔实际画一小段 S 形。
///
/// 导入的笔刷名字往往是一串 ID，只有画一笔才能认出来；
/// 预览永远画在白纸上，否则深色笔尖在深色界面里看不见。
class BrushPreview extends StatelessWidget {
  const BrushPreview({
    super.key,
    required this.brush,
    this.size = 30,
    this.strokes = 1,
  });

  final Brush brush;

  /// 预览笔画的最大宽度（逻辑像素）。
  final double size;

  /// 画几遍。水彩这类半透明笔尖需要多画一遍才看得清。
  final int strokes;

  @override
  Widget build(BuildContext context) {
    final preview = brush.copyWith(
      // 预览画在白纸上，必须用深墨，否则浅色笔尖糊成一片。
      color: C.inkDefault,
      size: size * 0.55,
      opacity: 1,
      erase: false,
    );
    return AspectRatio(
      aspectRatio: 1.9,
      child: CustomPaint(painter: _PreviewPainter(preview, strokes)),
    );
  }
}

class _PreviewPainter extends CustomPainter {
  const _PreviewPainter(this.brush, this.strokes);

  final Brush brush;
  final int strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Stroke(brush: brush);
    for (var i = 0; i <= 28; i++) {
      final t = i / 28;
      // 两端细中间粗：一眼能看出压感映射
      final pressure = 0.3 + 0.7 * math.sin(t * math.pi);
      stroke.add(
        Offset(
          size.width * (0.06 + 0.88 * t),
          size.height * (0.5 + math.sin(t * math.pi * 1.6) * 0.16),
        ),
        pressure,
      );
    }

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var i = 0; i < strokes; i++) {
      stroke.paint(canvas, documentSize: size, taper: false);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PreviewPainter oldDelegate) =>
      oldDelegate.brush.type != brush.type ||
      oldDelegate.brush.tip?.id != brush.tip?.id ||
      oldDelegate.strokes != strokes;
}
