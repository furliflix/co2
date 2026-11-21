import 'dart:ui';

import 'package:co2/paint/model/color_input.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('十六进制各种写法', () {
    expect(parseColorInput('#FF0000'), const Color(0xFFFF0000));
    expect(parseColorInput('ff0000'), const Color(0xFFFF0000));
    expect(parseColorInput('0xFF0000'), const Color(0xFFFF0000));
    expect(parseColorInput('#f00'), const Color(0xFFFF0000));
    expect(parseColorInput('  #1d1d1f  '), const Color(0xFF1D1D1F));
  });

  test('潘通色号的几种写法', () {
    final red = parseColorInput('185C');
    expect(red, isNotNull);
    expect(red!.toARGB32() & 0xFFFFFF, 0xE4002B);

    expect(parseColorInput('PANTONE 185 C'), red);
    expect(parseColorInput('185 c'), red);
    expect(parseColorInput('Cool Gray 11 C'), isNotNull);
    expect(parseColorInput('coolgray11c'), isNotNull);
  });

  test('无法识别的输入返回 null', () {
    expect(parseColorInput(''), isNull);
    expect(parseColorInput('不是颜色'), isNull);
    expect(parseColorInput('99999'), isNull);
  });
}
