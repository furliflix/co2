import 'package:co2/i18n/i18n.dart';
import 'package:co2/paint/animation/animation_project.dart';
import 'package:co2/paint/animation/animation_screen.dart';
import 'package:co2/ui_kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('动画编辑器按剪辑软件布局构建', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final project = AnimationProject(canvasSize: const Size(200, 300), fps: 24)
      ..addFrame()
      ..addFrame();

    await tester.pumpWidget(
      MaterialApp(home: AnimationScreen(project: project)),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(t('画面')), findsOneWidget);
    expect(find.text(t('音频')), findsOneWidget);
    expect(find.text('24 fps'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
