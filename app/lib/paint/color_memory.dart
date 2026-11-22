import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../web_prefs_stub.dart'
    if (dart.library.html) '../web_prefs.dart' as web;

/// 记忆色：最近用过的颜色，跨文档保留。
class ColorMemory {
  const ColorMemory._();

  static const int maxColors = 12;

  static final ValueNotifier<List<Color>> recent = ValueNotifier(const []);

  static Future<void> load() async {
    try {
      final List<Color> colors;
      if (kIsWeb) {
        colors = _parse(web.readPref('co2.colors'));
      } else {
        final file = await _file();
        if (!await file.exists()) return;
        final raw = jsonDecode(await file.readAsString());
        colors = raw is List ? _parse(raw.join(',')) : const [];
      }
      if (colors.isNotEmpty) recent.value = colors;
    } catch (_) {
      // 读不到就当作没有记忆色。
    }
  }

  static Future<void> remember(Color color) async {
    final value = color.toARGB32();
    final list = [color, ...recent.value.where((c) => c.toARGB32() != value)];
    final trimmed = list.take(maxColors).toList(growable: false);
    recent.value = trimmed;
    final encoded = trimmed
        .map((c) => (c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0'))
        .join(',');
    try {
      if (kIsWeb) {
        web.writePref('co2.colors', encoded);
        return;
      }
      final file = await _file();
      await file.writeAsString(encoded);
    } catch (_) {
      // 存不了也不影响这次使用。
    }
  }

  static List<Color> _parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    final out = <Color>[];
    for (final part in raw.split(',')) {
      final value = int.tryParse(part.trim(), radix: 16);
      if (value != null) out.add(Color(0xFF000000 | value));
    }
    return out;
  }

  static Future<File> _file() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/canvas_of_our_own');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/colors.txt');
  }
}
