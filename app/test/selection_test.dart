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

  testWidgets('魔棒能选出与点击处相近的区域', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(
      _line(const Offset(12, 32), const Offset(52, 32), size: 24),
    );
    await tester.runAsync(
      () => controller.magicWandAt(const Offset(32, 32), tolerance: 0.3),
    );
    final region = controller.selection;
    expect(region, isNotNull);
    expect(region!.contains(const Offset(32, 32)), isTrue);
    expect(region.contains(const Offset(2, 2)), isFalse);
  });

  testWidgets('选区可以扩大和缩小', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.setSelection(const Rect.fromLTWH(20, 20, 20, 20));
    await tester.runAsync(() => controller.expandSelection(4));
    expect(controller.selection!.contains(const Offset(18, 30)), isTrue);
    await tester.runAsync(() => controller.contractSelection(8));
    expect(controller.selection!.contains(const Offset(22, 30)), isFalse);
    expect(controller.selection!.contains(const Offset(30, 30)), isTrue);
    await tester.runAsync(() => controller.smoothSelection());
    expect(controller.selection!.contains(const Offset(30, 30)), isTrue);
  });

  testWidgets('色彩范围能跨区域选中同色，魔棒只选连通块', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(_line(const Offset(8, 16), const Offset(56, 16), size: 8));
    controller.applyStroke(_line(const Offset(8, 48), const Offset(56, 48), size: 8));
    await tester.runAsync(
      () => controller.magicWandAt(const Offset(32, 16), tolerance: 0.2),
    );
    expect(controller.selection!.contains(const Offset(32, 16)), isTrue);
    expect(controller.selection!.contains(const Offset(32, 48)), isFalse);

    await tester.runAsync(
      () => controller.colorRangeAt(const Offset(32, 16), tolerance: 0.2),
    );
    expect(controller.selection!.contains(const Offset(32, 16)), isTrue);
    expect(controller.selection!.contains(const Offset(32, 48)), isTrue);
  });

  test('扫描段选区可判定包含并随 JSON 往返', () {
    final region = SelectionRegion.runs(
      const [Rect.fromLTWH(10, 10, 20, 1), Rect.fromLTWH(6, 11, 24, 1)],
      bounds: const Rect.fromLTWH(6, 10, 24, 2),
    );
    expect(region.contains(const Offset(15, 10)), isTrue);
    expect(region.contains(const Offset(8, 11)), isTrue);
    expect(region.contains(const Offset(2, 11)), isFalse);
    final decoded = SelectionRegion.fromJson(region.toJson());
    expect(decoded, isNotNull);
    expect(decoded!.contains(const Offset(15, 10)), isTrue);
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
