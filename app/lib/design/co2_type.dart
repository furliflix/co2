import 'package:flutter/widgets.dart';

import 'co2_colors.dart';

/// CO2 字阶。尺寸随主题微调：深色模式的浅字看起来更大，需要收回 2%。
abstract final class T {
  static TextStyle get display => TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: 0,
        color: C.ink,
      );

  static TextStyle get title => TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: 0,
        color: C.ink,
      );

  static TextStyle get body => TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.5,
        letterSpacing: 0,
        color: C.body,
      );

  static TextStyle get label => TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.5,
        letterSpacing: 0,
        color: C.ink,
      );

  static TextStyle get caption => TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.25,
        letterSpacing: 0,
        color: C.muted,
      );

  static TextStyle get micro => TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        height: 1.5,
        letterSpacing: 0,
        color: C.muted,
      );

  static TextStyle get button => TextStyle(
        fontSize: 14.4,
        fontWeight: FontWeight.w700,
        height: 1.0,
        letterSpacing: 0.144,
        color: C.ink,
      );

  /// 数值专用：等宽数字，避免滑杆拖动时宽度跳动。
  static TextStyle get value => TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: 0,
        color: C.ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}
