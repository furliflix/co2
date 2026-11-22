import 'package:flutter/widgets.dart';

import '../i18n/i18n.dart';
import 'co2_colors.dart';

/// CO2 字阶。尺寸随主题微调：深色模式的浅字看起来更大，需要收回 2%。
abstract final class T {
  static double get _s => C.typeScale * I18n.typeScale;
  static double get _t => C.trackingAdjust;

  /// 字距：拉丁文保留紧凑负字距，CJK 归零。
  static double _track(double latinValue) => I18n.track(latinValue) + _t;

  static TextStyle get display => TextStyle(
        fontSize: 34 * _s,
        fontWeight: FontWeight.w600,
        height: 1.15,
        letterSpacing: _track(-0.374),
        color: C.ink,
      );

  static TextStyle get title => TextStyle(
        fontSize: 21 * _s,
        fontWeight: FontWeight.w600,
        height: 1.19,
        letterSpacing: _track(0.231),
        color: C.ink,
      );

  static TextStyle get body => TextStyle(
        fontSize: 17 * _s,
        fontWeight: FontWeight.w400,
        height: 1.47,
        letterSpacing: _track(-0.374),
        color: C.body,
      );

  static TextStyle get label => TextStyle(
        fontSize: 14 * _s,
        fontWeight: FontWeight.w600,
        height: 1.29,
        letterSpacing: _track(-0.224),
        color: C.ink,
      );

  static TextStyle get caption => TextStyle(
        fontSize: 12 * _s,
        fontWeight: FontWeight.w400,
        height: 1.33,
        letterSpacing: _track(-0.12),
        color: C.muted,
      );

  static TextStyle get micro => TextStyle(
        fontSize: 10 * _s,
        fontWeight: FontWeight.w400,
        height: 1.3,
        letterSpacing: _track(-0.08),
        color: C.muted,
      );

  /// 数值专用：等宽数字，避免滑杆拖动时宽度跳动。
  static TextStyle get value => TextStyle(
        fontSize: 12 * _s,
        fontWeight: FontWeight.w600,
        height: 1.33,
        letterSpacing: _track(-0.12),
        color: C.ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}
