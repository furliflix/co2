import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:co2/i18n/i18n.dart';

/// 液化的四种局部形变。
enum LiquifyMode { push, twirl, expand, contract, ripple }

extension LiquifyModeLabel on LiquifyMode {
  String get label => switch (this) {
        LiquifyMode.push => t('推挤'),
        LiquifyMode.twirl => t('旋转'),
        LiquifyMode.expand => t('膨胀'),
        LiquifyMode.contract => t('收缩'),
        LiquifyMode.ripple => t('扭曲'),
      };
}

/// 对 RGBA 像素缓冲做局部形变。
///
/// 只处理圆心半径内的方形区域，读取前先把这块区域拷一份，避免边采样边写回
/// 产生拖影式的自反馈。画面其余部分完全不动。
class LiquifyWarp {
  const LiquifyWarp._();

  static void apply(
    Uint8List pixels,
    int width,
    int height, {
    required Offset center,
    required double radius,
    required double strength,
    required LiquifyMode mode,
    required Offset delta,
  }) {
    final r = radius.clamp(1.0, 800.0);
    final s = strength.clamp(0.0, 1.0);
    if (mode == LiquifyMode.push && delta.distance < 0.01) return;

    final left = math.max(0, (center.dx - r).floor());
    final top = math.max(0, (center.dy - r).floor());
    final right = math.min(width - 1, (center.dx + r).ceil());
    final bottom = math.min(height - 1, (center.dy + r).ceil());
    if (right < left || bottom < top) return;

    final rw = right - left + 1;
    final rh = bottom - top + 1;
    final source = Uint8List(rw * rh * 4);
    for (var y = 0; y < rh; y++) {
      final row = ((top + y) * width + left) * 4;
      source.setRange(y * rw * 4, (y + 1) * rw * 4, pixels, row);
    }

    final twist = s * 0.9;
    final scale = 1 - 0.55 * s;

    for (var y = top; y <= bottom; y++) {
      for (var x = left; x <= right; x++) {
        final dx = x - center.dx;
        final dy = y - center.dy;
        final dist = math.sqrt(dx * dx + dy * dy);
        if (dist > r) continue;
        final t = 1 - dist / r;
        final falloff = t * t * (3 - 2 * t);

        double sx;
        double sy;
        switch (mode) {
          case LiquifyMode.push:
            sx = x - delta.dx * falloff;
            sy = y - delta.dy * falloff;
          case LiquifyMode.twirl:
            final angle = twist * falloff;
            final cosA = math.cos(angle);
            final sinA = math.sin(angle);
            sx = center.dx + dx * cosA - dy * sinA;
            sy = center.dy + dx * sinA + dy * cosA;
          case LiquifyMode.expand:
            final k = 1 - (1 - scale) * falloff;
            sx = center.dx + dx * k;
            sy = center.dy + dy * k;
          case LiquifyMode.contract:
            final k = 1 + (1 - scale) * falloff;
            sx = center.dx + dx * k;
            sy = center.dy + dy * k;
          case LiquifyMode.ripple:
            // 低频、低振幅的长波：旧版 0.09 的频率在缩小显示时像锯齿方块。
            final amp = (radius * 0.08 * s + 2) * falloff;
            sx = x + math.sin(y * 0.018 + x * 0.004) * amp;
            sy = y + math.cos(x * 0.018 - y * 0.004) * amp;
        }

        _sample(
          source,
          rw,
          rh,
          left,
          top,
          sx,
          sy,
          pixels,
          (y * width + x) * 4,
        );
      }
    }
  }

  /// 双线性采样并写回目标像素。采样坐标转成区域局部坐标后夹在边界内。
  static void _sample(
    Uint8List source,
    int rw,
    int rh,
    int left,
    int top,
    double sx,
    double sy,
    Uint8List out,
    int offset,
  ) {
    final lx = (sx - left).clamp(0.0, rw - 1.0);
    final ly = (sy - top).clamp(0.0, rh - 1.0);
    final x0 = lx.floor();
    final y0 = ly.floor();
    final x1 = math.min(x0 + 1, rw - 1);
    final y1 = math.min(y0 + 1, rh - 1);
    final fx = lx - x0;
    final fy = ly - y0;

    for (var c = 0; c < 4; c++) {
      final p00 = source[(y0 * rw + x0) * 4 + c];
      final p10 = source[(y0 * rw + x1) * 4 + c];
      final p01 = source[(y1 * rw + x0) * 4 + c];
      final p11 = source[(y1 * rw + x1) * 4 + c];
      final topV = p00 + (p10 - p00) * fx;
      final bottomV = p01 + (p11 - p01) * fx;
      out[offset + c] = (topV + (bottomV - topV) * fy).round().clamp(0, 255);
    }
  }
}
