import 'dart:ui';

enum Co2Variant { light, dark }

/// 一套完整的工作区配色。
class Co2Palette {
  const Co2Palette({
    required this.ground,
    required this.panel,
    required this.raised,
    required this.pressed,
    required this.field,
    required this.ink,
    required this.body,
    required this.muted,
    required this.disabled,
    required this.accent,
    required this.accentPressed,
    required this.hairline,
    required this.hairlineSoft,
    required this.danger,
    required this.paper,
    required this.checkerA,
    required this.checkerB,
    required this.scrim,
  });

  final Color ground;
  final Color panel;
  final Color raised;
  final Color pressed;
  final Color field;
  final Color ink;
  final Color body;
  final Color muted;
  final Color disabled;
  final Color accent;
  final Color accentPressed;
  final Color hairline;
  final Color hairlineSoft;
  final Color danger;
  final Color paper;
  final Color checkerA;
  final Color checkerB;
  final Color scrim;
}

const _dark = Co2Palette(
  ground: Color(0xFF121214),
  panel: Color(0xFF1C1C1E),
  raised: Color(0xFF272729),
  pressed: Color(0xFF2A2A2C),
  field: Color(0xFF3A3A3C),
  ink: Color(0xFFF5F5F7),
  body: Color(0xFFE8E8ED),
  muted: Color(0xFFA1A1A6),
  disabled: Color(0xFF6E6E73),
  accent: Color(0xFF2997FF),
  accentPressed: Color(0xFF0071E3),
  hairline: Color(0xFF3A3A3C),
  hairlineSoft: Color(0xFF2C2C2E),
  danger: Color(0xFFFF453A),
  paper: Color(0xFFFFFFFF),
  checkerA: Color(0xFF2C2C2E),
  checkerB: Color(0xFF232325),
  scrim: Color(0x8A000000),
);

/// 浅色沿用原文档的浅色体系：白纸 + 灰工作台 + Action Blue。
const _light = Co2Palette(
  ground: Color(0xFFE8E8EB),
  panel: Color(0xFFFFFFFF),
  raised: Color(0xFFFFFFFF),
  pressed: Color(0xFFF2F2F5),
  field: Color(0xFFEBEBEF),
  ink: Color(0xFF1D1D1F),
  body: Color(0xFF1D1D1F),
  muted: Color(0xFF6E6E73),
  disabled: Color(0xFFAEAEB2),
  accent: Color(0xFF0066CC),
  accentPressed: Color(0xFF0071E3),
  hairline: Color(0xFFD6D6DB),
  hairlineSoft: Color(0xFFE7E7EB),
  danger: Color(0xFFD70015),
  paper: Color(0xFFFFFFFF),
  checkerA: Color(0xFFF0F0F3),
  checkerB: Color(0xFFE6E6EA),
  scrim: Color(0x55000000),
);

/// 全局取色入口。
///
/// 主题是运行期切换的，所以这里是 getter 而不是 const 常量——
/// 切换时改 [variant]，整棵树重建即可。
abstract final class C {
  static Co2Variant variant = Co2Variant.dark;

  static Co2Palette get palette => variant == Co2Variant.dark ? _dark : _light;

  /// 深色模式下浅色文字会「发胀」，看着比浅色模式大一号。
  /// 收回 2% 之后两边视觉尺寸才对得上。
  static double get typeScale => variant == Co2Variant.dark ? 0.98 : 1.0;

  /// 深色底上的字要更松一点点，才不会挤成一块。
  static double get trackingAdjust => variant == Co2Variant.dark ? 0.06 : 0.0;

  static Color get ground => palette.ground;
  static Color get panel => palette.panel;
  static Color get raised => palette.raised;
  static Color get pressed => palette.pressed;
  static Color get field => palette.field;
  static Color get ink => palette.ink;
  static Color get body => palette.body;
  static Color get muted => palette.muted;
  static Color get disabled => palette.disabled;
  static Color get accent => palette.accent;
  static Color get accentPressed => palette.accentPressed;
  static Color get hairline => palette.hairline;
  static Color get hairlineSoft => palette.hairlineSoft;
  static Color get danger => palette.danger;
  static Color get paper => palette.paper;
  static Color get checkerA => palette.checkerA;
  static Color get checkerB => palette.checkerB;
  static Color get scrim => palette.scrim;

  /// 画笔默认墨色，不随主题变。
  static const Color inkDefault = Color(0xFF1D1D1F);
}
