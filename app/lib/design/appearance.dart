import 'dart:convert';
import 'package:co2/i18n/i18n.dart';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../web_prefs_stub.dart'
    if (dart.library.html) '../web_prefs.dart' as web;


enum AppearanceMode { system, light, dark }

extension AppearanceModeLabel on AppearanceMode {
  String get label => switch (this) {
        AppearanceMode.system => t('跟随系统'),
        AppearanceMode.light => t('浅色'),
        AppearanceMode.dark => t('深色'),
      };
}

/// 外观偏好。存在应用私有目录的一个小 JSON 里，读不到就退回默认。
class Appearance {
  const Appearance._();

  static final ValueNotifier<AppearanceMode> mode =
      ValueNotifier(AppearanceMode.system);

  static bool isDark(Brightness platform) => switch (mode.value) {
        AppearanceMode.system => platform == Brightness.dark,
        AppearanceMode.light => false,
        AppearanceMode.dark => true,
      };

  static Future<void> load() async {
    if (kIsWeb) {
      final name = web.readPref('co2.appearance');
      for (final value in AppearanceMode.values) {
        if (value.name == name) mode.value = value;
      }
      return;
    }
    try {
      final file = await _file();
      if (!await file.exists()) return;
      final raw = jsonDecode(await file.readAsString());
      if (raw is! Map) return;
      final name = raw['appearance'];
      for (final value in AppearanceMode.values) {
        if (value.name == name) {
          mode.value = value;
          return;
        }
      }
    } catch (_) {
      // 读不到就保持默认。
    }
  }

  static Future<void> setMode(AppearanceMode value) async {
    mode.value = value;
    if (kIsWeb) {
      web.writePref('co2.appearance', value.name);
      return;
    }
    try {
      final file = await _file();
      await file.writeAsString(jsonEncode({'appearance': value.name}));
    } catch (_) {
      // 存不了也不影响这次使用。
    }
  }

  static Future<File> _file() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/canvas_of_our_own');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/appearance.json');
  }
}
