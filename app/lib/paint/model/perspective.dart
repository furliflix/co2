import 'dart:ui';

enum PerspectiveMode { none, onePoint, twoPoint }

/// 透视尺规：把每一笔吸附成朝向消失点的直线。
///
/// 只做"方向约束"，不画完整的透视网格——网格是辅助线，真正省事的是
/// 让手抖的线立刻变成一条精确的透视线。
class PerspectiveGuide {
  const PerspectiveGuide({this.mode = PerspectiveMode.none});

  final PerspectiveMode mode;

  bool get active => mode != PerspectiveMode.none;

  PerspectiveGuide copyWith({PerspectiveMode? mode}) =>
      PerspectiveGuide(mode: mode ?? this.mode);

  /// 消失点，文档坐标。两点透视的消失点放在画布内侧，
  /// 这样辅助线清晰可见（真实作画时它们常在画外）。
  List<Offset> vanishingPoints(Size documentSize) {
    switch (mode) {
      case PerspectiveMode.none:
        return const [];
      case PerspectiveMode.onePoint:
        return [Offset(documentSize.width / 2, documentSize.height * 0.46)];
      case PerspectiveMode.twoPoint:
        return [
          Offset(documentSize.width * 0.08, documentSize.height * 0.46),
          Offset(documentSize.width * 0.92, documentSize.height * 0.46),
        ];
    }
  }

  /// 根据起笔方向挑一条吸附轴，返回由起点指向消失点的单位向量。
  ///
  /// 只在一条笔迹开始时调用一次，中途不换轴——否则一笔会被折成两段。
  Offset? directionFor(Offset start, Offset current, Size documentSize) {
    if (!active) return null;
    final delta = current - start;
    if (delta.distance < 1e-3) return null;

    final direction = delta / delta.distance;
    Offset? best;
    var bestScore = -1.0;
    for (final vp in vanishingPoints(documentSize)) {
      final ray = vp - start;
      if (ray.distance < 1) continue;
      final unit = ray / ray.distance;
      final score = (unit.dx * direction.dx + unit.dy * direction.dy).abs();
      if (score > bestScore) {
        bestScore = score;
        best = unit;
      }
    }
    return best;
  }

  /// 把 [point] 投影到过 [start]、方向为 [direction] 的直线上。
  Offset project(Offset start, Offset direction, Offset point) {
    final delta = point - start;
    final t = delta.dx * direction.dx + delta.dy * direction.dy;
    if (t <= 0) return start;
    return start + direction * t;
  }
}
