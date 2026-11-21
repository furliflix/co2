import 'dart:ui';

import 'pantone.dart';

/// 解析用户输入的颜色。
///
/// 接受 `#RRGGBB`、`RRGGBB`、`0xRRGGBB`、三位简写 `#RGB`，
/// 以及潘通色号（`185C`、`PANTONE 185 C`、`Cool Gray 11 C`）。
Color? parseColorInput(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;

  var hex = text;
  if (hex.startsWith('#')) hex = hex.substring(1);
  if (hex.toLowerCase().startsWith('0x')) hex = hex.substring(2);

  if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) {
    return Color(0xFF000000 | int.parse(hex, radix: 16));
  }
  if (RegExp(r'^[0-9a-fA-F]{3}$').hasMatch(hex)) {
    final r = hex[0];
    final g = hex[1];
    final b = hex[2];
    return Color(0xFF000000 | int.parse('$r$r$g$g$b$b', radix: 16));
  }

  return Pantone.find(text)?.color;
}
