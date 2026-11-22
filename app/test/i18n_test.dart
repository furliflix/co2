import 'package:co2/i18n/i18n.dart';
import 'package:co2/i18n/i18n_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => I18n.language.value = AppLanguage.zh);

  test('每条中文原文都有四种语言的译文', () {
    expect(translations, isNotEmpty);
    for (final entry in translations.entries) {
      for (final code in ['en', 'ja', 'ko', 'es']) {
        final value = entry.value[code];
        expect(value, isNotNull, reason: '${entry.key} 缺 $code');
        expect(value!.trim(), isNotEmpty, reason: '${entry.key} 的 $code 为空');
      }
    }
  });

  test('切换语言后取到对应译文，未收录的保留中文', () {
    I18n.language.value = AppLanguage.en;
    expect(t('撤销'), 'Undo');
    expect(t('设置'), 'Settings');
    I18n.language.value = AppLanguage.ja;
    expect(t('撤销'), '元に戻す');
    expect(t('这段没收录'), '这段没收录');
  });

  test('占位符替换', () {
    I18n.language.value = AppLanguage.ko;
    expect(t('图层 {n}', {'n': '3'}), contains('3'));
    expect(t('图层 {n}', {'n': '3'}), isNot(contains('{')));
  });

  test('中日韩字号收回 1%，拉丁语言不加字距', () {
    I18n.language.value = AppLanguage.zh;
    expect(I18n.typeScale, 0.99);
    expect(I18n.track(-0.374), 0);
    I18n.language.value = AppLanguage.en;
    expect(I18n.typeScale, 1.0);
    expect(I18n.track(-0.374), -0.374);
  });
}
