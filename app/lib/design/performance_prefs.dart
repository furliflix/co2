import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../web_prefs_stub.dart'
    if (dart.library.html) '../web_prefs.dart' as web;

enum StrokeCompression { off, light, strong }

extension StrokeCompressionInfo on StrokeCompression {
  String get labelKey => switch (this) {
        StrokeCompression.off => '关闭',
        StrokeCompression.light => '轻',
        StrokeCompression.strong => '强',
      };

  /// 简化容差（文档像素）；0 表示不压缩。
  double get tolerance => switch (this) {
        StrokeCompression.off => 0,
        StrokeCompression.light => 0.6,
        StrokeCompression.strong => 1.2,
      };
}

/// 性能相关的可调项，默认取稳妥值。
class PerformancePrefs {
  const PerformancePrefs._();

  static final ValueNotifier<bool> sleepHiddenLayers =
      ValueNotifier(true);
  static final ValueNotifier<bool> pauseEffectsWhileDrawing =
      ValueNotifier(false);
  static final ValueNotifier<StrokeCompression> strokeCompression =
      ValueNotifier(StrokeCompression.off);
  static final ValueNotifier<int> undoLimit = ValueNotifier(30);

  static double get simplifyTolerance => strokeCompression.value.tolerance;

  static Future<void> load() async {
    try {
      Map<String, dynamic> raw = const {};
      if (kIsWeb) {
        final text = web.readPref('co2.perf');
        if (text != null && text.isNotEmpty) {
          raw = jsonDecode(text) as Map<String, dynamic>;
        }
      } else {
        final file = await _file();
        if (await file.exists()) {
          raw = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        }
      }
      if (raw.isEmpty) return;
      sleepHiddenLayers.value = raw['sleepHidden'] as bool? ?? true;
      pauseEffectsWhileDrawing.value =
          raw['pauseEffects'] as bool? ?? false;
      for (final value in StrokeCompression.values) {
        if (value.name == raw['compression']) strokeCompression.value = value;
      }
      undoLimit.value = (raw['undoLimit'] as num?)?.toInt() ?? 30;
    } catch (_) {
      // 读不到就用默认。
    }
  }

  static Future<void> save() async {
    final payload = jsonEncode({
      'sleepHidden': sleepHiddenLayers.value,
      'pauseEffects': pauseEffectsWhileDrawing.value,
      'compression': strokeCompression.value.name,
      'undoLimit': undoLimit.value,
    });
    try {
      if (kIsWeb) {
        web.writePref('co2.perf', payload);
        return;
      }
      final file = await _file();
      await file.writeAsString(payload);
    } catch (_) {
      // 存不了不影响这次使用。
    }
  }

  static Future<File> _file() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/canvas_of_our_own');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/performance.json');
  }
}
