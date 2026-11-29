import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../web_prefs_stub.dart'
    if (dart.library.html) '../web_prefs.dart' as web;
import 'ai_provider.dart';

class AiPrefs {
  const AiPrefs._();

  static final ValueNotifier<AiConfig> config =
      ValueNotifier(AiConfig.empty);

  static Future<void> load() async {
    try {
      String? rawText;
      if (kIsWeb) {
        rawText = web.readPref('co2.ai');
      } else {
        final file = await _file();
        if (await file.exists()) rawText = await file.readAsString();
      }
      if (rawText == null || rawText.isEmpty) return;
      final raw = jsonDecode(rawText);
      if (raw is Map) {
        config.value = AiConfig.fromJson(raw.cast<String, dynamic>());
      }
    } catch (_) {
      // 配置损坏就保持默认。
    }
  }

  static Future<void> save(AiConfig next) async {
    config.value = next;
    try {
      final text = jsonEncode(next.toJson());
      if (kIsWeb) {
        web.writePref('co2.ai', text);
        return;
      }
      final file = await _file();
      await file.writeAsString(text);
    } catch (_) {}
  }

  static Future<File> _file() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/canvas_of_our_own');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/ai.json');
  }
}
