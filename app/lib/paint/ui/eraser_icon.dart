import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// 自绘橡皮图标。
///
/// Material 图标集里没有橡皮（只有魔法棒），而绘画工具里橡皮的轮廓
/// 会被反复看到，用魔法棒替代会误导用户。
class EraserIcon extends StatelessWidget {
  const EraserIcon({super.key, required this.color, this.size = 22});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _EraserPainter(color)),
    );
  }
}

class _EraserPainter extends CustomPainter {
  _EraserPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final fill = Paint()
      ..color = color
      ..isAntiAlias = true;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-math.pi / 4);

    final width = size.width * 0.40;
    final height = size.height * 0.84;
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: width,
      height: height,
    );
    final body = RRect.fromRectAndRadius(rect, Radius.circular(width * 0.22));
    final split = rect.top + height * 0.44;

    canvas.save();
    canvas.clipRRect(body);
    canvas.drawRect(
      Rect.fromLTRB(rect.left, rect.top, rect.right, split),
      fill,
    );
    canvas.restore();

    canvas.drawRRect(body, stroke);
    canvas.drawLine(Offset(rect.left, split), Offset(rect.right, split), stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EraserPainter oldDelegate) =>
      oldDelegate.color != color;
}
