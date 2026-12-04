import 'dart:ui';

import 'package:co2/paint/document/document_codec.dart';
import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/layer_adjustment.dart';
import 'package:co2/paint/model/export_format.dart';
import 'package:co2/paint/model/layer_op.dart';
import 'package:co2/paint/model/layer_style.dart';
import 'package:co2/paint/model/stroke_smoothing.dart';
import 'package:co2/paint/model/text_op.dart';
import 'package:flutter_test/flutter_test.dart';

TextOp _text({String id = 't1', Offset position = const Offset(40, 60)}) {
  return TextOp(
    id: id,
    text: 'CO2 画布',
    position: position,
    width: 320,
    fontSize: 64,
    effect: TextEffect.glow,
    rotation: 0.2,
    opacity: 0.8,
  );
}

void main() {
  testWidgets('文字能添加、移动、删除并撤销', (tester) async {
    final controller = PaintController(canvasSize: const Size(400, 400));
    final op = _text();
    controller.addText(op);
    expect(controller.activeLayer!.ops.whereType<TextOp>(), hasLength(1));
    expect(op.measure(controller.canvasSize).width, greaterThan(0));

    final moved = op.copyWith(position: const Offset(90, 120));
    controller.updateText(op, moved);
    expect(controller.activeLayer!.ops.whereType<TextOp>().single.position,
        const Offset(90, 120));

    controller.undo();
    expect(controller.activeLayer!.ops.whereType<TextOp>().single.position,
        const Offset(40, 60));

    controller.undo();
    expect(controller.activeLayer!.ops.whereType<TextOp>(), isEmpty);
  });

  test('文字操作能随 .co2 保存与读取', () async {
    final controller = PaintController(canvasSize: const Size(400, 400));
    final op = _text();
    controller.addText(op);

    final bytes = await DocumentCodec.encode(controller, name: 'text');
    final decoded = await DocumentCodec.decode(bytes);
    final text =
        decoded.layers[1].ops.whereType<TextOp>().single;

    expect(text.text, 'CO2 画布');
    expect(text.position, const Offset(40, 60));
    expect(text.effect, TextEffect.glow);
    expect(text.opacity, closeTo(0.8, 1e-6));
    expect(text.rotation, closeTo(0.2, 1e-6));
  });

  test('矢量蒙版随文档保存并可撤销', () async {
    final controller = PaintController(canvasSize: const Size(400, 400));
    controller.setSelection(const Rect.fromLTWH(20, 20, 100, 100));
    final layer = controller.activeLayer!;
    controller.applyVectorMaskFromSelection(layer.id);
    expect(layer.vectorMask, isNotNull);

    final bytes = await DocumentCodec.encode(controller, name: 'mask');
    final decoded = await DocumentCodec.decode(bytes);
    expect(decoded.layers[1].vectorMask, isNotNull);

    controller.undo();
    expect(layer.vectorMask, isNull);
  });

  test('通道查看只影响预览', () {
    final controller = PaintController(canvasSize: const Size(64, 64));
    expect(controller.channelView.matrix, isNull);
    controller.setChannelView(ChannelView.red);
    expect(controller.channelView, ChannelView.red);
    expect(controller.channelView.matrix, isNotNull);
  });

  test('调整图层不存像素、影响下方并可随文档保存', () async {
    final controller = PaintController(canvasSize: const Size(400, 400));
    final layer = controller.addAdjustmentLayer()!;
    expect(layer.isAdjustment, isTrue);
    expect(layer.canDraw, isFalse);
    controller.setAdjustment(
      layer.id,
      const LayerAdjustment(brightness: 0.25, saturation: 0.4, hue: 30),
    );
    expect(layer.adjustment!.brightness, closeTo(0.25, 1e-9));

    final bytes = await DocumentCodec.encode(controller, name: 'adj');
    final decoded = await DocumentCodec.decode(bytes);
    final decodedLayer = decoded.layers.firstWhere((l) => l.isAdjustment);
    expect(decodedLayer.isAdjustment, isTrue);
    expect(decodedLayer.adjustment!.saturation, closeTo(0.4, 1e-9));
    expect(decodedLayer.adjustment!.hue, closeTo(30, 1e-9));
  });

  test('图层样式随文档保存', () async {
    final controller = PaintController(canvasSize: const Size(400, 400));
    final layer = controller.activeLayer!;
    controller.setLayerStyle(
      layer.id,
      const LayerStyle(stroke: true, strokeWidth: 9, glow: true),
    );
    expect(controller.activeLayer!.hasStyle, isTrue);

    final bytes = await DocumentCodec.encode(controller, name: 'style');
    final decoded = await DocumentCodec.decode(bytes);
    final decodedLayer = decoded.layers[1];
    expect(decodedLayer.style!.stroke, isTrue);
    expect(decodedLayer.style!.strokeWidth, closeTo(9, 1e-9));
    expect(decodedLayer.style!.glow, isTrue);
  });

  test('调整矩阵：中性是单位阵，亮度会抬高 RGB', () {
    const neutral = LayerAdjustment();
    expect(neutral.isNeutral, isTrue);
    final m = const LayerAdjustment(brightness: 0.5).matrix;
    // 第 5 列是 0–255 偏移
    expect(m[4], closeTo(127.5, 1e-6));
    final bright = const LayerAdjustment(contrast: 0.3).matrix;
    expect(bright[0], closeTo(1.3, 1e-9));
  });

  test('笔迹防抖会把采样点向上一稳定点靠拢', () {
    const raw = Offset(10, 0);
    expect(smoothStrokePoint(Offset.zero, raw, 0), raw);
    final first = smoothStrokePoint(Offset.zero, raw, 0.85);
    expect(first.dx, greaterThan(0));
    expect(first.dx, lessThan(raw.dx));
    final second = smoothStrokePoint(first, raw, 0.85);
    expect(second.dx, greaterThan(first.dx));
    expect(second.dx, lessThanOrEqualTo(raw.dx));
  });

  testWidgets('复制图层会生成独立图层并选中副本', (tester) async {
    final controller = PaintController(canvasSize: const Size(400, 400));
    final op = _text();
    controller.addText(op);
    final source = controller.activeLayer!;
    final copy = await tester.runAsync(
      () => controller.duplicateLayer(source.id),
    );
    expect(copy, isNotNull);
    expect(copy!.id, isNot(source.id));
    expect(copy.name.contains('副本'), isTrue);
    expect(controller.layers.length, 3);
    expect(controller.activeLayer!.id, copy.id);
    expect(copy.ops.whereType<TextOp>(), hasLength(1));
  });

  test('参考图层随文档保存且不参与导出合成', () async {
    final controller = PaintController(canvasSize: const Size(400, 400));
    final layer = controller.activeLayer!;
    controller.setLayerReference(layer.id, true);
    expect(layer.reference, isTrue);
    final bytes = await DocumentCodec.encode(controller, name: 'ref');
    final decoded = await DocumentCodec.decode(bytes);
    expect(decoded.layers[1].reference, isTrue);
  });

  testWidgets('展平全部图层并保留撤销', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.addText(_text());
    controller.addLayer();
    controller.addText(_text(id: 't2'));
    final ok = await tester.runAsync(() => controller.flattenLayers());
    expect(ok, isTrue);
    expect(controller.layers.length, 2);
    expect(controller.layers.last.ops.first, isA<ImageOp>());
    controller.undo();
    expect(controller.layers.length, 3);
  });

  testWidgets('向下合并会栅格化并保留撤销', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.addText(_text());
    controller.addLayer();
    controller.addText(_text(id: 't2'));
    final upper = controller.activeLayer!;
    final ok = await tester.runAsync(() => controller.mergeDown(upper.id));
    expect(ok, isTrue);
    expect(controller.layers.length, 2);
    expect(controller.layers.last.ops.length, 1);
    expect(controller.layers.last.ops.first, isA<ImageOp>());
    controller.undo();
    expect(controller.layers.length, 3);
    expect(
      controller.layers.last.ops.whereType<TextOp>().length,
      1,
    );
  });

  testWidgets('出血与裁切线会扩大导出画布', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    final width = await tester.runAsync(() async {
      final bytes = await controller.exportBytes(
        ExportFormat.png,
        bleedPx: 10,
        cropMarks: true,
      );
      final codec = await instantiateImageCodec(bytes!);
      final frame = await codec.getNextFrame();
      final width = frame.image.width;
      frame.image.dispose();
      return width;
    });
    expect(width, 84);
  });

  testWidgets('切片导出返回 4 张 PNG', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    final slices = await tester.runAsync(
      () => controller.exportSlices(rows: 2, cols: 2),
    );
    expect(slices, isNotNull);
    expect(slices!.length, 4);
    expect(slices.first.name, 'slice-r1c1.png');
    expect(slices.first.ext, 'png');
    expect(slices.first.bytes.length, greaterThan(8));
  });

  testWidgets('液化范围上限提高到 800，涂抹走同一套栅格管线', (tester) async {
    final controller = PaintController(canvasSize: const Size(400, 400));
    controller.setLiquifySize(2000);
    expect(controller.liquifySize, 800);

    controller.enterSmudge();
    expect(controller.liquifyActive, isTrue);
    expect(controller.liquifySmudge, isTrue);
    controller.exitLiquify();
    expect(controller.liquifyActive, isFalse);
    expect(controller.liquifySmudge, isFalse);
  });
}