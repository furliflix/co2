import 'dart:math' as math;
import 'dart:typed_data';

import 'package:co2/i18n/i18n.dart';

/// 一次性的图层滤镜。作用在栅格化后的像素上，结果写回成位图操作。
enum LayerFilterKind { motionBlur, sharpen, mosaic, chromatic, curves }

extension LayerFilterLabel on LayerFilterKind {
  String get label => switch (this) {
        LayerFilterKind.motionBlur => t('动感模糊'),
        LayerFilterKind.sharpen => t('锐化'),
        LayerFilterKind.mosaic => t('马赛克'),
        LayerFilterKind.chromatic => t('色散'),
        LayerFilterKind.curves => t('色彩曲线'),
      };

  String get hint => switch (this) {
        LayerFilterKind.motionBlur => t('沿一个方向拉出速度感'),
        LayerFilterKind.sharpen => t('强化边缘和细节'),
        LayerFilterKind.mosaic => t('按块取平均，做成像素块'),
        LayerFilterKind.chromatic => t('红蓝通道错位，做出镜头色边'),
        LayerFilterKind.curves => t('用 S 曲线 / 提亮 / 压暗调对比'),
      };
}

enum CurvePreset { sCurve, brighten, darken }

extension CurvePresetLabel on CurvePreset {
  String get label => switch (this) {
        CurvePreset.sCurve => t('S 曲线'),
        CurvePreset.brighten => t('提亮'),
        CurvePreset.darken => t('压暗'),
      };
}

/// 纯字节级实现：不依赖 image 包，避免一次几十 MB 的对象创建。
class LayerFilters {
  const LayerFilters._();

  static Uint8List apply(
    Uint8List src,
    int width,
    int height, {
    required LayerFilterKind kind,
    double amount = 0.5,
    double angle = 0,
    int block = 12,
    CurvePreset curve = CurvePreset.sCurve,
  }) {
    final out = Uint8List.fromList(src);
    switch (kind) {
      case LayerFilterKind.motionBlur:
        _motionBlur(src, out, width, height, amount, angle);
      case LayerFilterKind.sharpen:
        _sharpen(src, out, width, height, amount);
      case LayerFilterKind.mosaic:
        _mosaic(src, out, width, height, block);
      case LayerFilterKind.chromatic:
        _chromatic(src, out, width, height, amount);
      case LayerFilterKind.curves:
        _curves(src, out, width, height, curve);
    }
    return out;
  }

