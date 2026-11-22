import 'package:co2/paint/document/document_codec.dart';
import 'package:co2/paint/engine/paint_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:co2/ui_kit.dart';

void main() {
  testWidgets('新建组把当前图层收进去并随文档保存', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.addGroup();
    expect(controller.groups, hasLength(1));
    expect(controller.activeLayer!.groupId, controller.groups.first.id);

    final bytes = await tester.runAsync(
      () => DocumentCodec.encode(controller, name: 'g'),
    );
    final decoded = await tester.runAsync(() => DocumentCodec.decode(bytes!));
    expect(decoded!.groups, hasLength(1));
    expect(decoded.layers[1].groupId, decoded.groups.first.id);
    final restored = PaintController.fromDecoded(decoded);
    expect(restored.groupById(restored.activeLayer!.groupId), isNotNull);
    restored.dispose();
  });
}
