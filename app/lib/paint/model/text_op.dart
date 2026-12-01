import 'dart:math' as math;
import 'package:co2/i18n/i18n.dart';
import 'package:flutter/painting.dart';

import 'layer_op.dart';

/// 文字效果。花样都在这里，跟着操作一起存进 .co2。
enum TextEffect { solid, outline, shadow, glow }

extension TextEffectLabel on TextEffect {
  String get label => switch (this) {
        TextEffect.solid => t('实心'),
        TextEffect.outline => t('空心描边'),
        TextEffect.shadow => t('投影'),
        TextEffect.glow => t('发光'),
      };
}

/// 三种字族，用系统里最常见的字体兜底。
enum TextFamily { sans, serif, mono }

extension TextFamilyInfo on TextFamily {
  String get label => switch (this) {
        TextFamily.sans => t('黑体'),
        TextFamily.serif => t('衬线'),
        TextFamily.mono => t('等宽'),
      };

  List<String> get fallback => switch (this) {
        TextFamily.sans => const [
            'Noto Sans CJK SC',
            'Noto Sans SC',
            'PingFang SC',
            'Microsoft YaHei',
            'sans-serif',
          ],
        TextFamily.serif => const [
            'Noto Serif CJK SC',
            'Noto Serif SC',
            'Songti SC',
            'SimSun',
            'serif',
          ],
        TextFamily.mono => const [
            'Noto Sans Mono CJK SC',
            'Menlo',
            'Consolas',
            'monospace',
          ],
      };
}

/// 文字图层操作。
///
/// 和笔迹一样是矢量：字号、旋转、描边、发光都在重放时算，
/// 放大不会糊，删除/改字也不会留下底图。
class TextOp extends LayerOp {
  TextOp({
    required this.id,
    required this.text,
    required this.position,
    required this.width,
    this.fontSize = 64,
    this.color = const Color(0xFF000000),
    this.family = TextFamily.sans,
    this.bold = false,
    this.italic = false,
    this.align = TextAlign.left,
    this.letterSpacing = 0,
    this.lineHeight = 1.2,
    this.rotation = 0,
    this.opacity = 1,
    this.effect = TextEffect.solid,
  });

  final String id;
  final String text;

  /// 文本框左上角（文档坐标）。
  final Offset position;

  /// 自动换行宽度；0 表示按画布剩余宽度。
  final double width;
  final double fontSize;
  final Color color;
  final TextFamily family;
  final bool bold;
  final bool italic;
  final TextAlign align;
  final double letterSpacing;
  final double lineHeight;

  /// 弧度，绕文本框中心旋转。
  final double rotation;
  final double opacity;
  final TextEffect effect;

  TextStyle get _style => TextStyle(
        fontSize: fontSize,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        fontFamily: family.fallback.first,
        fontFamilyFallback: family.fallback,
        letterSpacing: letterSpacing,
        height: lineHeight,
      );

  double _wrapWidth(Size document) {
    final available = math.max(8.0, document.width - position.dx);
    if (width > 0) return math.min(width, available);
    return available;
  }

