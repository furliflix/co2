
import 'package:co2/i18n/i18n.dart';
import 'package:co2/paint/paint_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:co2/ui_kit.dart';

void main() {
  testWidgets('编辑器可以正常构建与绘制一帧', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      const MaterialApp(home: PaintScreen(canvasSize: Size(200, 300))),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('选区条能在手绘与矩形之间切换', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      const MaterialApp(home: PaintScreen(canvasSize: Size(200, 300))),
    );
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byIcon(Icons.straighten));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.crop_free));
    await tester.pumpAndSettle();

    expect(find.text(t('矩形选区')), findsOneWidget);
    await tester.tap(find.text(t('矩形选区')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
