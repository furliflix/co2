import 'dart:ui';

import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/brush_settings.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:co2/paint/document/document_codec.dart';
import 'package:flutter_test/flutter_test.dart';

Future<int> _alphaAtCenter(PaintController controller) async {
  final size = controller.canvasSize;
  final picture = controller.activeLayer!.picture(size);
  final image = await picture.toImage(size.width.round(), size.height.round());
  final data = await image.toByteData(format: ImageByteFormat.rawRgba);
  image.dispose();
  final center = (32 * size.width.round() + 32) * 4 + 3;
  return data!.getUint8(center);
}

void main() {
  testWidgets('高度图打开文档后重建', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    final stroke = Stroke(
      brush: Brush(
        type: BrushType.thick,
        size: 20,
        color: const Color(0xFF000000),
        settings: BrushSettings.defaultsFor(BrushType.thick),
      ),
    );
    stroke.add(const Offset(8, 32), 1);
    stroke.add(const Offset(56, 32), 1);
    controller.applyStroke(stroke);
    final bytes = await tester.runAsync(
      () => DocumentCodec.encode(controller, name: 'h'),
    );
    final decoded = await tester.runAsync(() => DocumentCodec.decode(bytes!));
    final restored = PaintController.fromDecoded(decoded!);
    expect(restored.activeLayer!.height, isNotNull);
    restored.dispose();

    controller.undo();
    expect(controller.activeLayer!.height, isNull);
    controller.redo();
    expect(controller.activeLayer!.height, isNotNull);
  });

  testWidgets('厚涂落笔会生成高度图', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    final stroke = Stroke(
      brush: Brush(
        type: BrushType.thick,
        size: 20,
        color: const Color(0xFF000000),
        settings: BrushSettings.defaultsFor(BrushType.thick),
      ),
    );
    stroke.add(const Offset(8, 32), 1);
    stroke.add(const Offset(56, 32), 1);
    controller.applyStroke(stroke);
    expect(controller.activeLayer!.height, isNotNull);
    controller.dispose();
  });

  for (final type in [
    BrushType.willow,
    BrushType.thick,
    BrushType.liner,
    BrushType.bristle,
    BrushType.splatter,
    BrushType.gouache,
  ]) {
    testWidgets('${type.name} 笔迹能画出像素', (tester) async {
      final controller = PaintController(canvasSize: const Size(64, 64));
      final stroke = Stroke(
        brush: Brush(
          type: type,
          size: 20,
          color: const Color(0xFF000000),
          settings: BrushSettings.defaultsFor(type),
        ),
      );
      stroke.add(const Offset(8, 32), 1);
      stroke.add(const Offset(56, 32), 1);
      controller.applyStroke(stroke);
      expect(
        await tester.runAsync(() => _alphaAtCenter(controller)),
        greaterThan(50),
      );
    });
  }
}

void heightTests() {}
