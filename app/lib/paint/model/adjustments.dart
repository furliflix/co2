import 'dart:math' as math;
import 'dart:typed_data';

import 'package:co2/i18n/i18n.dart';

/// 图层级专业调色。和滤镜一样作用在栅格化后的像素上，结果写回位图操作。
enum AdjustmentKind {
  levels,
  vibrance,
  colorBalance,
  gradientMap,
  posterize,
  threshold,
}

extension AdjustmentKindInfo on AdjustmentKind {
  String get label => switch (this) {
        AdjustmentKind.levels => t('色阶'),
        AdjustmentKind.vibrance => t('自然饱和度'),
        AdjustmentKind.colorBalance => t('色彩平衡'),
        AdjustmentKind.gradientMap => t('渐变映射'),
        AdjustmentKind.posterize => t('色调分离'),
        AdjustmentKind.threshold => t('阈值'),
      };

  String get hint => switch (this) {
        AdjustmentKind.levels => t('黑场、白场和中间调，带直方图'),
        AdjustmentKind.vibrance => t('优先提亮低饱和颜色，保护肤色'),
        AdjustmentKind.colorBalance => t('分别调整阴影、中间调和高光的冷暖'),
        AdjustmentKind.gradientMap => t('按明暗把画面映射到两种颜色'),
        AdjustmentKind.posterize => t('把连续色阶压成有限的几档'),
        AdjustmentKind.threshold => t('按亮度切成纯黑和纯白'),
      };
}

/// 一次调色的参数。所有滑块都归一化到 -1..1，色阶是 0..255。
class AdjustmentParams {
  const AdjustmentParams({
    this.kind = AdjustmentKind.levels,
    this.levelsChannel = 0,
    this.black = const [0, 0, 0, 0],
    this.white = const [255, 255, 255, 255],
    this.gamma = const [1, 1, 1, 1],
    this.vibrance = 0,
    this.shadows = const [0, 0, 0],
    this.midtones = const [0, 0, 0],
    this.highlights = const [0, 0, 0],
    this.preserveLuminosity = true,
    this.gradientShadow = 0xFF000000,
    this.gradientHighlight = 0xFFFFFFFF,
    this.posterize = 6,
    this.threshold = 128,
  });

  final AdjustmentKind kind;

  /// 0 是 RGB 总通道，1/2/3 是 R/G/B。
  final int levelsChannel;
  final List<double> black;
  final List<double> white;
  final List<double> gamma;

  final double vibrance;

  final List<double> shadows;
  final List<double> midtones;
  final List<double> highlights;
  final bool preserveLuminosity;

  final int gradientShadow;
  final int gradientHighlight;

  final int posterize;
  final int threshold;

  Map<String, Object?> toJob() => {
        'kind': kind.name,
        'black': black,
        'white': white,
        'gamma': gamma,
        'vibrance': vibrance,
        'shadows': shadows,
        'midtones': midtones,
        'highlights': highlights,
        'preserve': preserveLuminosity,
        'gShadow': gradientShadow,
        'gHigh': gradientHighlight,
        'posterize': posterize,
        'threshold': threshold,
      };
}

/// 纯字节级实现，不依赖 image 包，可直接放进 isolate。
class Adjustments {
  const Adjustments._();

  static Uint8List apply(
    Uint8List src,
    int width,
    int height,
    AdjustmentParams params,
  ) {
    switch (params.kind) {
      case AdjustmentKind.levels:
        return _levels(src, width, height, params);
      case AdjustmentKind.vibrance:
        return _vibrance(src, width, height, params.vibrance);
      case AdjustmentKind.colorBalance:
        return _colorBalance(src, width, height, params);
      case AdjustmentKind.gradientMap:
        return _gradientMap(src, width, height, params);
      case AdjustmentKind.posterize:
        return _posterize(src, width, height, params.posterize);
      case AdjustmentKind.threshold:
        return _threshold(src, width, height, params.threshold);
    }
  }

  static Uint8List _levels(
    Uint8List src,
    int w,
    int h,
    AdjustmentParams p,
  ) {
    final luts = List<Uint8List>.generate(4, (channel) {
      final black = p.black[channel].clamp(0.0, 254.0);
      final white = p.white[channel].clamp(black + 1, 255.0);
      final gamma = p.gamma[channel].clamp(0.05, 10.0);
      final lut = Uint8List(256);
      final span = white - black;
      for (var i = 0; i < 256; i++) {
        var t = (i - black) / span;
        t = t.clamp(0.0, 1.0);
        if ((gamma - 1).abs() > 1e-4) {
          t = math.pow(t, 1 / gamma).toDouble();
        }
        lut[i] = (t * 255).round().clamp(0, 255);
      }
      return lut;
    });

    final out = Uint8List.fromList(src);
    final master = luts[0];
    final red = luts[1];
    final green = luts[2];
    final blue = luts[3];
    for (var i = 0; i < w * h; i++) {
      final o = i * 4;
      out[o] = master[red[src[o]]];
      out[o + 1] = master[green[src[o + 1]]];
      out[o + 2] = master[blue[src[o + 2]]];
      out[o + 3] = src[o + 3];
    }
    return out;
  }

