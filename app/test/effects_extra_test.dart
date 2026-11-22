import 'dart:ui';
import 'package:co2/paint/document/document_codec.dart';
import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/document_effects.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('反转/发光/颗粒随文档保存', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    const effects = DocumentEffects(invert: true, glow: 0.4, grain: 0.25);
    expect(effects.isNeutral, isFalse);
    controller.setEffects(effects);

    final bytes = await tester.runAsync(
      () => DocumentCodec.encode(controller, name: 'fx'),
    );
    final decoded = await tester.runAsync(() => DocumentCodec.decode(bytes!));
    final fx = decoded!.effects;
    expect(fx.invert, isTrue);
    expect(fx.glow, closeTo(0.4, 0.001));
    expect(fx.grain, closeTo(0.25, 0.001));
  });

  test('关闭新效果后回到中性', () {
    const effects = DocumentEffects(invert: true, glow: 0.5, grain: 0.5);
    expect(effects.copyWith(invert: false, glow: 0, grain: 0).isNeutral, isTrue);
  });
}
