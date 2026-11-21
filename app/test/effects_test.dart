import 'dart:ui';

import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/document_effects.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

Stroke _line(Color color, {double size = 24}) {
  final stroke = Stroke(brush: Brush(size: size, color: color));
  stroke.add(const Offset(8, 32), 1);
  stroke.add(const Offset(56, 32), 1);
  return stroke;
}

void main() {
  testWidgets('降饱和到 -1 后彩色变灰', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(_line(const Color(0xFFE4002B)));

    final before = (await tester.runAsync(
      () => controller.sampleAt(const Offset(32, 32)),
    ))!;
    expect(before.r - before.b, greaterThan(0.3));

    controller.setEffects(const DocumentEffects(saturation: -1));
    final after = (await tester.runAsync(
      () => controller.sampleAt(const Offset(32, 32)),
    ))!;
    expect((after.r - after.g).abs(), lessThan(0.06));
    expect((after.g - after.b).abs(), lessThan(0.06));

    controller.dispose();
  });

  testWidgets('提亮滤镜让颜色变浅', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(_line(const Color(0xFF808080)));

    final before = (await tester.runAsync(
      () => controller.sampleAt(const Offset(32, 32)),
    ))!;
    controller.setEffects(const DocumentEffects(brightness: 0.25));
    final after = (await tester.runAsync(
      () => controller.sampleAt(const Offset(32, 32)),
    ))!;
    expect(after.r, greaterThan(before.r + 0.1));

    controller.dispose();
  });

  testWidgets('光影叠加会改变画面亮度', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(_line(const Color(0xFF808080)));

    // 线性光影在画面正中正好是中性灰，取靠近亮侧的点才能看出变化。
    const probe = Offset(12, 32);
    final before = (await tester.runAsync(
      () => controller.sampleAt(probe),
    ))!;
    controller.setEffects(const DocumentEffects(
      lightOn: true,
      lightIntensity: 0.5,
      lightAngle: 90,
    ));
    final after = (await tester.runAsync(
      () => controller.sampleAt(probe),
    ))!;
    expect((after.r - before.r).abs(), greaterThan(0.02));

    controller.dispose();
  });

  test('滤镜矩阵：无参数时是恒等', () {
    expect(DocumentEffects.none.colorFilter, isNull);
    expect(DocumentEffects.none.imageFilter, isNull);
    expect(const DocumentEffects(saturation: -1).colorFilter, isNotNull);
    expect(const DocumentEffects(blur: 8).imageFilter, isNotNull);
  });
}
