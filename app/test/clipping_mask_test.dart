import 'dart:ui';

import 'package:co2/paint/document/document_codec.dart';
import 'package:co2/paint/engine/paint_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('剪贴蒙版开关随文档保存', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    final layer = controller.activeLayer!;
    expect(layer.clipping, isFalse);

    controller.setLayerClipping(layer.id, true);
    expect(layer.clipping, isTrue);

    final bytes = await tester.runAsync(
      () => DocumentCodec.encode(controller, name: 'clip'),
    );
    final decoded = await tester.runAsync(() => DocumentCodec.decode(bytes!));

    expect(decoded!.layers[1].clipping, isTrue);
  });
}
