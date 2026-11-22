import 'dart:ui';

import 'package:co2/paint/model/cmyk.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('纯红转 CMYK 再转回来', () {
    final cmyk = Cmyk.fromColor(const Color(0xFFFF0000));
    expect(cmyk.c, closeTo(0, 0.001));
    expect(cmyk.m, closeTo(1, 0.001));
    expect(cmyk.y, closeTo(1, 0.001));
    expect(cmyk.k, closeTo(0, 0.001));
    final back = cmyk.toColor();
    expect(back.toARGB32() & 0xFFFFFF, 0xFF0000);
  });

  test('灰色只落在 K 上', () {
    final cmyk = Cmyk.fromColor(const Color(0xFF808080));
    expect(cmyk.c, closeTo(0, 0.001));
    expect(cmyk.m, closeTo(0, 0.001));
    expect(cmyk.y, closeTo(0, 0.001));
    expect(cmyk.k, closeTo(1 - 128 / 255, 0.01));
    final back = cmyk.toColor();
    final r = back.r * 255;
    expect(r, closeTo(128, 1));
  });

  test('单通道编辑保留其它分量', () {
    const base = Cmyk(0.1, 0.2, 0.3, 0.4);
    final next = base.copyWithChannel(1, 0.9);
    expect(next.c, 0.1);
    expect(next.m, 0.9);
    expect(next.y, 0.3);
    expect(next.k, 0.4);
  });
}