  static Uint8List _vibrance(Uint8List src, int w, int h, double amount) {
    if (amount.abs() < 1e-4) return Uint8List.fromList(src);
    final out = Uint8List.fromList(src);
    final v = amount.clamp(-1.0, 1.0);
    for (var i = 0; i < w * h; i++) {
      final o = i * 4;
      if (src[o + 3] == 0) continue;
      final rgb = _vibrancePixel(
        src[o] / 255.0,
        src[o + 1] / 255.0,
        src[o + 2] / 255.0,
        v,
      );
      out[o] = (rgb[0] * 255).round().clamp(0, 255);
      out[o + 1] = (rgb[1] * 255).round().clamp(0, 255);
      out[o + 2] = (rgb[2] * 255).round().clamp(0, 255);
    }
    return out;
  }

  /// Photocraft 的自然饱和度：低饱和颜色提得更多，红/肤色被阻尼。
  static List<double> _vibrancePixel(
    double r,
    double g,
    double b,
    double v,
  ) {
    final max = math.max(r, math.max(g, b));
    final min = math.min(r, math.min(g, b));
    if (max <= 0 || max - min <= 1e-9) return [r, g, b];
    final t = 1 - min / max;
    final shape = t * (1 - t) * (2 - t + t * t) * max * math.max(0.0, 1 - max);

    double t2;
    double v2;
    if (v < 0) {
      final a = -v;
      t2 = t * (1 - a / 4) * (1 - a + a * t * (1 + t) / 2);
      v2 = max - a * shape;
    } else {
      final wSkin = _skinWeight(_hsvHue(r, g, b, max, min));
      final a = v * (1 - wSkin) + 0.64 * math.pow(v, 1.6) * wSkin;
      final boost = (0.5001 * a + 0.0887 * a * a) *
          math.pow(t, 0.4374) *
          math.pow(1 - t, 0.7573) *
          math.exp(
            (-0.8113 + 0.5154 * a + 2.8026 * (1 - t)) *
                math.max(0.0, 1 - max),
          );
      t2 = math.min(1.0, t * (1 + boost));
      v2 = max + v / 4 * shape;
    }
    final m2 = (v2 * (1 - t2)).clamp(0.0, 1.0);
    final hi = v2.clamp(0.0, 1.0);
    final k = (hi - m2) / (max - min);
    return [
      (m2 + (r - min) * k).clamp(0.0, 1.0),
      (m2 + (g - min) * k).clamp(0.0, 1.0),
      (m2 + (b - min) * k).clamp(0.0, 1.0),
    ];
  }

  static double _skinWeight(double hue) {
    if (hue <= 30) return 1;
    if (hue < 45) return (45 - hue) / 15;
    if (hue < 300) return 0;
    return (hue - 300) / 60;
  }

  static double _hsvHue(double r, double g, double b, double max, double min) {
    final d = max - min;
    if (d <= 0) return 0;
    final double hue;
    if (max == r) {
      hue = ((g - b) / d) % 6;
    } else if (max == g) {
      hue = (b - r) / d + 2;
    } else {
      hue = (r - g) / d + 4;
    }
    return hue * 60;
  }

  static Uint8List _colorBalance(
    Uint8List src,
    int w,
    int h,
    AdjustmentParams p,
  ) {
    final out = Uint8List.fromList(src);
    final shadows = p.shadows;
    final mids = p.midtones;
    final highs = p.highlights;
    for (var i = 0; i < w * h; i++) {
      final o = i * 4;
      if (src[o + 3] == 0) continue;
      final r = src[o] / 255.0;
      final g = src[o + 1] / 255.0;
      final b = src[o + 2] / 255.0;
      final luma = 0.299 * r + 0.587 * g + 0.114 * b;
      final ws = math.pow(1 - luma, 2).toDouble();
      final wh = math.pow(luma, 2).toDouble();
      final wm = (1 - ws - wh).clamp(0.0, 1.0);
      final channels = [r, g, b];
      for (var c = 0; c < 3; c++) {
        final shift = shadows[c] * ws + mids[c] * wm + highs[c] * wh;
        channels[c] = (channels[c] + shift * 0.5).clamp(0.0, 1.0);
      }
      if (p.preserveLuminosity) {
        final after =
            0.299 * channels[0] + 0.587 * channels[1] + 0.114 * channels[2];
        if (after > 1e-4) {
          final scale = (luma / after).clamp(0.0, 4.0);
          for (var c = 0; c < 3; c++) {
            channels[c] = (channels[c] * scale).clamp(0.0, 1.0);
          }
        }
      }
      out[o] = (channels[0] * 255).round().clamp(0, 255);
      out[o + 1] = (channels[1] * 255).round().clamp(0, 255);
      out[o + 2] = (channels[2] * 255).round().clamp(0, 255);
    }
    return out;
  }

