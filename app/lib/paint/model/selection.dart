import 'dart:math' as math;
import 'dart:ui';

enum SelectionShape { lasso, rectangle, ellipse, wand, colorRange }

/// 椭圆用 64 个点近似，导出/裁切时仍然是一个闭合多边形。
List<Offset> ellipseSelectionPoints(Rect rect, {int segments = 64}) {
  final rx = rect.width / 2;
  final ry = rect.height / 2;
  final cx = rect.center.dx;
  final cy = rect.center.dy;
  return [
    for (var i = 0; i < segments; i++)
      Offset(
        cx + math.cos(i / segments * math.pi * 2) * rx,
        cy + math.sin(i / segments * math.pi * 2) * ry,
      ),
  ];
}

/// 选区：用户手绘的闭合多边形。
///
/// 保留点集而不是 Path，便于序列化和逐点判定；矩形只是四点多边形。
class SelectionRegion {
  SelectionRegion(Rect rect, {this.inverted = false})
      : points = [
          rect.topLeft,
          rect.topRight,
          rect.bottomRight,
          rect.bottomLeft,
        ],
        _exactRect = rect,
        _runs = null;

  SelectionRegion.points(List<Offset> points, {this.inverted = false})
      : points = List<Offset>.unmodifiable(points),
        _exactRect = null,
        _runs = null;

  /// 位图式选区：一组水平扫描段（魔棒/色彩范围用）。
  SelectionRegion.runs(
    List<Rect> runs, {
    required Rect bounds,
    this.inverted = false,
  })  : points = const [],
        _exactRect = bounds,
        _runs = List<Rect>.unmodifiable(runs);

  final List<Offset> points;
  final bool inverted;
  final Rect? _exactRect;
  final List<Rect>? _runs;

  List<Rect>? get runs => _runs;

  bool get isActive {
    final r = rect;
    if (_runs != null) return r.width > 1 && r.height > 1;
    if (points.length < 3) return false;
    return r.width > 1 && r.height > 1;
  }

  Rect get rect {
    final exact = _exactRect;
    if (exact != null) return exact;
    var left = points.first.dx;
    var top = points.first.dy;
    var right = left;
    var bottom = top;
    for (final p in points) {
      if (p.dx < left) left = p.dx;
      if (p.dy < top) top = p.dy;
      if (p.dx > right) right = p.dx;
      if (p.dy > bottom) bottom = p.dy;
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  bool contains(Offset point) {
    final runs = _runs;
    if (runs != null) {
      var hit = false;
      for (final run in runs) {
        if (point.dy >= run.top &&
            point.dy < run.bottom &&
            point.dx >= run.left &&
            point.dx < run.right) {
          hit = true;
          break;
        }
      }
      return inverted ? !hit : hit;
    }
    final exact = _exactRect;
    final inside = exact != null ? exact.contains(point) : _inside(point);
    return inverted ? !inside : inside;
  }

  bool _inside(Offset p) {
    var inside = false;
    for (var i = 0, j = points.length - 1; i < points.length; j = i++) {
      final a = points[i];
      final b = points[j];
      if ((a.dy > p.dy) != (b.dy > p.dy) &&
          p.dx < (b.dx - a.dx) * (p.dy - a.dy) / (b.dy - a.dy) + a.dx) {
        inside = !inside;
      }
    }
    return inside;
  }

  Path toPath(Size document) {
    final runs = _runs;
    final path = Path();
    if (runs != null) {
      for (final run in runs) {
        path.addRect(run);
      }
    } else {
      path.addPolygon(points, true);
    }
    if (inverted) {
      path
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & document);
    }
    return path;
  }

  Map<String, Object?> toJson() {
    final runs = _runs;
    if (runs != null) {
      return {
        'runs': [
          for (final run in runs) ...[run.top, run.left, run.right],
        ],
        'bounds': [rect.left, rect.top, rect.width, rect.height],
        if (inverted) 'inverted': true,
      };
    }
    return {
      'p': [
        for (final point in points) ...[
          point.dx,
          point.dy,
        ],
      ],
      if (inverted) 'inverted': true,
    };
  }

  static SelectionRegion? fromJson(Map<String, dynamic>? raw) {
    if (raw == null) return null;
    final runsRaw = raw['runs'] as List?;
    if (runsRaw != null) {
      final boundsRaw = (raw['bounds'] as List?)?.cast<num>() ?? const <num>[];
      if (boundsRaw.length < 4) return null;
      final runs = <Rect>[];
      final nums = runsRaw.cast<num>();
      for (var i = 0; i + 2 < nums.length; i += 3) {
        runs.add(Rect.fromLTRB(
          nums[i + 1].toDouble(),
          nums[i].toDouble(),
          nums[i + 2].toDouble(),
          nums[i].toDouble() + 1,
        ));
      }
      final region = SelectionRegion.runs(
        runs,
        bounds: Rect.fromLTWH(
          boundsRaw[0].toDouble(),
          boundsRaw[1].toDouble(),
          boundsRaw[2].toDouble(),
          boundsRaw[3].toDouble(),
        ),
        inverted: raw['inverted'] as bool? ?? false,
      );
      return region.isActive ? region : null;
    }
    final flat = (raw['p'] as List?)?.cast<num>() ?? const <num>[];
    final points = <Offset>[];
    for (var i = 0; i + 1 < flat.length; i += 2) {
      points.add(Offset(flat[i].toDouble(), flat[i + 1].toDouble()));
    }
    final region = SelectionRegion.points(
      points,
      inverted: raw['inverted'] as bool? ?? false,
    );
    return region.isActive ? region : null;
  }
}
