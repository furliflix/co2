import 'dart:math' as math;
import 'dart:ui';

import '../engine/brush_renderer.dart';
import 'brush.dart';
import 'symmetry.dart';

/// 笔迹上的一个采样点。pressure 已归一化到 0.06–1.0。
class StrokePoint {
  const StrokePoint(this.position, this.pressure);

  final Offset position;
  final double pressure;
}

/// 一条尚未栅格化的笔迹，坐标是文档像素。
///
/// 只负责采样和缓存，具体怎么画交给 [BrushRenderer]。
class Stroke {
  Stroke({required this.brush});

  /// 从已有的采样点直接构造（读档用），不做插值，保持原样。
  Stroke.fromPoints({
    required this.brush,
    required List<StrokePoint> points,
  }) {
    _points.addAll(points);
  }

  final Brush brush;

  /// 事件过稀时按这个距离插值补齐，保证轮廓连续。
  static const double _spacing = 1.2;
  static const double _minPressure = 0.06;

  final List<StrokePoint> _points = [];
  Rect? _bounds;
  List<double>? _cumulative;

  List<StrokePoint> get points => List.unmodifiable(_points);
  bool get isEmpty => _points.isEmpty;

  /// Ramer–Douglas–Peucker 简化，只保留形状需要的点，压感点在保留点里。
  Stroke simplified(double tolerance) {
    if (_points.length <= 2 || tolerance <= 0) return this;
    final keep = List<bool>.filled(_points.length, false);
    keep[0] = true;
    keep[_points.length - 1] = true;

    void simplifyRange(int from, int to) {
      if (to <= from + 1) return;
      final a = _points[from].position;
      final b = _points[to].position;
      final ab = b - a;
      final lengthSq = ab.dx * ab.dx + ab.dy * ab.dy;
      var farthest = -1.0;
      var index = -1;
      for (var i = from + 1; i < to; i++) {
        final p = _points[i].position;
        final distance = lengthSq == 0
            ? (p - a).distance
            : ((p.dx - a.dx) * ab.dy - (p.dy - a.dy) * ab.dx).abs() /
                math.sqrt(lengthSq);
        if (distance > farthest) {
          farthest = distance;
          index = i;
        }
      }
      if (farthest > tolerance && index != -1) {
        keep[index] = true;
        simplifyRange(from, index);
        simplifyRange(index, to);
      }
    }

    simplifyRange(0, _points.length - 1);
    // 压感变化明显的点强制保留，避免收锋/顿笔被抹平。
    for (var i = 1; i < _points.length; i++) {
      if ((_points[i].pressure - _points[i - 1].pressure).abs() > 0.2) {
        keep[i] = true;
      }
    }
    final result = Stroke(brush: brush);
    for (var i = 0; i < _points.length; i++) {
      if (keep[i]) result._points.add(_points[i]);
    }
    return result;
  }
  int get pointCount => _points.length;

  void add(Offset position, double pressure) {
    final p = pressure.isFinite ? pressure.clamp(_minPressure, 1.0) : 1.0;
    if (_points.isEmpty) {
      _points.add(StrokePoint(position, p));
      _bounds = null;
      _cumulative = null;
      return;
    }

    final last = _points.last;
    final delta = position - last.position;
    final distance = delta.distance;
    if (distance < _spacing) {
      _points.last = StrokePoint(position, p);
      _bounds = null;
      _cumulative = null;
      return;
    }

    final steps = (distance / _spacing).floor();
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      _points.add(StrokePoint(
        Offset.lerp(last.position, position, t)!,
        last.pressure + (p - last.pressure) * t,
      ));
    }
    _points.last = StrokePoint(position, p);
    _bounds = null;
    _cumulative = null;
  }

  /// 每个点相对起笔点的累计弧长。锥形收笔按它算。
  List<double> get cumulativeLengths {
    final cached = _cumulative;
    if (cached != null) return cached;
    final out = List<double>.filled(_points.length, 0);
    var total = 0.0;
    for (var i = 1; i < _points.length; i++) {
      total += (_points[i].position - _points[i - 1].position).distance;
      out[i] = total;
    }
    return _cumulative = out;
  }

  /// 笔迹的包围盒，比几何范围多留一个笔宽，供 saveLayer 使用。
  Rect get bounds {
    final cached = _bounds;
    if (cached != null) return cached;

    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = -double.infinity;
    var maxY = -double.infinity;
    for (final point in _points) {
      final dx = point.position.dx;
      final dy = point.position.dy;
      if (dx < minX) minX = dx;
      if (dy < minY) minY = dy;
      if (dx > maxX) maxX = dx;
      if (dy > maxY) maxY = dy;
    }
    final pad = brush.size * 1.2 + 4;
    return _bounds = Rect.fromLTRB(minX - pad, minY - pad, maxX + pad, maxY + pad);
  }

  void paint(
    Canvas canvas, {
    Symmetry symmetry = const Symmetry(),
    Size? documentSize,
    Brush? brushOverride,
    bool taper = true,
    BlendMode? blendMode,
  }) {
    if (_points.isEmpty) return;
    BrushRenderer.paint(
      canvas,
      brushOverride ?? brush,
      _points,
      bounds,
      symmetry: symmetry,
      documentSize: documentSize,
      cumulative: taper ? cumulativeLengths : null,
      blendMode: blendMode,
    );
  }
}
