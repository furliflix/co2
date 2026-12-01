import 'dart:math' as math;
import 'dart:ui';

import '../model/brush.dart';
import '../model/stroke.dart';
import '../model/symmetry.dart';

/// 沿路径盖的一个笔尖。
class _Stamp {
  const _Stamp(this.position, this.pressure, this.travelled);

  final Offset position;
  final double pressure;

  /// 从起笔点算起的弧长，用于两端锥形收细。
  final double travelled;
}

/// 把一条笔迹画到画布上。
///
/// 两种渲染方式：
/// - 分段四边形 + 关节圆（钢笔）：压感连续改变宽度，且不会像带状多边形
///   那样在急转折处自相交挖洞；
/// - 印章（铅笔、书法、刷子、马克笔、水彩、导入笔尖）：软边、斜切、颗粒、
///   任意位图笔尖。
///
/// 不透明度低于 1 时整笔先画进一个离屏图层再一次性合成，避免相邻印章叠加变深；
/// 马克笔/水彩反过来就是要叠加。橡皮用 dstOut 逐章擦除，软边才有过渡。
///
/// 两端锥形收细对应 Photoshop 的 Fade：鼠标没有压感，这是唯一能做出
/// 「手写的起收笔」的机制，所以对所有笔尖都生效。
class BrushRenderer {
  /// 压感透明度只对沿路径整体计算的笔尖使用，避免软边印章反复叠加后抵消。
  static bool _strokeOpacityType(BrushType type) => switch (type) {
        BrushType.pen ||
        BrushType.liner ||
        BrushType.brush ||
        BrushType.marker ||
        BrushType.watercolor ||
        BrushType.airbrush ||
        BrushType.gouache =>
          true,
        _ => false,
      };

  static double _pressureAlpha(Brush brush, double pressure) {
    final amount = brush.settings.pressureOpacity.clamp(0.0, 1.0);
    if (amount <= 0) return 1.0;
    return 1 - amount + amount * pressure.clamp(0.0, 1.0);
  }

  static double _averagePressure(List<StrokePoint> points) {
    if (points.isEmpty) return 1.0;
    var sum = 0.0;
    for (final point in points) {
      sum += point.pressure;
    }
    return sum / points.length;
  }

  static double _strokeAlpha(Brush brush, List<StrokePoint> points) {
    if (!_strokeOpacityType(brush.type)) return 1.0;
    final amount = brush.settings.pressureOpacity.clamp(0.0, 1.0);
    if (amount <= 0) return 1.0;
    return 1 - amount + amount * _averagePressure(points);
  }

  static void paint(
    Canvas canvas,
    Brush brush,
    List<StrokePoint> points,
    Rect bounds, {
    Symmetry symmetry = const Symmetry(),
    Size? documentSize,
    List<double>? cumulative,
    BlendMode? blendMode,
  }) {
    if (points.isEmpty) return;
    final document = documentSize ?? bounds.size;

    void drawAll() {
      _body(canvas, brush, points, cumulative, _strokeAlpha(brush, points));
      symmetry.forEachExtraTransform(
        canvas,
        document,
        () => _body(canvas, brush, points, cumulative, _strokeAlpha(brush, points)),
      );
    }

    final layerBounds = symmetry.active ? (Offset.zero & document) : bounds;
    final strokeAlpha = _strokeAlpha(brush, points);
    final layerOpacity = brush.opacity * strokeAlpha;
    final needsOpacity =
        !(brush.erase || brush.buildsUp || layerOpacity >= 0.999);
    if (blendMode == null && !needsOpacity) {
      drawAll();
      return;
    }
    // 整个笔迹先分组：外层负责 Alpha 锁定的合成方式，内层负责整笔透明度。
    if (blendMode != null) {
      canvas.saveLayer(layerBounds, Paint()..blendMode = blendMode);
    }
    if (needsOpacity) {
      canvas.saveLayer(
        layerBounds,
        Paint()..color = Color.fromRGBO(255, 255, 255, layerOpacity),
      );
      drawAll();
      canvas.restore();
    } else {
      drawAll();
    }
    if (blendMode != null) canvas.restore();
  }

