import 'dart:math' as math;
import 'package:co2/i18n/i18n.dart';
import 'dart:ui';

enum LightShape { linear, radial }

enum LightBlend { normal, multiply, screen, softLight }

extension LightBlendInfo on LightBlend {
  String get label => switch (this) {
        LightBlend.normal => t('正常'),
        LightBlend.multiply => t('正片叠底'),
        LightBlend.screen => t('滤色'),
        LightBlend.softLight => t('柔光'),
      };

  BlendMode get blendMode => switch (this) {
        LightBlend.normal => BlendMode.srcOver,
        LightBlend.multiply => BlendMode.multiply,
        LightBlend.screen => BlendMode.screen,
        LightBlend.softLight => BlendMode.softLight,
      };
}

/// 文档级效果：滤镜（调色 + 模糊）和光影（方向光叠加）。
///
/// 都是非破坏性的——像素没被改，只影响合成。随时可调、可关、可重置，
/// 也会随文档一起保存。
class DocumentEffects {
  const DocumentEffects({
    this.brightness = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.hue = 0,
    this.blur = 0,
    this.invert = false,
    this.glow = 0,
    this.grain = 0,
    this.lightOn = false,
    this.lightShape = LightShape.linear,
    this.lightAngle = 135,
    this.lightIntensity = 0.4,
    this.temperature = 0,
    this.lightBlend = LightBlend.softLight,
    this.lightBands = 0,
    this.lightColor,
    this.relief = 0.6,
    this.shadowStrength = 0.4,
    this.ambient = 0.7,
    this.rimStrength = 0.35,
  });

  static const DocumentEffects none = DocumentEffects();

  /// -1..1
  final double brightness;
  final double contrast;
  final double saturation;

  /// -180..180 度
  final double hue;

  /// 0..24 px
  final double blur;

  /// 反转色（负片）
  final bool invert;

  /// 0..1 发光强度
  final double glow;

  /// 0..1 颗粒强度
  final double grain;

  final bool lightOn;
  final LightShape lightShape;

  /// 0..360 度，0 = 从上到下
  final double lightAngle;

  /// 0..1
  final double lightIntensity;

  /// -1 冷 .. 1 暖
  final double temperature;

  final LightBlend lightBlend;

  /// 0 = 平滑光；2–4 = 硬分色阶（三渲二的观感）。
  final int lightBands;

  /// 从 glTF 等外部导入的灯光颜色；null 时用冷暖色温推导。
  final Color? lightColor;

  /// 0..1 高度浮雕强度（偏移光照的整体权重）。
  final double relief;

  /// 0..1 高度阴影/环境遮蔽强度。
  final double shadowStrength;

  /// 0..1 环境光：越高暗部越亮。
  final double ambient;

  /// 0..1 边缘光强度。
  final double rimStrength;

  bool get hasFilter =>
      brightness != 0 ||
      contrast != 0 ||
      saturation != 0 ||
      hue != 0 ||
      blur > 0;

  bool get hasInvert => invert;

  bool get hasGlow => glow > 0.001;

  bool get hasGrain => grain > 0.001;

  bool get hasLight => lightOn && lightIntensity > 0.001;

  bool get isNeutral =>
      !hasFilter && !hasLight && !hasInvert && !hasGlow && !hasGrain;

  DocumentEffects copyWith({
    double? brightness,
    double? contrast,
    double? saturation,
    double? hue,
    double? blur,
    bool? invert,
    double? glow,
    double? grain,
    bool? lightOn,
    LightShape? lightShape,
    double? lightAngle,
    double? lightIntensity,
    double? temperature,
    LightBlend? lightBlend,
    int? lightBands,
    Color? lightColor,
    double? relief,
    double? shadowStrength,
    double? ambient,
    double? rimStrength,
  }) {
    return DocumentEffects(
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
      hue: hue ?? this.hue,
      blur: blur ?? this.blur,
      invert: invert ?? this.invert,
      glow: glow ?? this.glow,
      grain: grain ?? this.grain,
      lightOn: lightOn ?? this.lightOn,
      lightShape: lightShape ?? this.lightShape,
      lightAngle: lightAngle ?? this.lightAngle,
      lightIntensity: lightIntensity ?? this.lightIntensity,
      temperature: temperature ?? this.temperature,
      lightBlend: lightBlend ?? this.lightBlend,
      lightBands: lightBands ?? this.lightBands,
      lightColor: lightColor ?? this.lightColor,
      relief: relief ?? this.relief,
      shadowStrength: shadowStrength ?? this.shadowStrength,
      ambient: ambient ?? this.ambient,
      rimStrength: rimStrength ?? this.rimStrength,
    );
  }

  ColorFilter? get colorFilter =>
      hasFilter ? ColorFilter.matrix(_colorMatrix()) : null;

  ImageFilter? get imageFilter =>
      blur > 0.01 ? ImageFilter.blur(sigmaX: blur, sigmaY: blur) : null;

