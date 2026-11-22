import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import 'i18n_data.dart';

enum AppLanguage { zh, en, ja, ko, es }

extension AppLanguageInfo on AppLanguage {
  String get code => name;

  /// 语言名用各自语言书写，选择列表里不翻译。
  String get label => switch (this) {
        AppLanguage.zh => '中文',
        AppLanguage.en => 'English',
        AppLanguage.ja => '日本語',
        AppLanguage.ko => '한국어',
        AppLanguage.es => 'Español',
      };

  bool get isCjk =>
      this == AppLanguage.zh || this == AppLanguage.ja || this == AppLanguage.ko;
}

/// 五语支持：中文、英文、日文、韩文、西班牙文。
///
/// 翻译以中文原文为键，调用处写 `tr('撤销')`；带变量的用 `{name}` 占位：
/// `tr('图层 {n}', {'n': '3'})`。缺译时回退中文原文。
class I18n {
  const I18n._();

  static final ValueNotifier<AppLanguage> language =
      ValueNotifier(AppLanguage.zh);

  static AppLanguage get current => language.value;
  static bool get isCjk => current.isCjk;

  /// CJK 字形在同字号下视觉偏大，收回 1%；拉丁文保持标称值。
  static double get typeScale => isCjk ? 0.99 : 1.0;

  /// CJK 不做负字距——原设计文档明确要求中文字符交给系统字体处理。
  static double track(double latinValue) => isCjk ? 0 : latinValue;

  static String tr(String source, [Map<String, String>? args]) {
    final dict = translations[source];
    var text = dict?[current.code] ?? source;
    if (args != null) {
      for (final entry in args.entries) {
        text = text.replaceAll('{${entry.key}}', entry.value);
      }
    }
    return text;
  }

  static Future<void> load() async {
    if (kIsWeb) return;
    try {
      final file = await _file();
      if (!await file.exists()) return;
      final raw = jsonDecode(await file.readAsString());
      if (raw is! Map) return;
      final code = raw['language'];
      for (final value in AppLanguage.values) {
        if (value.code == code) {
          language.value = value;
          return;
        }
      }
    } catch (_) {
      // 读不到就用默认中文。
    }
  }

  static Future<void> setLanguage(AppLanguage value) async {
    language.value = value;
    if (kIsWeb) return;
    try {
      final file = await _file();
      await file.writeAsString(jsonEncode({'language': value.code}));
    } catch (_) {
      // 存不了不影响本次使用。
    }
  }

  static Future<File> _file() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/canvas_of_our_own');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/language.json');
  }
}

/// 全局快捷入口：界面里直接写 `t('撤销')`。
String t(String source, [Map<String, String>? args]) => I18n.tr(source, args);

/// 语言变化时重建整棵子树。
///
/// 根部的 ListenableBuilder 只重建 MaterialApp；已经压进 Navigator 的路由
/// 不会跟着重建（home 是 const，Navigator 甚至察觉不到变化），所以每个
/// 屏幕要自己挂这个监听。
class I18nBuilder extends StatelessWidget {
  const I18nBuilder({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: I18n.language,
      builder: (context, _) => builder(context),
    );
  }
}
