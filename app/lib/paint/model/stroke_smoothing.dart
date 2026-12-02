import 'dart:ui';

/// 笔迹防抖：把原始采样点向上一稳定点靠拢。
///
/// amount 0 表示完全不处理；越大越黏手，但会更平滑。
Offset smoothStrokePoint(Offset previous, Offset raw, double amount) {
  final a = amount.clamp(0.0, 0.95);
  if (a <= 0.001) return raw;
  final k = (1 - a * 0.82).clamp(0.12, 1.0);
  return Offset(
    previous.dx + (raw.dx - previous.dx) * k,
    previous.dy + (raw.dy - previous.dy) * k,
  );
}
