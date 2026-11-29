import 'brush.dart';

/// 可调的笔刷参数。笔尖形状仍由类型决定，这里调的是「手感」。
class BrushSettings {
  const BrushSettings({
    this.spacing = 1.0,
    this.hardness = 0.65,
    this.flow = 1.0,
    this.taper = 0.75,
    this.height = 0,
    this.pressureOpacity = 0.45,
  });

  /// 印章间距倍率。越小越连续、越慢；越大越像一串珠子。
  final double spacing;

  /// 边缘硬度 0..1。0 = 极软（刷子/水彩），1 = 硬边。
  final double hardness;

  /// 单章流量 0..1。只对叠加型笔尖（马克笔/水彩）有意义。
  final double flow;

  /// 收笔锥形强度 0..1。0 = 不收笔，1 = 最尖。
  final double taper;

  /// 0..1 笔触高度，供 2.5D 光照算浮雕。
  final double height;

  /// 0..1 压感透明度：轻按更透、重按更实。0 表示不响应压力。
  final double pressureOpacity;

  BrushSettings copyWith({
    double? spacing,
    double? hardness,
    double? flow,
    double? taper,
    double? pressureOpacity,
  }) {
    return BrushSettings(
      spacing: spacing ?? this.spacing,
      hardness: hardness ?? this.hardness,
      flow: flow ?? this.flow,
      taper: taper ?? this.taper,
      pressureOpacity: pressureOpacity ?? this.pressureOpacity,
    );
  }

  /// 每种笔尖出厂时的默认手感。
  static BrushSettings defaultsFor(BrushType type) => switch (type) {
        BrushType.pen => const BrushSettings(hardness: 1.0, taper: 0.7),
        BrushType.pencil =>
          const BrushSettings(hardness: 0.9, taper: 0.6, height: 0.1),
        BrushType.calligraphy => const BrushSettings(hardness: 1.0, taper: 0.5),
        BrushType.brush =>
          const BrushSettings(hardness: 0.35, taper: 0.8, height: 0.5),
        BrushType.marker => const BrushSettings(
            hardness: 0.85,
            flow: 0.85,
            taper: 0.45,
            height: 0.2,
          ),
        BrushType.watercolor =>
          const BrushSettings(hardness: 0.12, flow: 0.8, taper: 0.5),
        BrushType.airbrush =>
          const BrushSettings(spacing: 0.7, hardness: 0.05, flow: 0.5, taper: 0.6),
        BrushType.chalk =>
          const BrushSettings(spacing: 1.1, hardness: 0.95, flow: 0.9, taper: 0.35, height: 0.6),
        BrushType.willow =>
          const BrushSettings(spacing: 0.8, hardness: 1.0, taper: 0.85, height: 0.4),
        BrushType.thick =>
          const BrushSettings(spacing: 0.5, hardness: 0.8, flow: 0.85, taper: 0.4, height: 1.0),
        BrushType.liner =>
          const BrushSettings(hardness: 1.0, taper: 0.25, height: 0.05),
        BrushType.bristle => const BrushSettings(
            spacing: 0.5, hardness: 0.9, flow: 0.9, taper: 0.4, height: 0.7),
        BrushType.splatter => const BrushSettings(
            spacing: 1.4, hardness: 1.0, flow: 0.8, taper: 0.1, height: 0.2),
        BrushType.gouache => const BrushSettings(
            hardness: 0.55, flow: 0.9, taper: 0.5, height: 0.5),
        BrushType.custom => const BrushSettings(hardness: 1.0, taper: 0.5),
      };

  Map<String, Object?> toJson() => {
        'spacing': spacing,
        'hardness': hardness,
        'flow': flow,
        'taper': taper,
        'height': height,
        'pressureOpacity': pressureOpacity,
      };

  static BrushSettings fromJson(Map<String, dynamic>? raw) {
    if (raw == null) return const BrushSettings();
    return BrushSettings(
      spacing: (raw['spacing'] as num?)?.toDouble() ?? 1.0,
      hardness: (raw['hardness'] as num?)?.toDouble() ?? 0.65,
      flow: (raw['flow'] as num?)?.toDouble() ?? 1.0,
      taper: (raw['taper'] as num?)?.toDouble() ?? 0.75,
      height: (raw['height'] as num?)?.toDouble() ?? 0,
      pressureOpacity:
          (raw['pressureOpacity'] as num?)?.toDouble() ?? 0.45,
    );
  }
}
