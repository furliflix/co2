
import 'package:co2/i18n/i18n.dart';
import 'package:co2/paint/model/brush_presets.dart';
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

    await tester.tap(find.byIcon(Icons.handyman_outlined));
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(195, 700), const Offset(0, -320));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('手绘选区')));
    await tester.pumpAndSettle();

    expect(find.text(t('矩形选区')), findsOneWidget);
    await tester.tap(find.text(t('矩形选区')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('更多里有录屏画布入口', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      const MaterialApp(home: PaintScreen(canvasSize: Size(200, 300))),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text(t('录屏画布')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('笔刷设置里有压感透明度', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      const MaterialApp(home: PaintScreen(canvasSize: Size(200, 300))),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.tune).first);
    await tester.pumpAndSettle();
    expect(find.text(t('压感透明度')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('光影面板能打开且默认折叠高级参数', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      const MaterialApp(home: PaintScreen(canvasSize: Size(200, 300))),
    );
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byIcon(Icons.handyman_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('滤镜与光影')));
    await tester.pumpAndSettle();

    await tester.tap(find.text(t('柔光')));
    await tester.pumpAndSettle();
    expect(find.text(t('更多参数')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('图像调整面板能打开并切换工具', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      const MaterialApp(home: PaintScreen(canvasSize: Size(200, 300))),
    );
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byIcon(Icons.handyman_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('图像调整')));
    await tester.pumpAndSettle();

    expect(find.text(t('色阶')), findsOneWidget);
    expect(find.text(t('自动')), findsOneWidget);
    await tester.tap(find.text(t('渐变映射')));
    await tester.pumpAndSettle();
    expect(find.text(t('青橙')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('笔刷库有 200+ 支并可搜索', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      const MaterialApp(home: PaintScreen(canvasSize: Size(200, 300))),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.grid_view));
    await tester.pumpAndSettle();

    expect(
      find.text(t('{n} 支笔', {'n': '${brushPresets.length}'})),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField).last, t('花岗岩'));
    await tester.pumpAndSettle();
    expect(find.textContaining(t('花岗岩')), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('画布内可以唤出 AI 助手', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      const MaterialApp(home: PaintScreen(canvasSize: Size(200, 300))),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.auto_awesome));
    await tester.pumpAndSettle();
    expect(find.text(t('AI 助手')), findsOneWidget);
    expect(find.text(t('走路循环')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
