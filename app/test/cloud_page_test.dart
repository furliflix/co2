import 'package:co2/design/co2_theme.dart';
import 'package:co2/i18n/i18n.dart';
import 'package:co2/settings_screen.dart';
import 'package:co2/ui_kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('设置里能进入云存储、看到网盘教程', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      MaterialApp(theme: buildCo2Theme(), home: const SettingsScreen()),
    );
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text(t('云存储')));
    await tester.pumpAndSettle();
    expect(find.text(t('云备份')), findsOneWidget);
    expect(find.text(t('坚果云')), findsOneWidget);
    expect(find.text(t('从云端恢复')), findsOneWidget);

    await tester.tap(find.text(t('坚果云')));
    await tester.pumpAndSettle();
    expect(find.text(t('使用这个方案')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