  TextPainter _layout(
    Size document, {
    Paint? foreground,
  }) {
    final style = foreground == null
        ? _style.copyWith(color: color)
        : _style.copyWith(foreground: foreground);
    return TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: align,
    )..layout(maxWidth: _wrapWidth(document));
  }

  /// 未旋转时的文本尺寸。
  Size measure(Size document) {
    final painter = _layout(document);
    return Size(painter.width, painter.height);
  }

  Size? _cachedSize;
  Size? _cachedFor;

  Size sizeIn(Size document) {
    if (_cachedSize != null && _cachedFor == document) return _cachedSize!;
    final measured = measure(document);
    _cachedSize = measured;
    _cachedFor = document;
    return measured;
  }

  Rect rectIn(Size document) {
    final size = sizeIn(document);
    return Rect.fromLTWH(position.dx, position.dy, size.width, size.height);
  }

  /// 旋转后的外接矩形。
  Rect rotatedBounds(Size document) {
    final rect = rectIn(document);
    if (rotation.abs() < 0.001) return rect;
    final center = rect.center;
    final corners = [
      rect.topLeft,
      rect.topRight,
      rect.bottomRight,
      rect.bottomLeft,
    ].map((p) {
      final v = p - center;
      return Offset(
        center.dx + v.dx * math.cos(rotation) - v.dy * math.sin(rotation),
        center.dy + v.dx * math.sin(rotation) + v.dy * math.cos(rotation),
      );
    }).toList();
    var left = corners.first.dx, right = corners.first.dx;
    var top = corners.first.dy, bottom = corners.first.dy;
    for (final p in corners.skip(1)) {
      left = math.min(left, p.dx);
      right = math.max(right, p.dx);
      top = math.min(top, p.dy);
      bottom = math.max(bottom, p.dy);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  bool hitTest(Offset point, Size document) {
    final rect = rectIn(document);
    if (rotation.abs() < 0.001) return rect.inflate(fontSize * 0.2).contains(point);
    final center = rect.center;
    final v = point - center;
    final local = Offset(
      center.dx + v.dx * math.cos(-rotation) - v.dy * math.sin(-rotation),
      center.dy + v.dx * math.sin(-rotation) + v.dy * math.cos(-rotation),
    );
    return rect.inflate(fontSize * 0.2).contains(local);
  }

  @override
  void paint(Canvas canvas, Size documentSize) {
    if (text.trim().isEmpty) return;
    final rect = rectIn(documentSize);
    canvas.save();
    final center = rect.center;
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.translate(-center.dx, -center.dy);

    if (opacity < 0.999) {
      canvas.saveLayer(
        rect.inflate(fontSize * 4 + 32),
        Paint()
          ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0)),
      );
    }

    switch (effect) {
      case TextEffect.solid:
        _layout(documentSize, foreground: Paint()..color = color)
            .paint(canvas, position);
      case TextEffect.outline:
        _layout(
          documentSize,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.0, fontSize * 0.055)
            ..strokeJoin = StrokeJoin.round
            ..color = color,
        ).paint(canvas, position);
      case TextEffect.shadow:
        _layout(
          documentSize,
          foreground: Paint()
            ..color = const Color(0x66000000)
            ..maskFilter = MaskFilter.blur(
              BlurStyle.normal,
              math.max(2.0, fontSize * 0.055),
            ),
        ).paint(canvas, position + Offset(0, fontSize * 0.05));
        _layout(documentSize, foreground: Paint()..color = color)
            .paint(canvas, position);
      case TextEffect.glow:
        final glow = Paint()
          ..color = color.withValues(alpha: 0.55)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            math.max(3.0, fontSize * 0.12),
          );
        _layout(documentSize, foreground: glow).paint(canvas, position);
        _layout(documentSize, foreground: Paint()..color = color)
            .paint(canvas, position);
    }

    if (opacity < 0.999) canvas.restore();
    canvas.restore();
  }

  TextOp copyWith({
    String? text,
    Offset? position,
    double? width,
    double? fontSize,
    Color? color,
    TextFamily? family,
    bool? bold,
    bool? italic,
    TextAlign? align,
    double? letterSpacing,
    double? lineHeight,
    double? rotation,
    double? opacity,
    TextEffect? effect,
  }) {
    return TextOp(
      id: id,
      text: text ?? this.text,
      position: position ?? this.position,
      width: width ?? this.width,
      fontSize: fontSize ?? this.fontSize,
      color: color ?? this.color,
      family: family ?? this.family,
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      align: align ?? this.align,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      lineHeight: lineHeight ?? this.lineHeight,
      rotation: rotation ?? this.rotation,
      opacity: opacity ?? this.opacity,
      effect: effect ?? this.effect,
    );
  }
}
