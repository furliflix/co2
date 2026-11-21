import 'dart:math' as math;
import 'dart:ui';

import '../model/brush.dart';
import '../model/stroke.dart';
import '../model/symmetry.dart';

/// 把一条笔迹画到画布上。
///
/// 两种渲染方式：
/// - 带状多边形（钢笔）：一条轮廓一次填充，边缘干净；
/// - 印章（铅笔、书法、刷子、导入笔尖）：沿路径按间距盖笔尖，
///   能做出软边、斜切、颗粒和任意位图笔尖。
///
/// 不透明度低于 1 时整笔先画进一个离屏图层，再一次性以该不透明度合成，
/// 否则相邻印章会在重叠处叠加变深。橡皮反过来：用 dstOut 逐章擦除，
/// 这样软边橡皮才有过渡，而不是一刀切。
class BrushRenderer {
  static void paint(
    Canvas canvas,
    Brush brush,
    List<StrokePoint> points,
    Rect bounds, {
    Symmetry symmetry = const Symmetry(),
    Size? documentSize,
  }) {
    if (points.isEmpty) return;
    final document = documentSize ?? bounds.size;

    void drawAll() {
      _body(canvas, brush, points);
      symmetry.forEachExtraTransform(
        canvas,
        document,
        () => _body(canvas, brush, points),
      );
    }

    // 叠加型笔尖（马克笔/水彩）就是要在同一笔内越叠越深，
    // 其余笔尖整笔包一层离屏图层，保证一笔之内颜色均匀。
    if (brush.erase || brush.buildsUp || brush.opacity >= 0.999) {
      drawAll();
      return;
    }

    final layerBounds = symmetry.active ? (Offset.zero & document) : bounds;
    canvas.saveLayer(
      layerBounds,
      Paint()..color = Color.fromRGBO(255, 255, 255, brush.opacity),
    );
    drawAll();
    canvas.restore();
  }

  static void _body(Canvas canvas, Brush brush, List<StrokePoint> points) {
    final color = brush.erase ? const Color(0xFFFFFFFF) : brush.color;
    final alpha =
        (brush.erase || brush.buildsUp) ? brush.opacity : 1.0;
    final paint = Paint()
      ..isAntiAlias = true
      ..blendMode = brush.erase ? BlendMode.dstOut : BlendMode.srcOver;

    switch (brush.type) {
      case BrushType.pen:
        _pen(canvas, points, brush, paint, color, alpha);
      case BrushType.pencil:
        _pencil(canvas, points, brush, paint, color, alpha);
      case BrushType.calligraphy:
        _calligraphy(canvas, points, brush, paint, color, alpha);
      case BrushType.brush:
        _soft(canvas, points, brush, paint, color, alpha);
      case BrushType.marker:
        _marker(canvas, points, brush, paint, color, alpha);
      case BrushType.watercolor:
        _watercolor(canvas, points, brush, paint, color, alpha);
      case BrushType.custom:
        _custom(canvas, points, brush, paint, color, alpha);
    }
  }

  // ---------------------------------------------------------------- 钢笔

