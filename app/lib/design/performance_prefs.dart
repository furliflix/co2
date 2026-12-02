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

enum StabilizeLevel { off, light, medium, strong }

extension StabilizeLevelInfo on StabilizeLevel {
  String get labelKey => switch (this) {
        StabilizeLevel.off => '关闭',
        StabilizeLevel.light => '轻',
        StabilizeLevel.medium => '中',
        StabilizeLevel.strong => '强',
      };

  double get amount => switch (this) {
        StabilizeLevel.off => 0,
        StabilizeLevel.light => 0.35,
        StabilizeLevel.medium => 0.6,
        StabilizeLevel.strong => 0.85,
      };
}

enum PerformanceLevel { none, light, medium, strong }

extension PerformanceLevelInfo on PerformanceLevel {
  String get labelKey => switch (this) {
        PerformanceLevel.none => '无',
        PerformanceLevel.light => '轻度',
        PerformanceLevel.medium => '中度',
        PerformanceLevel.strong => '强',
      };

  bool get hidesOverlaysDuringPlayback => this != PerformanceLevel.none;
  bool get hidesReferenceDuringPlayback =>
      this == PerformanceLevel.medium || this == PerformanceLevel.strong;
  bool get pausesEffectsDuringPlayback => this == PerformanceLevel.strong;
  int get playbackIntervalMs => switch (this) {
        PerformanceLevel.strong => 50,
        PerformanceLevel.medium => 40,
        PerformanceLevel.none || PerformanceLevel.light => 33,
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
  static final ValueNotifier<PerformanceLevel> generalLevel =
      ValueNotifier(PerformanceLevel.light);

  /// 笔迹防抖强度：只在输入侧平滑，不改变已经落下的笔迹。
  static final ValueNotifier<StabilizeLevel> stabilize =
      ValueNotifier(StabilizeLevel.off);

  /// 画布上的帧时间/缩放读数，用来在真机上量笔触卡顿。
  static final ValueNotifier<bool> diagnostics = ValueNotifier(false);

  /// 兼容模式：不做 GPU shader 光影，改用 2D 高度图/渐变路径。
  static final ValueNotifier<bool> cpuLighting = ValueNotifier(false);

  /// 油漆桶把小的线条缝隙当成边界，避免颜色从断线处漏出去。
  static final ValueNotifier<bool> fillGap = ValueNotifier(true);

  /// 吸管默认取合并后的颜色；关掉后只取当前图层。
  static final ValueNotifier<bool> sampleMerged = ValueNotifier(true);

  /// 通用档位是主开关，和单项设置取更保守的一边。
  static bool get effectiveSleepHidden =>
      sleepHiddenLayers.value || generalLevel.value != PerformanceLevel.none;

  static bool get effectivePauseEffects =>
      pauseEffectsWhileDrawing.value ||
      generalLevel.value == PerformanceLevel.medium ||
      generalLevel.value == PerformanceLevel.strong;

  static double get simplifyTolerance {
    final levelTolerance = switch (generalLevel.value) {
      PerformanceLevel.none || PerformanceLevel.light => 0.0,
      PerformanceLevel.medium => 0.6,
      PerformanceLevel.strong => 1.2,
    };
    final user = strokeCompression.value.tolerance;
    return user > levelTolerance ? user : levelTolerance;
  }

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
      for (final value in PerformanceLevel.values) {
        if (value.name == raw['generalLevel']) generalLevel.value = value;
      }
      for (final value in StabilizeLevel.values) {
        if (value.name == raw['stabilize']) stabilize.value = value;
      }
      diagnostics.value = raw['diagnostics'] as bool? ?? false;
      cpuLighting.value = raw['cpuLighting'] as bool? ?? false;
      fillGap.value = raw['fillGap'] as bool? ?? true;
      sampleMerged.value = raw['sampleMerged'] as bool? ?? true;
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
      'generalLevel': generalLevel.value.name,
      'stabilize': stabilize.value.name,
      'diagnostics': diagnostics.value,
      'cpuLighting': cpuLighting.value,
      'fillGap': fillGap.value,
      'sampleMerged': sampleMerged.value,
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