  /// 把光影叠加画到 [rect] 上。调用方负责把这段画在滤镜组内部。
  void paintLight(Canvas canvas, Rect rect) {
    if (!hasLight) return;

    final base = lightColor ??
        Color.lerp(
          const Color(0xFFCFE3FF),
          const Color(0xFFFFE7C2),
          (temperature.clamp(-1.0, 1.0) + 1) / 2,
        )!;
    final high = base.withValues(alpha: lightIntensity);
    final low = const Color(0xFF000000).withValues(alpha: lightIntensity);

    late final Shader shader;
    switch (lightShape) {
      case LightShape.linear:
        final radians = lightAngle * math.pi / 180;
        final dx = math.sin(radians);
        final dy = math.cos(radians);
        final center = rect.center;
        final extent = rect.longestSide / 2;
        final bands = lightBands.clamp(0, 4);
        final colors = <Color>[];
        final stops = <double>[];
        if (bands >= 2) {
          for (var i = 0; i < bands; i++) {
            final t0 = i / bands;
            final t1 = (i + 1) / bands;
            final color = Color.lerp(
              high,
              low,
              (i + 0.5) / bands,
            )!;
            colors.add(color);
            stops.add(t0);
            colors.add(color);
            stops.add((t1 - 0.001).clamp(0.0, 1.0));
          }
        } else {
          colors.addAll([high, low]);
          stops.addAll([0, 1]);
        }
        shader = Gradient.linear(
          center - Offset(dx, dy) * extent,
          center + Offset(dx, dy) * extent,
          colors,
          stops,
        );
      case LightShape.radial:
        final bands = lightBands.clamp(0, 4);
        if (bands >= 2) {
          final colors = <Color>[];
          final stops = <double>[];
          final transparent = high.withValues(alpha: 0);
          for (var i = 0; i < bands; i++) {
            final t0 = i / bands;
            final t1 = (i + 1) / bands;
            final color = Color.lerp(high, transparent, (i + 0.5) / bands)!;
            colors.add(color);
            stops.add(t0);
            colors.add(color);
            stops.add((t1 - 0.001).clamp(0.0, 1.0));
          }
          shader = Gradient.radial(
            rect.center,
            rect.longestSide * 0.65,
            colors,
            stops,
          );
        } else {
          shader = Gradient.radial(
            rect.center,
            rect.longestSide * 0.65,
            [high, high.withValues(alpha: 0)],
          );
        }
    }

    canvas.drawRect(
      rect,
      Paint()
        ..shader = shader
        ..blendMode = lightBlend.blendMode,
    );
  }

  // ---------------------------------------------------------------- 色矩阵

  List<double> _colorMatrix() {
    var matrix = _identity();
    if (saturation != 0) {
      matrix = _multiply(_saturationMatrix(1 + saturation), matrix);
    }
    if (hue != 0) {
      matrix = _multiply(_hueMatrix(hue), matrix);
    }
    if (contrast != 0) {
      matrix = _multiply(_contrastMatrix(1 + contrast * 0.8), matrix);
    }
    if (brightness != 0) {
      matrix = _multiply(_brightnessMatrix(brightness * 120), matrix);
    }
    return matrix;
  }

  static List<double> _identity() => const [
        1, 0, 0, 0, 0, //
        0, 1, 0, 0, 0, //
        0, 0, 1, 0, 0, //
        0, 0, 0, 1, 0, //
      ];

  /// 4x5 色矩阵相乘（a 在 b 之后应用）。
  static List<double> _multiply(List<double> a, List<double> b) {
    final out = List<double>.filled(20, 0);
    for (var row = 0; row < 4; row++) {
      for (var col = 0; col < 4; col++) {
        var sum = 0.0;
        for (var k = 0; k < 4; k++) {
          sum += a[row * 5 + k] * b[k * 5 + col];
        }
        out[row * 5 + col] = sum;
      }
      var offset = a[row * 5 + 4];
      for (var k = 0; k < 4; k++) {
        offset += a[row * 5 + k] * b[k * 5 + 4];
      }
      out[row * 5 + 4] = offset;
    }
    return out;
  }

  static List<double> _saturationMatrix(double s) {
    const lr = 0.2126;
    const lg = 0.7152;
    const lb = 0.0722;
    final inv = 1 - s;
    return [
      lr * inv + s, lg * inv, lb * inv, 0, 0, //
      lr * inv, lg * inv + s, lb * inv, 0, 0, //
      lr * inv, lg * inv, lb * inv + s, 0, 0, //
      0, 0, 0, 1, 0, //
    ];
  }

  static List<double> _hueMatrix(double degrees) {
    final a = degrees * math.pi / 180;
    final c = math.cos(a);
    final s = math.sin(a);
    return [
      0.213 + c * 0.787 - s * 0.213,
      0.715 - c * 0.715 - s * 0.715,
      0.072 - c * 0.072 + s * 0.928,
      0,
      0,
      0.213 - c * 0.213 + s * 0.143,
      0.715 + c * 0.285 + s * 0.140,
      0.072 - c * 0.072 - s * 0.283,
      0,
      0,
      0.213 - c * 0.213 - s * 0.787,
      0.715 - c * 0.715 + s * 0.715,
      0.072 + c * 0.928 + s * 0.072,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  static List<double> _contrastMatrix(double c) {
    final offset = 128 * (1 - c);
    return [
      c, 0, 0, 0, offset, //
      0, c, 0, 0, offset, //
      0, 0, c, 0, offset, //
      0, 0, 0, 1, 0, //
    ];
  }

  static List<double> _brightnessMatrix(double offset) => [
        1, 0, 0, 0, offset, //
        0, 1, 0, 0, offset, //
        0, 0, 1, 0, offset, //
        0, 0, 0, 1, 0, //
      ];
}
