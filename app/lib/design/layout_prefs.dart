import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../web_prefs_stub.dart'
    if (dart.library.html) '../web_prefs.dart' as web;

/// 界面布局：自动按屏幕判定，或强制手机 / 平板。
enum LayoutMode { auto, phone, tablet }

extension LayoutModeInfo on LayoutMode {
  String get labelKey => switch (this) {
        LayoutMode.auto => '自动',
        LayoutMode.phone => '手机',
        LayoutMode.tablet => '平板',
      };
}

class LayoutPrefs {
  const LayoutPrefs._();

  static final ValueNotifier<LayoutMode> mode =
      ValueNotifier(LayoutMode.auto);

  /// 自动：最短边 ≥ 600 视为平板；手机/平板则是手动覆盖。
  static bool isTabletOf(BuildContext context) {
    return switch (mode.value) {
      LayoutMode.phone => false,
      LayoutMode.tablet => true,
      LayoutMode.auto =>
        MediaQuery.sizeOf(context).shortestSide >= 600,
    };
  }

  static Future<void> load() async {
    try {
      if (kIsWeb) {
        _apply(web.readPref('co2.layout'));
        return;
      }
      final file = await _file();
      if (!await file.exists()) return;
      final raw = jsonDecode(await file.readAsString());
      if (raw is Map) _apply(raw['layout'] as String?);
    } catch (_) {
      // 读不到就保持自动。
    }
  }

  static Future<void> setMode(LayoutMode value) async {
    mode.value = value;
    try {
      if (kIsWeb) {
        web.writePref('co2.layout', value.name);
        return;
      }
      final file = await _file();
      await file.writeAsString(jsonEncode({'layout': value.name}));
    } catch (_) {
      // 存不了不影响这次使用。
    }
  }

  static void _apply(String? name) {
    for (final value in LayoutMode.values) {
      if (value.name == name) mode.value = value;
    }
  }

  static Future<File> _file() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/canvas_of_our_own');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/layout.json');
  }
}
