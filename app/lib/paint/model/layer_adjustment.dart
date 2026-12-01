import 'dart:math' as math;

/// 调整图层参数：只调颜色，不碰像素，随时可改可删。
class LayerAdjustment {
  const LayerAdjustment({
    this.brightness = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.hue = 0,
  });

  /// -1..1
  final double brightness;

  /// -1..1
  final double contrast;

  /// -1..1
  final double saturation;

  /// -180..180 度
  final double hue;

  bool get isNeutral =>
      brightness.abs() < 0.001 &&
      contrast.abs() < 0.001 &&
      saturation.abs() < 0.001 &&
      hue.abs() < 0.01;

  LayerAdjustment copyWith({
    double? brightness,
    double? contrast,
    double? saturation,
    double? hue,
  }) {
    return LayerAdjustment(
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
      hue: hue ?? this.hue,
    );
  }

  /// Flutter ColorFilter.matrix 用的 4x5 矩阵。
  List<double> get matrix {
    if (isNeutral) return _identity;
    var m = _identity;
    if (hue.abs() > 0.01) m = _mul(_hueMatrix(hue), m);
    if (saturation.abs() > 0.001) m = _mul(_saturationMatrix(saturation), m);
    if (contrast.abs() > 0.001) m = _mul(_contrastMatrix(contrast), m);
    if (brightness.abs() > 0.001) m = _mul(_brightnessMatrix(brightness), m);
    return m;
  }

  Map<String, Object?> toJson() => {
        'brightness': brightness,
        'contrast': contrast,
        'saturation': saturation,
        'hue': hue,
      };

  static LayerAdjustment fromJson(Map<String, dynamic>? raw) {
    if (raw == null) return const LayerAdjustment();
    return LayerAdjustment(
      brightness: (raw['brightness'] as num?)?.toDouble() ?? 0,
      contrast: (raw['contrast'] as num?)?.toDouble() ?? 0,
      saturation: (raw['saturation'] as num?)?.toDouble() ?? 0,
      hue: (raw['hue'] as num?)?.toDouble() ?? 0,
    );
  }

  static const List<double> _identity = [
    1, 0, 0, 0, 0,
    0, 1, 0, 0, 0,
    0, 0, 1, 0, 0,
    0, 0, 0, 1, 0,
  ];

  static List<double> _brightnessMatrix(double value) {
    final offset = value * 255;
    return [
      1, 0, 0, 0, offset,
      0, 1, 0, 0, offset,
      0, 0, 1, 0, offset,
      0, 0, 0, 1, 0,
    ];
  }

  static List<double> _contrastMatrix(double value) {
    final scale = 1 + value;
    final offset = 128 * (1 - scale);
    return [
      scale, 0, 0, 0, offset,
      0, scale, 0, 0, offset,
      0, 0, scale, 0, offset,
      0, 0, 0, 1, 0,
    ];
  }

  static List<double> _saturationMatrix(double value) {
    final s = 1 + value;
    final r = 0.2126 * (1 - s);
    final g = 0.7152 * (1 - s);
    final b = 0.0722 * (1 - s);
    return [
      r + s, g, b, 0, 0,
      r, g + s, b, 0, 0,
      r, g, b + s, 0, 0,
      0, 0, 0, 1, 0,
    ];
  }

  static List<double> _hueMatrix(double degrees) {
    final rad = degrees * math.pi / 180;
    final c = math.cos(rad);
    final s = math.sin(rad);
    return [
      0.213 + 0.787 * c - 0.213 * s,
      0.715 - 0.715 * c - 0.715 * s,
      0.072 - 0.072 * c + 0.928 * s,
      0, 0,
      0.213 - 0.213 * c + 0.143 * s,
      0.715 + 0.285 * c + 0.140 * s,
      0.072 - 0.072 * c - 0.283 * s,
      0, 0,
      0.213 - 0.213 * c - 0.787 * s,
      0.715 - 0.715 * c + 0.715 * s,
      0.072 + 0.928 * c + 0.072 * s,
      0, 0,
      0, 0, 0, 1, 0,
    ];
  }

  /// 4x5 仿射矩阵相乘：先 b 后 a。
  static List<double> _mul(List<double> a, List<double> b) {
    final out = List<double>.filled(20, 0);
    for (var row = 0; row < 4; row++) {
      for (var col = 0; col < 5; col++) {
        var value = 0.0;
        for (var k = 0; k < 4; k++) {
          value += a[row * 5 + k] * b[k * 5 + col];
        }
        if (col == 4) value += a[row * 5 + 4];
        out[row * 5 + col] = value;
      }
    }
    return out;
  }
}