  /// 沿角度平均采样。长度由 amount 控制，采样数封顶 14，避免大图卡死。
  static void _motionBlur(
    Uint8List src,
    Uint8List out,
    int w,
    int h,
    double amount,
    double angle,
  ) {
    final length = 2 + (amount.clamp(0.0, 1.0) * 34);
    final taps = math.min(14, math.max(2, (length / 2).round()));
    final radians = angle * math.pi / 180;
    final dx = math.cos(radians) * length / (taps - 1);
    final dy = math.sin(radians) * length / (taps - 1);

    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        var r = 0;
        var g = 0;
        var b = 0;
        var a = 0;
        for (var i = 0; i < taps; i++) {
          final sx = (x + (i - (taps - 1) / 2) * dx).round().clamp(0, w - 1);
          final sy = (y + (i - (taps - 1) / 2) * dy).round().clamp(0, h - 1);
          final o = (sy * w + sx) * 4;
          r += src[o];
          g += src[o + 1];
          b += src[o + 2];
          a += src[o + 3];
        }
        final o = (y * w + x) * 4;
        out[o] = (r / taps).round();
        out[o + 1] = (g / taps).round();
        out[o + 2] = (b / taps).round();
        out[o + 3] = (a / taps).round();
      }
    }
  }

  /// 四邻域锐化：中心加强，上下左右做减法。
  static void _sharpen(
    Uint8List src,
    Uint8List out,
    int w,
    int h,
    double amount,
  ) {
    final k = amount.clamp(0.0, 1.0) * 1.4;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final o = (y * w + x) * 4;
        final up = (math.max(0, y - 1).toInt() * w + x) * 4;
        final down = (math.min(h - 1, y + 1).toInt() * w + x) * 4;
        final left = (y * w + math.max(0, x - 1).toInt()) * 4;
        final right = (y * w + math.min(w - 1, x + 1).toInt()) * 4;
        for (var c = 0; c < 3; c++) {
          final value = src[o + c] * (1 + 4 * k) -
              (src[up + c] + src[down + c] + src[left + c] + src[right + c]) *
                  k;
          out[o + c] = value.round().clamp(0, 255).toInt();
        }
        out[o + 3] = src[o + 3];
      }
    }
  }

  static void _mosaic(
    Uint8List src,
    Uint8List out,
    int w,
    int h,
    int block,
  ) {
    final b = block.clamp(2, 64);
    for (var by = 0; by < h; by += b) {
      final yEnd = math.min(h, by + b);
      for (var bx = 0; bx < w; bx += b) {
        final xEnd = math.min(w, bx + b);
        var r = 0;
        var g = 0;
        var bl = 0;
        var a = 0;
        var count = 0;
        for (var y = by; y < yEnd; y++) {
          for (var x = bx; x < xEnd; x++) {
            final o = (y * w + x) * 4;
            r += src[o];
            g += src[o + 1];
            bl += src[o + 2];
            a += src[o + 3];
            count++;
          }
        }
        final rr = (r / count).round();
        final gg = (g / count).round();
        final bb = (bl / count).round();
        final aa = (a / count).round();
        for (var y = by; y < yEnd; y++) {
          for (var x = bx; x < xEnd; x++) {
            final o = (y * w + x) * 4;
            out[o] = rr;
            out[o + 1] = gg;
            out[o + 2] = bb;
            out[o + 3] = aa;
          }
        }
      }
    }
  }

  /// 红通道往左、蓝通道往右错开，绿通道不动。
  static void _chromatic(
    Uint8List src,
    Uint8List out,
    int w,
    int h,
    double amount,
  ) {
    final shift = (amount.clamp(0.0, 1.0) * 24).round();
    if (shift == 0) return;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final o = (y * w + x) * 4;
        final r = (y * w + math.max(0, x - shift).toInt()) * 4;
        final b = (y * w + math.min(w - 1, x + shift).toInt()) * 4;
        out[o] = src[r];
        out[o + 1] = src[o + 1];
        out[o + 2] = src[b + 2];
      }
    }
  }

  static Uint8List curveLut(CurvePreset preset) {
    final lut = Uint8List(256);
    for (var i = 0; i < 256; i++) {
      final t = i / 255;
      final double mapped;
      switch (preset) {
        case CurvePreset.sCurve:
          mapped = t * t * (3 - 2 * t);
        case CurvePreset.brighten:
          mapped = 1 - (1 - t) * (1 - t);
        case CurvePreset.darken:
          mapped = t * t;
      }
      lut[i] = (mapped * 255).round().clamp(0, 255);
    }
    return lut;
  }

  static void _curves(
    Uint8List src,
    Uint8List out,
    int w,
    int h,
    CurvePreset preset,
  ) {
    final lut = curveLut(preset);
    for (var i = 0; i < w * h; i++) {
      final o = i * 4;
      out[o] = lut[src[o]];
      out[o + 1] = lut[src[o + 1]];
      out[o + 2] = lut[src[o + 2]];
      out[o + 3] = src[o + 3];
    }
  }
}


/// 供 compute/isolate 调用的入口：只传基础类型和字节。
Uint8List runLayerFilterJob(Map<String, Object?> job) {
  return LayerFilters.apply(
    job['bytes'] as Uint8List,
    job['w'] as int,
    job['h'] as int,
    kind: LayerFilterKind.values.byName(job['kind'] as String),
    amount: (job['amount'] as num?)?.toDouble() ?? 0.5,
    angle: (job['angle'] as num?)?.toDouble() ?? 0,
    block: (job['block'] as num?)?.toInt() ?? 12,
    curve: CurvePreset.values.byName(job['curve'] as String? ?? 'sCurve'),
  );
}