  static void _body(
    Canvas canvas,
    Brush brush,
    List<StrokePoint> points,
    List<double>? cumulative,
    double strokeAlpha,
  ) {
    final color = brush.erase ? const Color(0xFFFFFFFF) : brush.color;
    final alpha = (brush.erase || brush.buildsUp)
        ? brush.opacity * strokeAlpha
        : 1.0;
    final paint = Paint()
      ..isAntiAlias = true
      ..blendMode = brush.erase ? BlendMode.dstOut : BlendMode.srcOver;

    switch (brush.type) {
      case BrushType.pen:
        _pen(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.pencil:
        _pencil(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.calligraphy:
        _calligraphy(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.brush:
        _soft(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.marker:
        _marker(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.watercolor:
        _watercolor(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.airbrush:
        _airbrush(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.chalk:
        _chalk(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.willow:
        _willow(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.thick:
        _thick(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.liner:
        _pen(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.bristle:
        _bristle(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.splatter:
        _splatter(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.ink:
        _ink(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.spray:
        _spray(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.gouache:
        _gouache(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.nature:
        _nature(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.impasto:
        _impasto(canvas, points, brush, paint, color, alpha, cumulative);
      case BrushType.custom:
        _custom(canvas, points, brush, paint, color, alpha, cumulative);
    }
  }

  // -------------------------------------------------------------- 收笔锥形

  /// 两端按弧长收细。对应 Photoshop 的 Fade，强度由笔刷参数控制。
  ///
  /// taper = 0 完全不收（适合勾线），1 最尖（适合书法/速写）。
  static double _taperFactor(
    double travelled,
    double total,
    double size,
    double taper,
  ) {
    if (taper <= 0.02 || total <= 1) return 1.0;
    final fade = math.min(
      total * (0.10 + 0.20 * taper),
      size * (0.8 + 1.8 * taper),
    );
    if (fade <= 0.5) return 1.0;
    final head = (travelled / fade).clamp(0.0, 1.0);
    final tail = ((total - travelled) / fade).clamp(0.0, 1.0);
    final t = math.min(head, tail);
    final smooth = t * t * (3 - 2 * t);
    final endWidth = 0.75 - 0.35 * taper;
    return endWidth + (1 - endWidth) * smooth;
  }

  // ---------------------------------------------------------------- 钢笔

  static void _pen(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    paint.color = color.withValues(alpha: alpha);

    final total = cumulative == null || cumulative.isEmpty
        ? 0.0
        : cumulative.last;

    double radiusAt(int index) {
      final base = brush.size * (0.35 + 0.65 * points[index].pressure) / 2;
      if (cumulative == null) return base;
      return base *
          _taperFactor(cumulative[index], total, brush.size, brush.settings.taper);
    }

    if (points.length == 1) {
      canvas.drawCircle(points.first.position, radiusAt(0), paint);
      return;
    }

    // 压感变宽不能用「一条带状多边形」：急转折处会自相交，非零填充把
    // 重叠区反相，挖出菱形空洞。这里用「每段一个四边形 + 每个点一个关节圆」，
    // 全程两次 drawPath，没有布尔运算。
    final segments = Path();
    final joints = Path();

    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      final delta = b.position - a.position;
      final length = delta.distance;
      if (length < 1e-6) continue;

      final unit = delta / length;
      final normal = Offset(-unit.dy, unit.dx);
      final ra = radiusAt(i - 1);
      final rb = radiusAt(i);

      segments
        ..moveTo(
          a.position.dx + normal.dx * ra,
          a.position.dy + normal.dy * ra,
        )
        ..lineTo(
          b.position.dx + normal.dx * rb,
          b.position.dy + normal.dy * rb,
        )
        ..lineTo(
          b.position.dx - normal.dx * rb,
          b.position.dy - normal.dy * rb,
        )
        ..lineTo(
          a.position.dx - normal.dx * ra,
          a.position.dy - normal.dy * ra,
        )
        ..close();
    }

    for (var i = 0; i < points.length; i++) {
      final radius = radiusAt(i);
      if (radius <= 0) continue;
      joints.addOval(
        Rect.fromCircle(center: points[i].position, radius: radius),
      );
    }

    canvas.drawPath(segments, paint);
    canvas.drawPath(joints, paint);
  }

  // ---------------------------------------------------------------- 铅笔

  static void _pencil(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final stamps = _resample(
      points,
      math.max(0.7, brush.size * 0.09 * brush.settings.spacing),
    );
    final total = _totalTravelled(stamps);

    for (var i = 0; i < stamps.length; i++) {
      final stamp = stamps[i];
      final n1 = _noise(i, 1);
      final n2 = _noise(i, 2);
      final n3 = _noise(i, 3);
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final radius = brush.size * (0.38 + 0.62 * stamp.pressure) / 2 * taper;
      final offset = Offset(
        (n1 - 0.5) * brush.size * 0.10,
        (n2 - 0.5) * brush.size * 0.10,
      );
      paint.color = color.withValues(
        alpha: alpha * _pressureAlpha(brush, stamp.pressure) * (0.55 + 0.45 * n3),
      );
      canvas.drawCircle(
        stamp.position + offset,
        math.max(0.4, radius * (0.88 + 0.22 * n1)),
        paint,
      );
    }
  }

  // -------------------------------------------------------------- 书法笔

  static void _calligraphy(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final stamps = _resample(
      points,
      math.max(0.8, brush.size * 0.05 * brush.settings.spacing),
    );
    final total = _totalTravelled(stamps);
    const nibAngle = -math.pi / 4;
    final thickness = math.max(1.2, brush.size * 0.11);

    for (final stamp in stamps) {
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final length = brush.size * (0.45 + 0.55 * stamp.pressure) * taper;
      paint.color = color.withValues(
        alpha: alpha * _pressureAlpha(brush, stamp.pressure),
      );
      canvas.save();
      canvas.translate(stamp.position.dx, stamp.position.dy);
      canvas.rotate(nibAngle);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: math.max(thickness, length),
            height: thickness,
          ),
          Radius.circular(thickness * 0.2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  // ---------------------------------------------------------------- 刷子

  static void _soft(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final stamps = _resample(
      points,
      math.max(0.6, brush.size * 0.06 * brush.settings.spacing),
    );
    final total = _totalTravelled(stamps);
    paint.shader = Gradient.radial(
      Offset.zero,
      1.0,
      [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
      [brush.settings.hardness.clamp(0.02, 0.98), 1.0],
    );

    for (final stamp in stamps) {
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final radius = math.max(
        0.5,
        brush.size * (0.25 + 0.75 * stamp.pressure) / 2 * taper,
      );
      canvas.save();
      canvas.translate(stamp.position.dx, stamp.position.dy);
      canvas.scale(radius);
      canvas.drawCircle(Offset.zero, 1, paint);
      canvas.restore();
    }
  }

  // -------------------------------------------------------------- 马克笔

  static void _marker(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final spacing =
        math.max(0.8, brush.size * 0.07 * brush.settings.spacing);
    final stamps = _resample(points, spacing);
    final total = _totalTravelled(stamps);
    final radius = brush.size / 2;
    // 相邻印章重叠十几次，单章直接给满 alpha 会立刻叠成全黑。
    // 按重叠次数反推：整笔一遍之后的浓度 ≈ 设定的不透明度。
    final overlap = math.max(1.0, 2 * radius / spacing);
    final perStamp =
        (1 - math.pow(1 - alpha, 1 / overlap)).toDouble() * brush.settings.flow;
    paint.shader = Gradient.radial(
      Offset.zero,
      1.0,
      [
        color.withValues(alpha: perStamp),
        color.withValues(alpha: perStamp),
        color.withValues(alpha: 0),
      ],
      [0.0, (0.5 + brush.settings.hardness * 0.45).clamp(0.5, 0.98), 1.0],
    );

    for (final stamp in stamps) {
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final r = math.max(
        0.5,
        brush.size * (0.9 + 0.1 * stamp.pressure) / 2 * taper,
      );
      canvas.save();
      canvas.translate(stamp.position.dx, stamp.position.dy);
      canvas.scale(r);
      canvas.drawCircle(Offset.zero, 1, paint);
      canvas.restore();
    }
  }

  // ---------------------------------------------------------------- 喷枪

  /// 柔和喷雾：极软的章、低单章浓度，来回喷会慢慢加深。
  static void _airbrush(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final spacing =
        math.max(0.6, brush.size * 0.05 * brush.settings.spacing);
    final stamps = _resample(points, spacing);
    final total = _totalTravelled(stamps);
    final radius = brush.size / 2;
    final overlap = math.max(1.0, 2 * radius / spacing);
    final perStamp =
        (1 - math.pow(1 - alpha, 1 / overlap)).toDouble() *
            brush.settings.flow *
            0.55;
    paint.shader = Gradient.radial(
      Offset.zero,
      1.0,
      [
        color.withValues(alpha: perStamp),
        color.withValues(alpha: perStamp * 0.7),
        color.withValues(alpha: 0),
      ],
      const [0.0, 0.45, 1.0],
    );

    for (final stamp in stamps) {
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final r = math.max(
        0.6,
        brush.size * (0.55 + 0.45 * stamp.pressure) / 2 * taper,
      );
      canvas.save();
      canvas.translate(stamp.position.dx, stamp.position.dy);
      canvas.scale(r);
      canvas.drawCircle(Offset.zero, 1, paint);
      canvas.restore();
    }
  }

  // ---------------------------------------------------------------- 粉笔

  /// 粉笔：硬边小印章 + 抖动散点，边缘有缺口、纸面有颗粒。
  static void _chalk(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final spacing =
        math.max(0.7, brush.size * 0.08 * brush.settings.spacing);
    final stamps = _resample(points, spacing);
    final total = _totalTravelled(stamps);

    for (var i = 0; i < stamps.length; i++) {
      final stamp = stamps[i];
      final n1 = _noise(i, 5);
      final n2 = _noise(i, 6);
      final n3 = _noise(i, 7);
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final radius =
          brush.size * (0.34 + 0.66 * stamp.pressure) / 2 * taper;
      final offset = Offset(
        (n1 - 0.5) * brush.size * 0.16,
        (n2 - 0.5) * brush.size * 0.16,
      );
      // 主印轻一点，再撒几颗大小不一的碎点，像粉笔在纸面上蹭出来的。
      paint.color = color.withValues(
        alpha: alpha * _pressureAlpha(brush, stamp.pressure) * (0.45 + 0.25 * n3),
      );
      canvas.drawCircle(stamp.position + offset, math.max(0.5, radius), paint);
      for (var k = 0; k < 4; k++) {
        final a = _noise(i * 5 + k, 9);
        final b = _noise(i * 5 + k, 10);
        final c = _noise(i * 5 + k, 11);
        paint.color = color.withValues(
          alpha: alpha *
              _pressureAlpha(brush, stamp.pressure) *
              (0.25 + 0.45 * c),
        );
        canvas.drawCircle(
          stamp.position +
              Offset(
                (a - 0.5) * radius * 2.1,
                (b - 0.5) * radius * 2.1,
              ),
          math.max(0.4, radius * (0.12 + 0.22 * a)),
          paint,
        );
      }
    }
  }

  // -------------------------------------------------------------- 柳叶笔

  /// 柳叶：沿行笔方向的叶片形，两端收尖，压感改变叶长。
  static void _willow(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final stamps = _resample(
      points,
      math.max(0.8, brush.size * 0.08 * brush.settings.spacing),
    );
    final total = _totalTravelled(stamps);

    for (var i = 0; i < stamps.length; i++) {
      final stamp = stamps[i];
      paint.color = color.withValues(
        alpha: alpha * _pressureAlpha(brush, stamp.pressure),
      );
      final prev = stamps[math.max(0, i - 1)].position;
      final next = stamps[math.min(stamps.length - 1, i + 1)].position;
      final dir = next - prev;
      final angle = dir.distance < 0.01 ? 0.0 : math.atan2(dir.dy, dir.dx);
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final length =
          math.max(1.0, brush.size * (0.55 + 0.55 * stamp.pressure) * taper);
      final width = math.max(0.8, length * 0.26);
      final leaf = Path()
        ..moveTo(-length / 2, 0)
        ..quadraticBezierTo(0, -width, length / 2, 0)
        ..quadraticBezierTo(0, width, -length / 2, 0)
        ..close();
      canvas.save();
      canvas.translate(stamp.position.dx, stamp.position.dy);
      canvas.rotate(angle);
      canvas.drawPath(leaf, paint);
      canvas.restore();
    }
  }

  // ---------------------------------------------------------------- 厚涂

  /// 厚涂：叠加型底座 + 偏移高光，近似颜料堆起来的厚度。
  static void _thick(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final spacing =
        math.max(0.7, brush.size * 0.06 * brush.settings.spacing);
    final stamps = _resample(points, spacing);
    final total = _totalTravelled(stamps);
    final radius = brush.size / 2;
    final overlap = math.max(1.0, 2 * radius / spacing);
    final perStamp =
        (1 - math.pow(1 - alpha, 1 / overlap)).toDouble() *
            brush.settings.flow *
            0.6;

    for (final stamp in stamps) {
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final r = math.max(
        0.6,
        brush.size * (0.85 + 0.15 * stamp.pressure) / 2 * taper,
      );
      final factor = _pressureAlpha(brush, stamp.pressure);
      paint.color = color.withValues(alpha: perStamp * factor);
      canvas.drawCircle(stamp.position, r, paint);
      // 高光往左上偏，做出颜料凸起的观感。
      paint.color = Color.lerp(color, const Color(0xFFFFFFFF), 0.55)!
          .withValues(alpha: perStamp * factor * 0.35);
      canvas.drawCircle(
        stamp.position - Offset(r * 0.22, r * 0.28),
        r * 0.55,
        paint,
      );
    }
  }

  // -------------------------------------------------------------- 油画笔

  /// 油画：一束平行的细鬃毛，沿行笔方向拖出纹理。
  static void _bristle(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final stamps = _resample(
      points,
      math.max(0.7, brush.size * 0.05 * brush.settings.spacing),
    );
    final total = _totalTravelled(stamps);
    const bristles = 7;
    for (var i = 0; i < stamps.length; i++) {
      final stamp = stamps[i];
      final prev = stamps[math.max(0, i - 1)].position;
      final next = stamps[math.min(stamps.length - 1, i + 1)].position;
      final dir = next - prev;
      final length = dir.distance < 0.01 ? 0.0 : dir.distance;
      final tangent = length == 0
          ? const Offset(1, 0)
          : Offset(dir.dx / length, dir.dy / length);
      final normal = Offset(-tangent.dy, tangent.dx);
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final radius = brush.size * (0.4 + 0.6 * stamp.pressure) / 2 * taper;
      for (var b = 0; b < bristles; b++) {
        final offset = (b / (bristles - 1) * 2 - 1) * radius * 0.9;
        final n = _noise(i * 11 + b, 21);
        paint.color = color.withValues(
          alpha: alpha *
              _pressureAlpha(brush, stamp.pressure) *
              brush.settings.flow *
              (0.35 + 0.55 * n),
        );
        canvas.drawCircle(
          stamp.position + normal * offset + tangent * (n - 0.5) * radius * 0.3,
          math.max(0.4, radius * (0.12 + 0.1 * n)),
          paint,
        );
      }
    }
  }

  // ---------------------------------------------------------------- 喷溅

  /// 喷溅：半径内随机散点，密度由流量控制。
  static void _splatter(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final stamps = _resample(
      points,
      math.max(1.0, brush.size * 0.12 * brush.settings.spacing),
    );
    final total = _totalTravelled(stamps);
    for (var i = 0; i < stamps.length; i++) {
      final stamp = stamps[i];
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final radius = brush.size * (0.5 + 0.5 * stamp.pressure) / 2 * taper;
      final dots = 6 + (brush.settings.flow * 10).round();
      for (var d = 0; d < dots; d++) {
        final angle = _noise(i * 17 + d, 31) * math.pi * 2;
        final distance = math.sqrt(_noise(i * 17 + d, 32)) * radius;
        final r = math.max(0.4, radius * (0.04 + 0.09 * _noise(i * 17 + d, 33)));
        paint.color = color.withValues(
          alpha: alpha *
              _pressureAlpha(brush, stamp.pressure) *
              (0.25 + 0.6 * _noise(i * 17 + d, 34)),
        );
        canvas.drawCircle(
          stamp.position + Offset(math.cos(angle), math.sin(angle)) * distance,
          r,
          paint,
        );
      }
    }
  }


  // ---------------------------------------------------------------- 喷墨

  /// 喷墨：墨点聚成不规则的一团，外圈有湿边，周围带几滴飞墨。
  ///
  /// 和喷溅的区别是「聚」：喷溅是散开的颗粒，喷墨先成一个实心墨核，
  /// 再在边缘挂湿边和卫星点，叠涂会像墨积起来一样加深。
  static void _ink(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final spacing =
        math.max(0.8, brush.size * 0.10 * brush.settings.spacing);
    final stamps = _resample(points, spacing);
    final total = _totalTravelled(stamps);
    final flow = brush.settings.flow.clamp(0.15, 1.0);

    for (var i = 0; i < stamps.length; i++) {
      final stamp = stamps[i];
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final radius =
          math.max(0.8, brush.size * (0.5 + 0.5 * stamp.pressure) / 2 * taper);
      final baseAlpha = alpha *
          _pressureAlpha(brush, stamp.pressure) *
          (0.30 + 0.50 * flow);

      // 墨核：几团错位的实心圆叠成一个不规则形状。
      paint.style = PaintingStyle.fill;
      final blobs = 3 + (flow * 3).round();
      for (var b = 0; b < blobs; b++) {
        final angle = _noise(i * 19 + b, 61) * math.pi * 2;
        final distance = math.sqrt(_noise(i * 19 + b, 62)) * radius * 0.34;
        final r = radius * (0.40 + 0.30 * _noise(i * 19 + b, 63));
        paint.color = color.withValues(
          alpha: baseAlpha * (0.55 + 0.45 * _noise(i * 19 + b, 64)),
        );
        canvas.drawCircle(
          stamp.position + Offset(math.cos(angle), math.sin(angle)) * distance,
          r,
          paint,
        );
      }

      // 湿边：只在轮廓上留一圈更深的墨。
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, radius * 0.10);
      paint.color = color.withValues(alpha: baseAlpha * 0.42);
      canvas.drawCircle(stamp.position, radius * 0.88, paint);

      // 卫星墨点。
      paint
        ..style = PaintingStyle.fill
        ..strokeWidth = 0;
      for (var d = 0; d < 2; d++) {
        final angle = _noise(i * 23 + d, 65) * math.pi * 2;
        final distance = radius * (1.0 + 0.45 * _noise(i * 23 + d, 66));
        final r = math.max(0.6, radius * 0.07 * _noise(i * 23 + d, 67));
        paint.color = color.withValues(alpha: baseAlpha * 0.7);
        canvas.drawCircle(
          stamp.position + Offset(math.cos(angle), math.sin(angle)) * distance,
          r,
          paint,
        );
      }
    }
  }

  // ---------------------------------------------------------------- 喷漆

  /// 喷漆：大量细颗粒以高斯分布落在笔迹周围，边缘越飞越稀。
  ///
  /// 和喷枪的区别是颗粒感：喷枪是连续的软雾，喷漆是一颗颗颜料点，
  /// 近看有噪点，重复喷会逐渐堆实。
  static void _spray(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final spacing =
        math.max(0.6, brush.size * 0.05 * brush.settings.spacing);
    final stamps = _resample(points, spacing);
    final total = _totalTravelled(stamps);
    final flow = brush.settings.flow.clamp(0.15, 1.0);
    paint.style = PaintingStyle.fill;

    for (var i = 0; i < stamps.length; i++) {
      final stamp = stamps[i];
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final radius =
          math.max(0.8, brush.size * (0.5 + 0.5 * stamp.pressure) / 2 * taper);
      final dots = 10 + (flow * 14).round();
      final dotAlpha = alpha * _pressureAlpha(brush, stamp.pressure) * flow * 0.20;

      for (var d = 0; d < dots; d++) {
        final angle = _noise(i * 29 + d, 71) * math.pi * 2;
        final distance = math.sqrt(_noise(i * 29 + d, 72)) * radius * 1.08;
        final r = math.max(0.35, radius * (0.012 + 0.020 * _noise(i * 29 + d, 73)));
        paint.color = color.withValues(
          alpha: dotAlpha * (0.35 + 0.65 * _noise(i * 29 + d, 74)),
        );
        canvas.drawCircle(
          stamp.position + Offset(math.cos(angle), math.sin(angle)) * distance,
          r,
          paint,
        );
      }

      // 偶尔一颗挂下来的漆滴。
      if (_noise(i, 75) > 0.80) {
        final angle = _noise(i, 76) * math.pi * 2;
        final distance = radius * (0.55 + 0.35 * _noise(i, 77));
        paint.color = color.withValues(alpha: dotAlpha * 3.2);
        canvas.drawCircle(
          stamp.position + Offset(math.cos(angle), math.sin(angle)) * distance,
          math.max(1.0, radius * 0.055),
          paint,
        );
      }
    }
  }

  // ---------------------------------------------------------------- 水粉

  /// 水粉：柔和覆盖，单章有轻微不均的粉质。
  static void _gouache(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final stamps = _resample(
      points,
      math.max(0.6, brush.size * 0.06 * brush.settings.spacing),
    );
    final total = _totalTravelled(stamps);
    for (var i = 0; i < stamps.length; i++) {
      final stamp = stamps[i];
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final r = math.max(
        0.6,
        brush.size * (0.55 + 0.45 * stamp.pressure) / 2 * taper,
      );
      final n = _noise(i, 41);
      paint.shader = Gradient.radial(
        Offset.zero,
        1.0,
        [
          color.withValues(alpha: alpha * brush.settings.flow * (0.55 + 0.3 * n)),
          color.withValues(alpha: alpha * 0.2 * brush.settings.flow),
          color.withValues(alpha: 0),
        ],
        [0.0, 0.75, 1.0],
      );
      canvas.save();
      canvas.translate(stamp.position.dx, stamp.position.dy);
      canvas.scale(r);
      canvas.drawCircle(Offset.zero, 1, paint);
      canvas.restore();
    }
  }

  // ---------------------------------------------------------------- 水彩

  /// 近似水彩：极软的章、很低的单章透明度、边缘积色。
  /// 单章 alpha 取 ~3%，靠几十次重叠才积出颜色，来回涂会自然变深。
  static void _watercolor(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final stamps = _resample(
      points,
      math.max(0.8, brush.size * 0.06 * brush.settings.spacing),
    );
    final total = _totalTravelled(stamps);
    final flow = brush.settings.flow;
    paint.shader = Gradient.radial(
      Offset.zero,
      1.0,
      [
        color.withValues(alpha: alpha * 0.030 * flow),
        color.withValues(alpha: alpha * 0.024 * flow),
        color.withValues(alpha: alpha * 0.052 * flow),
        color.withValues(alpha: 0),
      ],
      const [0.0, 0.55, 0.9, 1.0],
    );

    for (var i = 0; i < stamps.length; i++) {
      final stamp = stamps[i];
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final radius = math.max(
        1.0,
        brush.size * (0.35 + 0.65 * stamp.pressure) / 2 * taper,
      );
      final jitter = Offset(
        (_noise(i, 11) - 0.5) * brush.size * 0.08,
        (_noise(i, 12) - 0.5) * brush.size * 0.08,
      );
      canvas.save();
      canvas.translate(
        stamp.position.dx + jitter.dx,
        stamp.position.dy + jitter.dy,
      );
      canvas.scale(radius);
      canvas.drawCircle(Offset.zero, 1, paint);
      canvas.restore();
    }
  }

  // ------------------------------------------------------------ 自然纹理

  /// 程序化自然纹理：碎屑/团块沿笔迹分布，硬质做多边形石片，软质做模糊团雾。
  static void _nature(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final s = brush.settings;
    final stamps = _resample(
      points,
      math.max(0.8, brush.size * 0.11 * s.spacing),
    );
    final total = _totalTravelled(stamps);
    final soft = s.hardness < 0.35;
    final clumps = 1 + (s.clump * 4).round();
    final angle = s.textureAngle * math.pi / 180;
    final stretch = 1 + s.grainScale * 0.9;

    for (var i = 0; i < stamps.length; i++) {
      final stamp = stamps[i];
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(
              stamp.travelled,
              total,
              brush.size,
              s.taper,
            );
      final factor = _pressureAlpha(brush, stamp.pressure);
      final radius =
          math.max(0.6, brush.size * (0.45 + 0.55 * stamp.pressure) / 2 * taper);
      final base = s.seed * 131 + i * 17;
      for (var c = 0; c < clumps; c++) {
        final n1 = _noise(base + c, 51);
        final n2 = _noise(base + c, 52);
        final n3 = _noise(base + c, 53);
        final offset = Offset(
          (n1 - 0.5) * radius * 1.25,
          (n2 - 0.5) * radius * 1.25,
        );
        final shardRadius = radius * (0.22 + 0.26 * n3) *
            (1 - s.clump * 0.18);
        final a = alpha *
            factor *
            (0.18 + 0.5 * n3) *
            (0.55 + 0.45 * s.flow);
        paint.color = color.withValues(alpha: a);
        if (soft) {
          paint.maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            math.max(0.4, shardRadius * 0.5),
          );
          canvas.drawCircle(stamp.position + offset, shardRadius, paint);
          paint.maskFilter = null;
        } else {
          canvas.save();
          canvas.translate(
            stamp.position.dx + offset.dx,
            stamp.position.dy + offset.dy,
          );
          canvas.rotate(angle + (n1 - 0.5) * 1.6);
          canvas.scale(stretch, 1.0 - s.clump * 0.25);
          canvas.drawPath(
            _shard(shardRadius, base + c * 7),
            paint,
          );
          canvas.restore();
        }
      }

      // 石面/砂面的细碎颗粒。
      final flecks = (s.grain * 7).round();
      for (var k = 0; k < flecks; k++) {
        final f = _noise(base + k, 61);
        final g = _noise(base + k, 62);
        final h = _noise(base + k, 63);
        paint.color = color.withValues(
          alpha: alpha * factor * (0.06 + 0.2 * h),
        );
        canvas.drawCircle(
          stamp.position +
              Offset((f - 0.5) * radius * 1.4, (g - 0.5) * radius * 1.4),
          math.max(0.3, radius * (0.025 + 0.06 * h) * s.grainScale),
          paint,
        );
      }
    }
  }

  static Path _shard(double radius, int seed) {
    final path = Path();
    const sides = 5;
    for (var i = 0; i < sides; i++) {
      final n = _noise(seed + i, 71);
      final r = radius * (0.5 + 0.7 * n);
      final a = i / sides * math.pi * 2 + (n - 0.5) * 0.6;
      final point = Offset(math.cos(a) * r, math.sin(a) * r);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    return path;
  }

  // ------------------------------------------------------------ 高级厚涂

  /// 高级厚涂：底层颜料 + 偏移阴影 + 鬃毛脊线 + 左上高光。
  ///
  /// 和旧「厚涂」不同，这一支沿行笔方向画多条脊线，并保留真实的高光层，
  /// 配合 height 高度图在 2.5D 光照下会立起来。
  static void _impasto(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final s = brush.settings;
    final stamps = _resample(
      points,
      math.max(0.7, brush.size * 0.07 * s.spacing),
    );
    final total = _totalTravelled(stamps);
    final ridges = 2 + (s.grain * 4).round();

    for (var i = 0; i < stamps.length; i++) {
      final stamp = stamps[i];
      final prev = stamps[math.max(0, i - 1)].position;
      final next = stamps[math.min(stamps.length - 1, i + 1)].position;
      final dir = next - prev;
      final length = dir.distance;
      final tangent = length < 0.01
          ? const Offset(1, 0)
          : Offset(dir.dx / length, dir.dy / length);
      final normal = Offset(-tangent.dy, tangent.dx);
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(
              stamp.travelled,
              total,
              brush.size,
              s.taper,
            );
      final factor = _pressureAlpha(brush, stamp.pressure);
      final radius = math.max(
        0.7,
        brush.size * (0.55 + 0.45 * stamp.pressure) / 2 * taper,
      );
      final a = alpha * factor * s.flow;

      // 底层颜料。
      paint.style = PaintingStyle.fill;
      paint.color = color.withValues(alpha: a * 0.65);
      canvas.drawCircle(stamp.position, radius * 0.88, paint);

      // 右下阴影，让颜料看起来有厚度。
      paint.color = Color.lerp(color, const Color(0xFF000000), 0.38)!
          .withValues(alpha: a * 0.35);
      canvas.drawCircle(
        stamp.position + Offset(radius * 0.16, radius * 0.2),
        radius * 0.78,
        paint,
      );

      // 沿行笔方向的鬃毛脊线。
      paint.style = PaintingStyle.stroke;
      paint.strokeWidth = math.max(0.6, radius * (0.08 + 0.08 * s.grain));
      paint.strokeCap = StrokeCap.round;
      for (var k = 0; k < ridges; k++) {
        final n = _noise(s.seed + i * 13 + k, 81);
        final spread = ridges == 1 ? 0.0 : (k / (ridges - 1) * 2 - 1);
        final offset = normal * spread * radius * 0.62;
        final wobble = (n - 0.5) * radius * 0.25;
        final from = stamp.position +
            offset +
            tangent * (-radius * 0.3) +
            normal * wobble;
        final to = stamp.position +
            offset +
            tangent * (radius * 0.35) +
            normal * wobble;
        paint.color = Color.lerp(color, const Color(0xFFFFFFFF), 0.42)!
            .withValues(alpha: a * (0.18 + 0.3 * n));
        canvas.drawLine(from, to, paint);
      }
      paint.style = PaintingStyle.fill;

      // 左上方高光。
      paint.color = Color.lerp(color, const Color(0xFFFFFFFF), 0.62)!
          .withValues(alpha: a * 0.42);
      canvas.drawCircle(
        stamp.position - Offset(radius * 0.2, radius * 0.26),
        radius * 0.42,
        paint,
      );

      // 细碎颜料颗粒。
      final flecks = (s.grain * 4).round();
      for (var k = 0; k < flecks; k++) {
        final f = _noise(s.seed + i * 9 + k, 91);
        final g = _noise(s.seed + i * 9 + k, 92);
        paint.color = color.withValues(alpha: a * (0.08 + 0.18 * f));
        canvas.drawCircle(
          stamp.position +
              Offset((f - 0.5) * radius * 1.3, (g - 0.5) * radius * 1.3),
          math.max(0.3, radius * 0.035),
          paint,
        );
      }
    }
  }

  // ------------------------------------------------------------ 导入笔尖

  static void _custom(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
    List<double>? cumulative,
  ) {
    final tip = brush.tip;
    if (tip == null) {
      _pen(canvas, points, brush, paint, color, alpha, cumulative);
      return;
    }

    final stamps = _resample(
      points,
      math.max(0.5, brush.size * tip.spacing * brush.settings.spacing),
    );
    final total = _totalTravelled(stamps);
    final baseScale = brush.size / tip.sourceSize;

    final halfWidth = tip.image.width / 2;
    final halfHeight = tip.image.height / 2;
    for (final stamp in stamps) {
      final taper = cumulative == null
          ? 1.0
          : _taperFactor(stamp.travelled, total, brush.size, brush.settings.taper);
      final scale = baseScale * (0.8 + 0.2 * stamp.pressure) * taper;
      paint.colorFilter = ColorFilter.mode(
        color.withValues(
          alpha: alpha * _pressureAlpha(brush, stamp.pressure),
        ),
        BlendMode.srcIn,
      );
      canvas.save();
      canvas.translate(stamp.position.dx, stamp.position.dy);
      canvas.scale(scale);
      canvas.drawImage(tip.image, Offset(-halfWidth, -halfHeight), paint);
      canvas.restore();
    }
  }

  // ---------------------------------------------------------------- 工具

  static double _totalTravelled(List<_Stamp> stamps) =>
      stamps.isEmpty ? 0.0 : stamps.last.travelled;

  /// 按固定间距沿折线重采样，压力线性插值，同时记录累计弧长。
  static List<_Stamp> _resample(List<StrokePoint> points, double spacing) {
    if (points.isEmpty) return const [];
    if (points.length == 1) {
      return [_Stamp(points.first.position, points.first.pressure, 0)];
    }

    final out = <_Stamp>[_Stamp(points.first.position, points.first.pressure, 0)];
    var next = spacing;
    var travelled = 0.0;

    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      final segment = (b.position - a.position).distance;
      if (segment < 1e-6) continue;
      while (travelled + segment >= next) {
        final t = (next - travelled) / segment;
        out.add(_Stamp(
          Offset.lerp(a.position, b.position, t)!,
          a.pressure + (b.pressure - a.pressure) * t,
          next,
        ));
        next += spacing;
      }
      travelled += segment;
    }

    final last = points.last;
    if (out.last.position != last.position) {
      out.add(_Stamp(last.position, last.pressure, travelled));
    }
    return out;
  }

  /// 确定性噪声：笔迹重绘时颗粒不能抖动，否则画面会闪。
  static double _noise(int index, int salt) {
    var x = (index * 374761393 + salt * 668265263) & 0x7fffffff;
    x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff;
    return ((x ^ (x >> 16)) & 0xFFFF) / 65535.0;
  }
}
