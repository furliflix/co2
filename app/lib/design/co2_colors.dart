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
    required this.onAccent,
    required this.onInk,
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
  final Color onAccent;
  final Color onInk;
}

const _dark = Co2Palette(
  ground: Color(0xFF000000),
  panel: Color(0xFF000000),
  raised: Color(0xFF1A1A1A),
  pressed: Color(0xFF242424),
  field: Color(0xFF1A1A1A),
  ink: Color(0xFFFFFFFF),
  body: Color(0xFFFFFFFF),
  muted: Color(0xB3FFFFFF),
  disabled: Color(0xFF757575),
  accent: Color(0xFF2F80FF),
  accentPressed: Color(0xFF1E5FCC),
  hairline: Color(0xFF5E5E5E),
  hairlineSoft: Color(0xFF2B2B2B),
  danger: Color(0xFFE52020),
  paper: Color(0xFFFFFFFF),
  checkerA: Color(0xFF1A1A1A),
  checkerB: Color(0xFF101010),
  scrim: Color(0xB3000000),
  onAccent: Color(0xFF000000),
  onInk: Color(0xFF000000),
);

/// 浅色：纸白正文 + 软灰分区 + 黑色文字，强调色只换成蓝色。
const _light = Co2Palette(
  ground: Color(0xFFF7F7F7),
  panel: Color(0xFFFFFFFF),
  raised: Color(0xFFFFFFFF),
  pressed: Color(0xFFEEEEEE),
  field: Color(0xFFF7F7F7),
  ink: Color(0xFF000000),
  body: Color(0xFF1A1A1A),
  muted: Color(0xFF757575),
  disabled: Color(0xFFA7A7A7),
  accent: Color(0xFF2F80FF),
  accentPressed: Color(0xFF1E5FCC),
  hairline: Color(0xFFCCCCCC),
  hairlineSoft: Color(0xFFE8E8E8),
  danger: Color(0xFFE52020),
  paper: Color(0xFFFFFFFF),
  checkerA: Color(0xFFF2F2F2),
  checkerB: Color(0xFFE8E8E8),
  scrim: Color(0x99000000),
  onAccent: Color(0xFF000000),
  onInk: Color(0xFFFFFFFF),
);

/// 全局取色入口。
///
/// 主题是运行期切换的，所以这里是 getter 而不是 const 常量——
/// 切换时改 [variant]，整棵树重建即可。
abstract final class C {
  static Co2Variant variant = Co2Variant.dark;

  static Co2Palette get palette => variant == Co2Variant.dark ? _dark : _light;

  /// NVIDIA 字阶两套表面共用，不按主题缩放。
  static double get typeScale => 1.0;
  static double get trackingAdjust => 0.0;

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
  static Color get onAccent => palette.onAccent;
  static Color get onInk => palette.onInk;

  /// 画笔默认墨色，不随主题变。
  static const Color inkDefault = Color(0xFF1D1D1F);

  /// NVIDIA 的黑色 chrome：顶栏、底栏、hero 无论明暗都是纯黑。
  static const Color chrome = Color(0xFF000000);
  static const Color onChrome = Color(0xFFFFFFFF);
  static const Color chromeMuted = Color(0xB3FFFFFF);
  static const Color chromeDisabled = Color(0xFF757575);
  static const Color chromeHairline = Color(0xFF5E5E5E);
  static const Color chromeField = Color(0xFF1A1A1A);
}
