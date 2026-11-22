import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/ui/assist_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:co2/ui_kit.dart';

void main() {
  testWidgets('辅助面板里的矩形选区会回调并关闭面板', (tester) async {
    var called = false;
    final controller = PaintController(canvasSize: const Size(64, 64));
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => showAssistSheet(
                context,
                controller,
                onSelection: () => called = true,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('矩形选区'), findsOneWidget);
    await tester.tap(find.text('矩形选区'));
    await tester.pumpAndSettle();
    expect(called, isTrue);
    expect(find.text('矩形选区'), findsNothing);
  });
}
