import 'dart:ui';

import 'package:co2/paint/document/document_codec.dart';
import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/fill_mode.dart';
import 'package:co2/paint/model/layer_op.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('渐变写入图层并可撤销', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.setBrush(controller.brush.copyWith(color: const Color(0xFFFF0000)));
    controller.setFillMode(FillMode.linear);
    controller.addGradient(const Offset(4, 32), const Offset(60, 32));
    final layer = controller.activeLayer!;
    expect(layer.ops.single, isA<GradientOp>());

    controller.undo();
    expect(layer.ops, isEmpty);
  });

  testWidgets('渐变随文档保存', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.setBrush(controller.brush.copyWith(color: const Color(0xFF00FF00)));
    controller.setFillMode(FillMode.radial);
    controller.addGradient(const Offset(32, 32), const Offset(56, 32));

    final bytes = await tester.runAsync(
      () => DocumentCodec.encode(controller, name: 'grad'),
    );
    final decoded = await tester.runAsync(() => DocumentCodec.decode(bytes!));
    final op = decoded!.layers[1].ops.single as GradientOp;
    expect(op.radial, isTrue);
    expect(op.color.toARGB32(), const Color(0xFF00FF00).toARGB32());
    expect(op.end.dx, closeTo(56, 0.01));
  });
}
