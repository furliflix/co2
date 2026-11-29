import 'package:flutter/widgets.dart';


/// CO2 度量：圆角、间距、控件尺寸、阴影。
abstract final class M {
  // 间距
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double section = 64;

  // 圆角
  static const double rXs = 1;
  static const double rSm = 2;
  static const double rMd = 2;
  static const double rLg = 2;
  static const double rPill = 2;

  // 结构
  static const double topBar = 56;
  static const double toolBar = 64;
  static const double minTouch = 44;
  static const double panelGap = 8;

  /// 浮层阴影：只给真正浮在画布之上的元素。
  /// 浅色底上的阴影要淡得多，否则白卡片会显脏。
  static const List<BoxShadow> floatShadow = [];
  static const List<BoxShadow> sheetShadow = [];
}
