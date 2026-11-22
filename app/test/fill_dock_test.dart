import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/fill_mode.dart';
import 'package:co2/paint/ui/brush_dock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:co2/ui_kit.dart';

void main() {
  testWidgets('填充条可以切到线性与径向', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: FillDock(controller: controller),
          ),
        ),
      ),
    );
    await tester.tap(find.text('线性'));
    await tester.pumpAndSettle();
    expect(controller.fillMode, FillMode.linear);

    await tester.tap(find.text('径向'));
    await tester.pumpAndSettle();
    expect(controller.fillMode, FillMode.radial);
  });
}
