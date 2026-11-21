import 'package:material_ui/material_ui.dart';

import '../../design/co2_colors.dart';

/// 细滑杆：4dp 轨道 + 18dp 圆钮。
///
/// 不用 Material 的 Slider，是因为它强制 48dp 高，两条参数叠起来会
/// 变成一块盖住画布的厚卡片。这里 40dp 一行，视觉上更接近原文档的克制感。
class Co2Slider extends StatelessWidget {
  const Co2Slider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0.0,
    this.max = 1.0,
    this.height = 40,
  });

  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final double height;

  static const double _thumb = 18;
  static const double _track = 4;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final span = max - min;
        final t = span <= 0 ? 0.0 : ((value - min) / span).clamp(0.0, 1.0);

        void update(Offset position) {
          if (width <= 0) return;
          final ratio = (position.dx / width).clamp(0.0, 1.0);
          onChanged(min + ratio * span);
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => update(d.localPosition),
          onPanDown: (d) => update(d.localPosition),
          onPanUpdate: (d) => update(d.localPosition),
          child: SizedBox(
            height: height,
            child: CustomPaint(
              painter: _SliderPainter(progress: t, thumb: _thumb, track: _track),
            ),
          ),
        );
      },
    );
  }
}

class _SliderPainter extends CustomPainter {
  _SliderPainter({
    required this.progress,
    required this.thumb,
    required this.track,
  });

  final double progress;
  final double thumb;
  final double track;

  @override
  void paint(Canvas canvas, Size size) {
    final centerY = size.height / 2;
    final left = thumb / 2;
    final right = size.width - thumb / 2;
    if (right <= left) return;

    final x = left + (right - left) * progress;

    final trackPaint = Paint()..color = C.field;
    final radius = Radius.circular(track / 2);
    canvas.drawRRect(
      RRect.fromLTRBR(left, centerY - track / 2, right, centerY + track / 2, radius),
      trackPaint,
    );

    canvas.drawRRect(
      RRect.fromLTRBR(left, centerY - track / 2, x, centerY + track / 2, radius),
      Paint()..color = C.accent,
    );

    canvas.drawCircle(Offset(x, centerY), thumb / 2, Paint()..color = C.ink);
  }

  @override
  bool shouldRepaint(covariant _SliderPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.thumb != thumb ||
      oldDelegate.track != track;
}
