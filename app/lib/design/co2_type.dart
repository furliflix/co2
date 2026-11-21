import 'package:flutter/widgets.dart';

import 'co2_colors.dart';

/// CO2 字阶。尺寸随主题微调：深色模式的浅字看起来更大，需要收回 2%。
abstract final class T {
  static double get _s => C.typeScale;
  static double get _t => C.trackingAdjust;

  static TextStyle get display => TextStyle(
        fontSize: 34 * _s,
        fontWeight: FontWeight.w600,
        height: 1.15,
        letterSpacing: -0.374 + _t,
        color: C.ink,
      );

  static TextStyle get title => TextStyle(
        fontSize: 21 * _s,
        fontWeight: FontWeight.w600,
        height: 1.19,
        letterSpacing: 0.231,
        color: C.ink,
      );

  static TextStyle get body => TextStyle(
        fontSize: 17 * _s,
        fontWeight: FontWeight.w400,
        height: 1.47,
        letterSpacing: -0.374 + _t,
        color: C.body,
      );

  static TextStyle get label => TextStyle(
        fontSize: 14 * _s,
        fontWeight: FontWeight.w600,
        height: 1.29,
        letterSpacing: -0.224 + _t,
        color: C.ink,
      );

  static TextStyle get caption => TextStyle(
        fontSize: 12 * _s,
        fontWeight: FontWeight.w400,
        height: 1.33,
        letterSpacing: -0.12,
        color: C.muted,
      );

  static TextStyle get micro => TextStyle(
        fontSize: 10 * _s,
        fontWeight: FontWeight.w400,
        height: 1.3,
        letterSpacing: -0.08,
        color: C.muted,
      );

  /// 数值专用：等宽数字，避免滑杆拖动时宽度跳动。
  static TextStyle get value => TextStyle(
        fontSize: 12 * _s,
        fontWeight: FontWeight.w600,
        height: 1.33,
        letterSpacing: -0.12,
        color: C.ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}
