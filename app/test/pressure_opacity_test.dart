import 'dart:ui';

import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/brush_settings.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

Brush _brush(BrushType type) => Brush(
      type: type,
      size: 14,
      settings: BrushSettings(
        hardness: 1,
        taper: 0,
        pressureOpacity: 1,
      ),
    );

Future<int> _alphaAt(PaintController controller, int x, int y) async {
  final size = controller.canvasSize;
  final image = controller.activeLayer!
      .picture(size)
      .toImageSync(size.width.round(), size.height.round());
  final data = await image.toByteData(format: ImageByteFormat.rawRgba);
  image.dispose();
  return data!.getUint8((y * size.width.round() + x) * 4 + 3);
}

Future<int> _maxAlphaNear(
  PaintController controller,
  int x,
  int y,
) async {
  var max = 0;
  for (var dx = -4; dx <= 4; dx++) {
    for (var dy = -4; dy <= 4; dy++) {
      final value = await _alphaAt(controller, x + dx, y + dy);
      if (value > max) max = value;
    }
  }
  return max;
}

void main() {
  testWidgets('钢笔轻按比重按更透明', (tester) async {
    final light = PaintController(canvasSize: const Size(100, 100));
    final hard = PaintController(canvasSize: const Size(100, 100));
    final lightStroke = Stroke(brush: _brush(BrushType.pen));
    lightStroke.add(const Offset(10, 50), 0.15);
    lightStroke.add(const Offset(90, 50), 0.15);
    light.applyStroke(lightStroke);
    final hardStroke = Stroke(brush: _brush(BrushType.pen));
    hardStroke.add(const Offset(10, 50), 1);
    hardStroke.add(const Offset(90, 50), 1);
    hard.applyStroke(hardStroke);

    final lightAlpha = await tester.runAsync(() => _alphaAt(light, 50, 50));
    final hardAlpha = await tester.runAsync(() => _alphaAt(hard, 50, 50));
    expect(lightAlpha, lessThan(hardAlpha! * 0.5));
    expect(hardAlpha, greaterThan(200));
  });

  testWidgets('印章笔尖沿笔迹响应压力', (tester) async {
    final controller = PaintController(canvasSize: const Size(100, 100));
    final stroke = Stroke.fromPoints(
      brush: _brush(BrushType.pencil),
      points: const [
        StrokePoint(Offset(10, 50), 0.1),
        StrokePoint(Offset(50, 50), 0.1),
        StrokePoint(Offset(90, 50), 1.0),
      ],
    );
    controller.applyStroke(stroke);
    final light = await tester.runAsync(() => _maxAlphaNear(controller, 20, 50));
    final hard = await tester.runAsync(() => _maxAlphaNear(controller, 80, 50));
    expect(light, lessThan(hard!));
  });

  testWidgets('压感透明度设为 0 时压力不再改变浓度', (tester) async {
    final controller = PaintController(canvasSize: const Size(100, 100));
    final brush = Brush(
      type: BrushType.pen,
      size: 14,
      settings: const BrushSettings(taper: 0, pressureOpacity: 0),
    );
    final light = Stroke(brush: brush)
      ..add(const Offset(10, 30), 0.1)
      ..add(const Offset(90, 30), 0.1);
    final hard = Stroke(brush: brush)
      ..add(const Offset(10, 70), 1)
      ..add(const Offset(90, 70), 1);
    controller.applyStroke(light);
    controller.applyStroke(hard);
    final a = await tester.runAsync(() => _alphaAt(controller, 50, 30));
    final b = await tester.runAsync(() => _alphaAt(controller, 50, 70));
    expect(a, closeTo(b!, 3));
  });
}
