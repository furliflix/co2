import 'dart:ui';

/// 潘通色的 sRGB 近似值。
///
/// 注意：潘通的官方色值库是授权数据，这里只收录了最常用的一批
/// 公开近似值，用于取色参考，不保证与印刷实物一致。
class PantoneColor {
  const PantoneColor(this.code, this.value);

  /// 规范短码，例如 `185C`、`COOLGRAY11C`。
  final String code;
  final int value;

  Color get color => Color(0xFF000000 | value);
}

class Pantone {
  const Pantone._();

  static const List<PantoneColor> all = [
    PantoneColor('185C', 0xE4002B),
    PantoneColor('186C', 0xC8102E),
    PantoneColor('187C', 0xA6192E),
    PantoneColor('200C', 0xBA0C2F),
    PantoneColor('032C', 0xEF3340),
    PantoneColor('021C', 0xFE5000),
    PantoneColor('130C', 0xF2A900),
    PantoneColor('123C', 0xFFC72C),
    PantoneColor('109C', 0xFFD100),
    PantoneColor('375C', 0x97D700),
    PantoneColor('382C', 0xC4D600),
    PantoneColor('361C', 0x43B02A),
    PantoneColor('356C', 0x007A33),
    PantoneColor('348C', 0x00843D),
    PantoneColor('349C', 0x046A38),
    PantoneColor('326C', 0x00B2A9),
    PantoneColor('312C', 0x009CA6),
    PantoneColor('300C', 0x005EB8),
    PantoneColor('286C', 0x0033A0),
    PantoneColor('287C', 0x003087),
    PantoneColor('2945C', 0x004C97),
    PantoneColor('2728C', 0x0047BB),
    PantoneColor('2725C', 0x4F2D9E),
    PantoneColor('2685C', 0x5B2C8A),
    PantoneColor('259C', 0x7B2581),
    PantoneColor('2395C', 0xC80087),
    PantoneColor('233C', 0xC6007C),
    PantoneColor('199C', 0xD50032),
    PantoneColor('7417C', 0xE03C31),
    PantoneColor('179C', 0xE03C31),
    PantoneColor('170C', 0xFF6B4F),
    PantoneColor('1635C', 0xFF8A7C),
    PantoneColor('7527C', 0xD6D2C4),
    PantoneColor('465C', 0xB9975B),
    PantoneColor('466C', 0xC6AA80),
    PantoneColor('871C', 0x84754E),
    PantoneColor('874C', 0x8A7248),
    PantoneColor('877C', 0x8A8D8F),
    PantoneColor('CoolGray1C', 0xD9D9D6),
    PantoneColor('CoolGray4C', 0xC7C8CA),
    PantoneColor('CoolGray7C', 0x97999B),
    PantoneColor('CoolGray9C', 0x75787B),
    PantoneColor('CoolGray11C', 0x53565A),
    PantoneColor('WarmGray1C', 0xD7D2CB),
    PantoneColor('WarmGray5C', 0xAFA9A0),
    PantoneColor('WarmGray10C', 0x796E65),
    PantoneColor('BlackC', 0x2D2926),
    PantoneColor('Black6C', 0x101820),
    PantoneColor('White', 0xFFFFFF),
  ];

  /// 按短码查色。输入可以带 `PANTONE` 前缀、空格或连字符。
  static PantoneColor? find(String query) {
    final key = normalize(query);
    if (key.isEmpty) return null;
    for (final color in all) {
      if (color.code.toUpperCase() == key) return color;
    }
    return null;
  }

  static String normalize(String input) => input
      .toUpperCase()
      .replaceAll('PANTONE', '')
      .replaceAll(RegExp(r'[\s\-_#]'), '')
      .trim();

  /// `185 C` → `185C`，用于显示。
  static String displayCode(PantoneColor color) {
    final code = color.code;
    if (code.startsWith('CoolGray') ||
        code.startsWith('WarmGray') ||
        code.startsWith('Black') ||
        code == 'White') {
      final match = RegExp(r'^(CoolGray|WarmGray|Black)(\d*)(C?)$').firstMatch(code);
      if (match != null) {
        final family = switch (match.group(1)) {
          'CoolGray' => 'Cool Gray',
          'WarmGray' => 'Warm Gray',
          _ => 'Black',
        };
        final number = match.group(2) ?? '';
        final suffix = match.group(3) ?? '';
        return [family, number].where((s) => s.isNotEmpty).join(' ') +
            (suffix.isEmpty ? '' : ' $suffix');
      }
      return code;
    }
    final trailingC = code.endsWith('C');
    final number = trailingC ? code.substring(0, code.length - 1) : code;
    return trailingC ? '$number C' : code;
  }
}
