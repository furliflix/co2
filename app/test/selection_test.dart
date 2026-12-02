import 'dart:ui';

import 'package:co2/paint/document/document_codec.dart';
import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/layer.dart';
import 'package:co2/paint/model/layer_op.dart';
import 'package:co2/paint/model/selection.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

Stroke _line(Offset from, Offset to, {double size = 10}) {
  final stroke = Stroke(
    brush: Brush(type: BrushType.pen, size: size, color: const Color(0xFF000000)),
  );
  stroke.add(from, 1);
  stroke.add(to, 1);
  return stroke;
}

Future<int> _alpha(PaintController controller, int x, int y) async {
  final size = controller.canvasSize;
  final picture = controller.activeLayer!.picture(size);
  final image = await picture.toImage(size.width.round(), size.height.round());
  final data = await image.toByteData(format: ImageByteFormat.rawRgba);
  image.dispose();
  return data!.getUint8((y * size.width.round() + x) * 4 + 3);
}

void main() {
  testWidgets('选区会裁切新笔迹', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.setSelection(const Rect.fromLTWH(0, 0, 32, 64));
    controller.applyStroke(_line(const Offset(4, 32), const Offset(60, 32), size: 12));

    expect(await tester.runAsync(() => _alpha(controller, 16, 32)),
        greaterThan(200));
    expect(await tester.runAsync(() => _alpha(controller, 48, 32)), 0);
  });

  testWidgets('清除选区内容可撤销', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(_line(const Offset(4, 32), const Offset(60, 32), size: 12));

    controller.setSelection(const Rect.fromLTWH(0, 0, 32, 64));
    controller.eraseSelection();
    expect(await tester.runAsync(() => _alpha(controller, 16, 32)), 0);
    expect(await tester.runAsync(() => _alpha(controller, 48, 32)),
        greaterThan(200));

    controller.undo();
    expect(await tester.runAsync(() => _alpha(controller, 16, 32)),
        greaterThan(200));
  });

  testWidgets('手绘多边形选区同样裁切笔迹', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.setSelectionPoints(const [
      Offset(8, 8),
      Offset(56, 8),
      Offset(32, 56),
    ]);
    controller.applyStroke(_line(const Offset(4, 40), const Offset(60, 40), size: 8));
    expect(await tester.runAsync(() => _alpha(controller, 32, 40)),
        greaterThan(100));
    expect(await tester.runAsync(() => _alpha(controller, 6, 40)), 0);
  });

  testWidgets('套索可以直接填充并可撤销', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.setSelection(const Rect.fromLTWH(8, 8, 32, 32));
    controller.fillSelection(color: const Color(0xFFFF0000));
    expect(await tester.runAsync(() => _alpha(controller, 16, 16)),
        greaterThan(200));
    expect(await tester.runAsync(() => _alpha(controller, 50, 50)), 0);
    controller.undo();
    expect(await tester.runAsync(() => _alpha(controller, 16, 16)), 0);
  });

  test('椭圆选区用多边形近似且包含中心', () {
    const rect = Rect.fromLTWH(10, 20, 100, 60);
    final points = ellipseSelectionPoints(rect);
    expect(points.length, 64);
    final region = SelectionRegion.points(points);
    expect(region.contains(rect.center), isTrue);
    expect(region.contains(const Offset(8, 8)), isFalse);
    // 圆上的点落在矩形边界附近
    expect(region.rect.left, closeTo(rect.left, 1));
    expect(region.rect.right, closeTo(rect.right, 1));
  });

  test('反选包含区域取反', () {
    final region = SelectionRegion(const Rect.fromLTWH(0, 0, 10, 10));
    final inverted =
        SelectionRegion(region.rect, inverted: true);
    expect(region.contains(const Offset(5, 5)), isTrue);
    expect(inverted.contains(const Offset(5, 5)), isFalse);
    expect(inverted.contains(const Offset(50, 50)), isTrue);
  });

  testWidgets('选区与正片叠底随文档保存', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.setSelection(const Rect.fromLTWH(8, 8, 20, 20));
    controller.applyStroke(_line(const Offset(10, 18), const Offset(40, 18)));
    controller.setLayerBlend(controller.activeLayer!.id, LayerBlend.screen);
    controller.eraseSelection();

    final bytes = await tester.runAsync(
      () => DocumentCodec.encode(controller, name: 'sel'),
    );
    final decoded = await tester.runAsync(() => DocumentCodec.decode(bytes!));
    final layer = decoded!.layers[1];
    expect(layer.blend, LayerBlend.screen);
    expect(layer.ops.whereType<EraseRegionOp>(), hasLength(1));
    final stroke = layer.ops.whereType<StrokeOp>().single;
    expect(stroke.clip, isNotNull);
  });
}
