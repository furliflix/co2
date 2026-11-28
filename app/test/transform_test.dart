import 'dart:ui';

import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

Stroke _line(Offset from, Offset to, {double size = 12}) {
  final stroke = Stroke(
    brush: Brush(type: BrushType.pen, size: size, color: const Color(0xFF000000)),
  );
  stroke.add(from, 1);
  stroke.add(to, 1);
  return stroke;
}

Future<int> _alphaAt(PaintController controller, int x, int y) async {
  final size = controller.canvasSize;
  final image = controller.activeLayer!
      .picture(size)
      .toImageSync(size.width.round(), size.height.round());
  final data = await image.toByteData(format: ImageByteFormat.rawRgba);
  image.dispose();
  return data!.getUint8((y * size.width.round() + x) * 4 + 3);
}

void main() {
  testWidgets('自由变换移动图层，提交后可撤销回矢量笔迹', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(
      _line(const Offset(12, 20), const Offset(52, 20), size: 10),
    );
    final layer = controller.activeLayer!;
    final original = layer.ops.single;

    expect(controller.beginTransform(), isTrue);
    expect(controller.transformActive, isTrue);
    controller.transformBy(translate: const Offset(0, 24));
    controller.commitTransform();
    expect(controller.transformActive, isFalse);

    expect(await tester.runAsync(() => _alphaAt(controller, 32, 44)),
        greaterThan(100));
    expect(await tester.runAsync(() => _alphaAt(controller, 32, 20)), 0);

    controller.undo();
    expect(layer.ops.single, same(original));
    expect(await tester.runAsync(() => _alphaAt(controller, 32, 20)),
        greaterThan(100));

    controller.redo();
    expect(await tester.runAsync(() => _alphaAt(controller, 32, 44)),
        greaterThan(100));
  });

  testWidgets('自由变换取消后图层不变', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(
      _line(const Offset(12, 20), const Offset(52, 20), size: 10),
    );
    final original = controller.activeLayer!.ops.single;
    expect(controller.beginTransform(), isTrue);
    controller.transformBy(scaleFactor: 1.5, rotation: 0.3);
    controller.cancelTransform();
    expect(controller.activeLayer!.ops.single, same(original));
    expect(controller.transformActive, isFalse);
  });
}