  static Uint8List _gradientMap(
    Uint8List src,
    int w,
    int h,
    AdjustmentParams p,
  ) {
    final out = Uint8List.fromList(src);
    final shadow = p.gradientShadow;
    final high = p.gradientHighlight;
    final sr = (shadow >> 16) & 0xFF;
    final sg = (shadow >> 8) & 0xFF;
    final sb = shadow & 0xFF;
    final hr = (high >> 16) & 0xFF;
    final hg = (high >> 8) & 0xFF;
    final hb = high & 0xFF;
    for (var i = 0; i < w * h; i++) {
      final o = i * 4;
      if (src[o + 3] == 0) continue;
      final t = (0.299 * src[o] + 0.587 * src[o + 1] + 0.114 * src[o + 2]) /
          255.0;
      out[o] = (sr + (hr - sr) * t).round();
      out[o + 1] = (sg + (hg - sg) * t).round();
      out[o + 2] = (sb + (hb - sb) * t).round();
    }
    return out;
  }

  static Uint8List _posterize(
    Uint8List src,
    int w,
    int h,
    int levels,
  ) {
    final steps = levels.clamp(2, 64) - 1;
    final lut = Uint8List(256);
    for (var i = 0; i < 256; i++) {
      lut[i] = ((i / 255 * steps).round() / steps * 255).round();
    }
    final out = Uint8List.fromList(src);
    for (var i = 0; i < w * h; i++) {
      final o = i * 4;
      out[o] = lut[src[o]];
      out[o + 1] = lut[src[o + 1]];
      out[o + 2] = lut[src[o + 2]];
    }
    return out;
  }

  static Uint8List _threshold(
    Uint8List src,
    int w,
    int h,
    int threshold,
  ) {
    final out = Uint8List.fromList(src);
    for (var i = 0; i < w * h; i++) {
      final o = i * 4;
      final luma =
          0.299 * src[o] + 0.587 * src[o + 1] + 0.114 * src[o + 2];
      final value = luma >= threshold ? 255 : 0;
      out[o] = value;
      out[o + 1] = value;
      out[o + 2] = value;
    }
    return out;
  }

  /// 返回 R/G/B 三段各 256 个桶的直方图，透明像素不计。
  static List<int> histogram(Uint8List src, int pixels) {
    final result = List<int>.filled(768, 0);
    for (var i = 0; i < pixels; i++) {
      final o = i * 4;
      if (src[o + 3] == 0) continue;
      result[src[o]]++;
      result[256 + src[o + 1]]++;
      result[512 + src[o + 2]]++;
    }
    return result;
  }
}

/// 供 compute/isolate 调用的入口。
Uint8List runAdjustmentJob(Map<String, Object?> job) {
  final params = AdjustmentParams(
    kind: AdjustmentKind.values.byName(job['kind'] as String),
    black: (job['black'] as List).cast<num>().map((v) => v.toDouble()).toList(),
    white: (job['white'] as List).cast<num>().map((v) => v.toDouble()).toList(),
    gamma: (job['gamma'] as List).cast<num>().map((v) => v.toDouble()).toList(),
    vibrance: (job['vibrance'] as num).toDouble(),
    shadows:
        (job['shadows'] as List).cast<num>().map((v) => v.toDouble()).toList(),
    midtones:
        (job['midtones'] as List).cast<num>().map((v) => v.toDouble()).toList(),
    highlights: (job['highlights'] as List)
        .cast<num>()
        .map((v) => v.toDouble())
        .toList(),
    preserveLuminosity: job['preserve'] as bool? ?? true,
    gradientShadow: job['gShadow'] as int? ?? 0xFF000000,
    gradientHighlight: job['gHigh'] as int? ?? 0xFFFFFFFF,
    posterize: job['posterize'] as int? ?? 6,
    threshold: job['threshold'] as int? ?? 128,
  );
  return Adjustments.apply(
    job['bytes'] as Uint8List,
    job['w'] as int,
    job['h'] as int,
    params,
  );
}
