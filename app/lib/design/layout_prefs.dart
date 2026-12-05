import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import '../storage_paths.dart';



import '../web_prefs_stub.dart'
    if (dart.library.html) '../web_prefs.dart' as web;

/// 界面布局：自动按屏幕判定，或强制手机 / 平板。
enum GridMode { off, square, isometric }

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

  /// 额外固定到手机底栏的工具 id。
  static final ValueNotifier<List<String>> quickTools =
      ValueNotifier(const []);

  static final ValueNotifier<GridMode> gridMode =
      ValueNotifier(GridMode.off);

  static Future<void> toggleGrid() async {
    gridMode.value =
        gridMode.value == GridMode.square ? GridMode.off : GridMode.square;
    await _save();
  }

  static Future<void> toggleIsoGrid() async {
    gridMode.value =
        gridMode.value == GridMode.isometric ? GridMode.off : GridMode.isometric;
    await _save();
  }

  static const List<String> quickToolIds = [
    'fill',
    'select',
    'text',
    'smudge',
    'liquify',
  ];

  static Future<void> toggleQuickTool(String id) async {
    final next = List<String>.of(quickTools.value);
    if (next.contains(id)) {
      next.remove(id);
    } else {
      next.add(id);
    }
    quickTools.value = next;
    await _save();
  }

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
      if (raw is Map) {
        _apply(raw['layout'] as String?);
        final gridName = raw['grid'];
        if (gridName is String) {
          for (final value in GridMode.values) {
            if (value.name == gridName) gridMode.value = value;
          }
        } else if (gridName is bool && gridName) {
          gridMode.value = GridMode.square;
        }
        final quick = raw['quick'];
        if (quick is List) {
          quickTools.value = quick
              .whereType<String>()
              .where(quickToolIds.contains)
              .toList();
        }
      }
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
      await _save();
    } catch (_) {
      // 存不了不影响这次使用。
    }
  }

  static Future<void> _save() async {
    if (kIsWeb) {
      web.writePref(
        'co2.layout',
        jsonEncode({
          'layout': mode.value.name,
          'quick': quickTools.value,
          'grid': gridMode.value.name,
        }),
      );
      return;
    }
    try {
      final file = await _file();
      await file.writeAsString(jsonEncode({
        'layout': mode.value.name,
        'quick': quickTools.value,
        'grid': gridMode.value.name,
      }));
    } catch (_) {}
  }

  static void _apply(String? name) {
    for (final value in LayoutMode.values) {
      if (value.name == name) mode.value = value;
    }
  }

  static Future<File> _file() async {
    final dir = await appStorageDir();
    return File('${dir.path}/layout.json');
  }
}
