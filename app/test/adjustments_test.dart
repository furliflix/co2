import 'dart:typed_data';

import 'package:co2/paint/model/adjustments.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _pixels(List<List<int>> rgba) {
  final out = Uint8List(rgba.length * 4);
  for (var i = 0; i < rgba.length; i++) {
    for (var c = 0; c < 4; c++) {
      out[i * 4 + c] = rgba[i][c];
    }
  }
  return out;
}

void main() {
  test('色阶拉黑白场和中间调', () {
    final out = Adjustments.apply(
      _pixels([
        [10, 10, 10, 255],
        [128, 128, 128, 255],
        [245, 245, 245, 255],
      ]),
      3,
      1,
      const AdjustmentParams(
        kind: AdjustmentKind.levels,
        black: [20, 0, 0, 0],
        white: [240, 255, 255, 255],
      ),
    );
    expect(out[0], 0);
    expect(out[4], closeTo(125, 2));
    expect(out[8], 255);
  });

  test('色阶 gamma 提亮中间调', () {
    final out = Adjustments.apply(
      _pixels([
        [128, 128, 128, 255],
      ]),
      1,
      1,
      const AdjustmentParams(
        kind: AdjustmentKind.levels,
        gamma: [2, 1, 1, 1],
      ),
    );
    expect(out[0], greaterThan(160));
  });

  test('自然饱和度提高低饱和颜色，肤色被阻尼', () {
    final muted = Adjustments.apply(
      _pixels([
        [120, 100, 90, 255],
      ]),
      1,
      1,
      const AdjustmentParams(
        kind: AdjustmentKind.vibrance,
        vibrance: 0.8,
      ),
    );
    final before = 120 - 90;
    final after = muted[0] - muted[2];
    expect(after, greaterThan(before));

    final skin = Adjustments.apply(
      _pixels([
        [220, 170, 150, 255],
      ]),
      1,
      1,
      const AdjustmentParams(
        kind: AdjustmentKind.vibrance,
        vibrance: 0.8,
      ),
    );
    final skinAfter = skin[0] - skin[2];
    // 肤色本身更饱和，绝对变化接近，但相对提升应更小。
    expect(skinAfter / 70, lessThan(after / before));
  });

  test('色彩平衡偏暖并保护亮度', () {
    final out = Adjustments.apply(
      _pixels([
        [128, 128, 128, 255],
      ]),
      1,
      1,
      const AdjustmentParams(
        kind: AdjustmentKind.colorBalance,
        midtones: [1, 0, -1],
      ),
    );
    expect(out[0], greaterThan(130));
    expect(out[2], lessThan(126));
    final luma = 0.299 * out[0] + 0.587 * out[1] + 0.114 * out[2];
    expect(luma, closeTo(128, 6));
  });

  test('渐变映射按明暗替换颜色', () {
    final out = Adjustments.apply(
      _pixels([
        [0, 0, 0, 255],
        [255, 255, 255, 255],
      ]),
      2,
      1,
      const AdjustmentParams(
        kind: AdjustmentKind.gradientMap,
        gradientShadow: 0xFF102040,
        gradientHighlight: 0xFFF0D0A0,
      ),
    );
    expect(out[0], 0x10);
    expect(out[1], 0x20);
    expect(out[2], 0x40);
    expect(out[4], 0xF0);
    expect(out[5], 0xD0);
    expect(out[6], 0xA0);
  });

  test('色调分离限制色阶数量', () {
    final out = Adjustments.apply(
      _pixels([
        [60, 60, 60, 255],
        [200, 200, 200, 255],
      ]),
      2,
      1,
      const AdjustmentParams(
        kind: AdjustmentKind.posterize,
        posterize: 3,
      ),
    );
    expect(out[0], 0);
    expect(out[4], 255);
  });

  test('阈值切成纯黑纯白', () {
    final out = Adjustments.apply(
      _pixels([
        [100, 100, 100, 255],
        [160, 160, 160, 255],
      ]),
      2,
      1,
      const AdjustmentParams(
        kind: AdjustmentKind.threshold,
        threshold: 128,
      ),
    );
    expect(out[0], 0);
    expect(out[4], 255);
  });

  test('直方图统计各通道并跳过透明像素', () {
    final hist = Adjustments.histogram(
      _pixels([
        [10, 20, 30, 255],
        [10, 250, 0, 255],
        [99, 99, 99, 0],
      ]),
      3,
    );
    expect(hist[10], 2);
    expect(hist[256 + 20], 1);
    expect(hist[256 + 250], 1);
    expect(hist[512 + 30], 1);
  });
}
