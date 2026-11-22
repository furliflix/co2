import 'package:co2/paint/ui/color_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:co2/ui_kit.dart';

void main() {
  testWidgets('潘通色卡默认收起，点盒子后展开', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => showColorSheet(
                context,
                initial: const Color(0xFFFF0000),
                onChanged: (_) {},
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.drag(find.text('肤色'), const Offset(0, -260));
    await tester.pumpAndSettle();
    final pantone = find.text('潘通（sRGB 近似）');
    expect(pantone, findsOneWidget);
    expect(find.text('185 C'), findsNothing);

    await tester.tap(pantone);
    await tester.pumpAndSettle();
    expect(find.text('185 C'), findsOneWidget);
  });
}
