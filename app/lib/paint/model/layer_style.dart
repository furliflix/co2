import 'dart:ui';

/// 图层样式：描边、投影、发光。非破坏，画在图层内容的下方/外圈。
class LayerStyle {
  const LayerStyle({
    this.stroke = false,
    this.strokeWidth = 6,
    this.shadow = false,
    this.shadowOffset = const Offset(0, 8),
    this.shadowBlur = 12,
    this.glow = false,
    this.glowBlur = 18,
  });

  final bool stroke;
  final double strokeWidth;
  final bool shadow;
  final Offset shadowOffset;
  final double shadowBlur;
  final bool glow;
  final double glowBlur;

  static const Color strokeColor = Color(0xCC000000);
  static const Color shadowColor = Color(0x66000000);
  static const Color glowColor = Color(0x99FFE2A0);

  bool get enabled => stroke || shadow || glow;

  LayerStyle copyWith({
    bool? stroke,
    double? strokeWidth,
    bool? shadow,
    Offset? shadowOffset,
    double? shadowBlur,
    bool? glow,
    double? glowBlur,
  }) {
    return LayerStyle(
      stroke: stroke ?? this.stroke,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      shadow: shadow ?? this.shadow,
      shadowOffset: shadowOffset ?? this.shadowOffset,
      shadowBlur: shadowBlur ?? this.shadowBlur,
      glow: glow ?? this.glow,
      glowBlur: glowBlur ?? this.glowBlur,
    );
  }

  Map<String, Object?> toJson() => {
        'stroke': stroke,
        'strokeWidth': strokeWidth,
        'shadow': shadow,
        'shadowX': shadowOffset.dx,
        'shadowY': shadowOffset.dy,
        'shadowBlur': shadowBlur,
        'glow': glow,
        'glowBlur': glowBlur,
      };

  static LayerStyle? fromJson(Map<String, dynamic>? raw) {
    if (raw == null) return null;
    return LayerStyle(
      stroke: raw['stroke'] as bool? ?? false,
      strokeWidth: (raw['strokeWidth'] as num?)?.toDouble() ?? 6,
      shadow: raw['shadow'] as bool? ?? false,
      shadowOffset: Offset(
        (raw['shadowX'] as num?)?.toDouble() ?? 0,
        (raw['shadowY'] as num?)?.toDouble() ?? 8,
      ),
      shadowBlur: (raw['shadowBlur'] as num?)?.toDouble() ?? 12,
      glow: raw['glow'] as bool? ?? false,
      glowBlur: (raw['glowBlur'] as num?)?.toDouble() ?? 18,
    );
  }
}

/// 在内容之前画样式。调用方负责把 picture 限制在本层的内容范围内。
void paintLayerStyle(
  Canvas canvas,
  Picture picture,
  Rect rect,
  LayerStyle style,
) {
  void silhouette(Paint paint) {
    canvas.saveLayer(rect, paint);
    canvas.drawPicture(picture);
    canvas.restore();
  }

  try {
    if (style.shadow) {
      canvas.save();
      canvas.translate(style.shadowOffset.dx, style.shadowOffset.dy);
      silhouette(
        Paint()
          ..colorFilter =
              ColorFilter.mode(LayerStyle.shadowColor, BlendMode.srcIn)
          ..imageFilter = ImageFilter.blur(
            sigmaX: style.shadowBlur,
            sigmaY: style.shadowBlur,
          ),
      );
      canvas.restore();
    }
    if (style.glow) {
      silhouette(
        Paint()
          ..colorFilter =
              ColorFilter.mode(LayerStyle.glowColor, BlendMode.srcIn)
          ..imageFilter = ImageFilter.blur(
            sigmaX: style.glowBlur,
            sigmaY: style.glowBlur,
          ),
      );
    }
    if (style.stroke && style.strokeWidth > 0.2) {
      silhouette(
        Paint()
          ..colorFilter =
              ColorFilter.mode(LayerStyle.strokeColor, BlendMode.srcIn)
          ..imageFilter = ImageFilter.dilate(
            radiusX: style.strokeWidth,
            radiusY: style.strokeWidth,
          ),
      );
    }
  } catch (_) {
    // 个别驱动不支持 dilate/blur 组合时，样式静默跳过，不打断整帧。
  }
}
