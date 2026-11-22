import 'dart:math' as math;
import 'dart:ui';

/// CMYK 与 RGB 的近似换算（不含色彩管理，够屏幕取色用）。
///
/// CMYK 是一对多的映射：同一个 RGB 可以由不同的黑版组合得到，所以这里用
/// 最朴素的分量法。滑块编辑时保留用户拖出来的 CMYK，不每帧从 RGB 反推。
class Cmyk {
  const Cmyk(this.c, this.m, this.y, this.k);

  final double c;
  final double m;
  final double y;
  final double k;

  static Cmyk fromColor(Color color) {
    final double r = (color.r * 255).round() / 255;
    final double g = (color.g * 255).round() / 255;
    final double b = (color.b * 255).round() / 255;
    final double k = 1 - math.max(r, math.max(g, b));
    if (k >= 0.999) return const Cmyk(0, 0, 0, 1);
    final d = 1 - k;
    return Cmyk((1 - r - k) / d, (1 - g - k) / d, (1 - b - k) / d, k);
  }

  Color toColor() {
    final r = (1 - c) * (1 - k);
    final g = (1 - m) * (1 - k);
    final b = (1 - y) * (1 - k);
    return Color.fromARGB(
      255,
      (r * 255).round().clamp(0, 255),
      (g * 255).round().clamp(0, 255),
      (b * 255).round().clamp(0, 255),
    );
  }

  Cmyk copyWithChannel(int index, double value) {
    final v = value.clamp(0.0, 1.0);
    return switch (index) {
      0 => Cmyk(v, m, y, k),
      1 => Cmyk(c, v, y, k),
      2 => Cmyk(c, m, v, k),
      _ => Cmyk(c, m, y, v),
    };
  }
}
