

import 'package:flutter/widgets.dart';

import 'co2_colors.dart';

/// CO2 字阶：只保留 6 档。数值与 DESIGN-CO2.md 的 typography 段对应。
abstract final class T {
  static const display = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w600,
    height: 1.15,
    letterSpacing: -0.374,
    color: C.ink,
  );

  static const title = TextStyle(
    fontSize: 21,
    fontWeight: FontWeight.w600,
    height: 1.19,
    letterSpacing: 0.231,
    color: C.ink,
  );

  static const body = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w400,
    height: 1.47,
    letterSpacing: -0.374,
    color: C.body,
  );

  static const label = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.29,
    letterSpacing: -0.224,
    color: C.ink,
  );

  static const caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.33,
    letterSpacing: -0.12,
    color: C.muted,
  );

  static const micro = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w400,
    height: 1.3,
    letterSpacing: -0.08,
    color: C.muted,
  );

  /// 数值专用：等宽数字，避免滑杆拖动时宽度跳动。
  static const value = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.33,
    letterSpacing: -0.12,
    color: C.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
