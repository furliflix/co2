import 'dart:ui';

import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/brush_settings.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

Future<List<int>> _alphaRow(
  PaintController controller,
  int y,
) async {
  final size = controller.canvasSize;
  final image = controller.activeLayer!
      .picture(size)
      .toImageSync(size.width.round(), size.height.round());
  final data = await image.toByteData(format: ImageByteFormat.rawRgba);
  image.dispose();
  final bytes = data!.buffer.asUint8List();
  return [
    for (var x = 0; x < size.width.round(); x++)
      bytes[(y * size.width.round() + x) * 4 + 3],
  ];
}

void main() {
  testWidgets('自然纹理笔沿笔迹留下有颗粒的覆盖', (tester) async {
    final controller = PaintController(canvasSize: const Size(96, 96));
    controller.applyStroke(Stroke.fromPoints(
      brush: Brush(
        type: BrushType.nature,
        size: 28,
        color: const Color(0xFF332211),
        settings: const BrushSettings(
          hardness: 0.9,
          taper: 0,
          grain: 0.8,
          clump: 0.6,
          grainScale: 1.5,
          pressureOpacity: 0.4,
          height: 0.6,
          seed: 12,
        ),
      ),
      points: const [
        StrokePoint(Offset(12, 48), 1),
        StrokePoint(Offset(84, 48), 1),
      ],
    ));
    final alpha = await tester.runAsync(() => _alphaRow(controller, 48));
    final values = alpha!.skip(12).take(72).where((v) => v > 0).toSet();
    expect(values.length, greaterThan(4));
    expect(values.reduce((a, b) => a > b ? a : b), greaterThan(40));
  });

  testWidgets('高级厚涂产生覆盖和高度图', (tester) async {
    final controller = PaintController(canvasSize: const Size(96, 96));
    controller.applyStroke(Stroke.fromPoints(
      brush: Brush(
        type: BrushType.impasto,
        size: 30,
        color: const Color(0xFF884422),
        settings: const BrushSettings(
          taper: 0,
          flow: 1,
          grain: 0.6,
          height: 1,
          pressureOpacity: 0.5,
          seed: 3,
        ),
      ),
      points: const [
        StrokePoint(Offset(12, 48), 1),
        StrokePoint(Offset(84, 48), 1),
      ],
    ));
    final alpha = await tester.runAsync(() => _alphaRow(controller, 48));
    expect(alpha!.any((v) => v > 40), isTrue);
    expect(controller.activeLayer!.height, isNotNull);
  });
}
