import 'package:flutter/widgets.dart';

import 'co2_colors.dart';

/// CO2 度量：圆角、间距、控件尺寸、阴影。
abstract final class M {
  // 间距
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double section = 48;

  // 圆角
  static const double rXs = 5;
  static const double rSm = 8;
  static const double rMd = 11;
  static const double rLg = 18;
  static const double rPill = 999;

  // 结构
  static const double topBar = 52;
  static const double toolBar = 64;
  static const double minTouch = 44;
  static const double panelGap = 8;

  /// 浮层阴影：只给真正浮在画布之上的元素。
  /// 浅色底上的阴影要淡得多，否则白卡片会显脏。
  static List<BoxShadow> get floatShadow => C.variant == Co2Variant.dark
      ? const [
          BoxShadow(color: Color(0x59000000), blurRadius: 24, offset: Offset(0, 8)),
        ]
      : const [
          BoxShadow(color: Color(0x1F000000), blurRadius: 20, offset: Offset(0, 6)),
        ];

  static List<BoxShadow> get sheetShadow => C.variant == Co2Variant.dark
      ? const [
          BoxShadow(color: Color(0x40000000), blurRadius: 32, offset: Offset(0, -4)),
        ]
      : const [
          BoxShadow(color: Color(0x14000000), blurRadius: 28, offset: Offset(0, -4)),
        ];
}