  static void _pen(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
  ) {
    paint.color = color.withValues(alpha: alpha);
    double radiusOf(double pressure) =>
        brush.size * (0.35 + 0.65 * pressure) / 2;

    if (points.length == 1) {
      canvas.drawCircle(points.first.position, radiusOf(points.first.pressure), paint);
      return;
    }

    // 压感变宽不能再用「一条带状多边形」：急转折处它会自相交，
    // 非零填充把重叠区反相，挖出菱形空洞；用 Path.combine 修又太慢。
    //
    // 这里改成「每段一个四边形 + 每个采样点一个关节圆」：
    // 四边形之间方向一致，重叠只会相加不会相消；关节圆单独一次绘制，
    // 用来填住转折外侧的缺口。全程两次 drawPath，没有布尔运算。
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
      final ra = radiusOf(a.pressure);
      final rb = radiusOf(b.pressure);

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

    for (final point in points) {
      final radius = radiusOf(point.pressure);
      if (radius <= 0) continue;
      joints.addOval(Rect.fromCircle(center: point.position, radius: radius));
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
  ) {
    final stamps = _resample(points, math.max(0.7, brush.size * 0.09));
    for (var i = 0; i < stamps.length; i++) {
      final stamp = stamps[i];
      final n1 = _noise(i, 1);
      final n2 = _noise(i, 2);
      final n3 = _noise(i, 3);
      final radius = brush.size * (0.38 + 0.62 * stamp.pressure) / 2;
      final offset = Offset(
        (n1 - 0.5) * brush.size * 0.10,
        (n2 - 0.5) * brush.size * 0.10,
      );
      paint.color = color.withValues(alpha: alpha * (0.55 + 0.45 * n3));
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
  ) {
    paint.color = color.withValues(alpha: alpha);
    final stamps = _resample(points, math.max(0.8, brush.size * 0.05));
    const nibAngle = -math.pi / 4;
    final thickness = math.max(1.2, brush.size * 0.11);

    for (final stamp in stamps) {
      final length = brush.size * (0.45 + 0.55 * stamp.pressure);
      canvas.save();
      canvas.translate(stamp.position.dx, stamp.position.dy);
      canvas.rotate(nibAngle);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: length,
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
  ) {
    final stamps = _resample(points, math.max(0.6, brush.size * 0.06));
    paint.shader = Gradient.radial(
      Offset.zero,
      1.0,
      [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
      const [0.35, 1.0],
    );

    for (final stamp in stamps) {
      final radius =
          math.max(0.5, brush.size * (0.25 + 0.75 * stamp.pressure) / 2);
      canvas.save();
      canvas.translate(stamp.position.dx, stamp.position.dy);
      canvas.scale(radius);
      canvas.drawCircle(Offset.zero, 1, paint);
      canvas.restore();
    }
  }

  // -------------------------------------------------------------- 马克笔

  /// 扁平的圆头印章 + 叠加变深。硬边、重叠处明显加深，是马克笔的签名。
  static void _marker(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
  ) {
    final spacing = math.max(0.8, brush.size * 0.07);
    final stamps = _resample(points, spacing);
    final radius = brush.size / 2;
    // 相邻印章重叠十几次，单章直接给满 alpha 会立刻叠成全黑。
    // 按重叠次数反推：整笔一遍之后的浓度 ≈ 设定的不透明度。
    final overlap = math.max(1.0, 2 * radius / spacing);
    final perStamp = (1 - math.pow(1 - alpha, 1 / overlap)).toDouble();
    paint.shader = Gradient.radial(
      Offset.zero,
      1.0,
      [
        color.withValues(alpha: perStamp),
        color.withValues(alpha: perStamp),
        color.withValues(alpha: 0),
      ],
      const [0.0, 0.84, 1.0],
    );

    for (final stamp in stamps) {
      final radius =
          math.max(0.5, brush.size * (0.9 + 0.1 * stamp.pressure) / 2);
      canvas.save();
      canvas.translate(stamp.position.dx, stamp.position.dy);
      canvas.scale(radius);
      canvas.drawCircle(Offset.zero, 1, paint);
      canvas.restore();
    }
  }

  // ---------------------------------------------------------------- 水彩

  /// 近似水彩：极软的章、很低的单章透明度、边缘积色。
  ///
  /// 单章 alpha 取 ~3%，靠几十次重叠才积出颜色，所以来回涂会自然变深；
  /// 边缘比中心深一档，模拟颜料在边界沉积。真正的湿画扩散要解流体方程，
  /// 不在这一版范围内。
  static void _watercolor(
    Canvas canvas,
    List<StrokePoint> points,
    Brush brush,
    Paint paint,
    Color color,
    double alpha,
  ) {
    final stamps = _resample(points, math.max(0.8, brush.size * 0.06));
    paint.shader = Gradient.radial(
      Offset.zero,
      1.0,
      [
        color.withValues(alpha: alpha * 0.030),
        color.withValues(alpha: alpha * 0.024),
        color.withValues(alpha: alpha * 0.052),
        color.withValues(alpha: 0),
      ],
      const [0.0, 0.55, 0.9, 1.0],
    );

    for (var i = 0; i < stamps.length; i++) {
      final stamp = stamps[i];
      final radius =
          math.max(1.0, brush.size * (0.35 + 0.65 * stamp.pressure) / 2);
      final jitter = Offset(
        (_noise(i, 11) - 0.5) * brush.size * 0.08,
        (_noise(i, 12) - 0.5) * brush.size * 0.08,
      );
      canvas.save();
      canvas.translate(stamp.position.dx + jitter.dx, stamp.position.dy + jitter.dy);
      canvas.scale(radius);
      canvas.drawCircle(Offset.zero, 1, paint);
      canvas.restore();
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
  ) {
    final tip = brush.tip;
    if (tip == null) {
      _pen(canvas, points, brush, paint, color, alpha);
      return;
    }

    final stamps = _resample(points, math.max(0.5, brush.size * tip.spacing));
    final baseScale = brush.size / tip.sourceSize;
    paint.colorFilter = ColorFilter.mode(
      color.withValues(alpha: alpha),
      BlendMode.srcIn,
    );

    final halfWidth = tip.image.width / 2;
    final halfHeight = tip.image.height / 2;
    for (final stamp in stamps) {
      final scale = baseScale * (0.8 + 0.2 * stamp.pressure);
      canvas.save();
      canvas.translate(stamp.position.dx, stamp.position.dy);
      canvas.scale(scale);
      canvas.drawImage(
        tip.image,
        Offset(-halfWidth, -halfHeight),
        paint,
      );
      canvas.restore();
    }
  }

  // ---------------------------------------------------------------- 工具

  /// 按固定间距沿折线重采样，压力线性插值。
  static List<StrokePoint> _resample(List<StrokePoint> points, double spacing) {
    if (points.length <= 1) return points;
    final out = <StrokePoint>[points.first];
    var next = spacing;
    var travelled = 0.0;

    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      final segment = (b.position - a.position).distance;
      if (segment < 1e-6) continue;
      while (travelled + segment >= next) {
        final t = (next - travelled) / segment;
        out.add(StrokePoint(
          Offset.lerp(a.position, b.position, t)!,
          a.pressure + (b.pressure - a.pressure) * t,
        ));
        next += spacing;
      }
      travelled += segment;
    }

    if (out.last.position != points.last.position) out.add(points.last);
    return out;
  }

  /// 确定性噪声：笔迹重绘时颗粒不能抖动，否则画面会闪。
  static double _noise(int index, int salt) {
    var x = (index * 374761393 + salt * 668265263) & 0x7fffffff;
    x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff;
    return ((x ^ (x >> 16)) & 0xFFFF) / 65535.0;
  }
}
