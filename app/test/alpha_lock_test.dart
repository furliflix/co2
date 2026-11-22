import 'dart:ui';

import 'package:co2/paint/document/document_codec.dart';
import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/layer.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

const _black = Color(0xFF000000);

Stroke _line(Offset from, Offset to, {double size = 16}) {
  final stroke = Stroke(
    brush: Brush(type: BrushType.pen, size: size, color: _black),
  );
  stroke.add(from, 1);
  stroke.add(to, 1);
  return stroke;
}

Future<int> _alphaAt(PaintLayer layer, Size size, int x, int y) async {
  final picture = layer.picture(size);
  final image = await picture.toImage(size.width.round(), size.height.round());
  final data = await image.toByteData(format: ImageByteFormat.rawRgba);
  image.dispose();
  return data!.getUint8((y * size.width.round() + x) * 4 + 3);
}

void main() {
  testWidgets('Alpha 锁定后笔迹不会画出新的透明度', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(_line(const Offset(16, 16), const Offset(16, 48), size: 20));
    expect(
      await tester.runAsync(
        () => _alphaAt(controller.activeLayer!, controller.canvasSize, 16, 32),
      ),
      greaterThan(200),
    );

    controller.setAlphaLock(controller.activeLayer!.id, true);
    controller.applyStroke(_line(const Offset(0, 32), const Offset(63, 32), size: 12));

    // 已有像素上：笔画生效
    expect(
      await tester.runAsync(
        () => _alphaAt(controller.activeLayer!, controller.canvasSize, 16, 32),
      ),
      greaterThan(200),
    );
    // 空白处：被锁定挡掉
    expect(
      await tester.runAsync(
        () => _alphaAt(controller.activeLayer!, controller.canvasSize, 56, 32),
      ),
      0,
    );
  });

  testWidgets('Alpha 锁定状态与锁定笔迹能随文档保存', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(_line(const Offset(16, 16), const Offset(16, 48), size: 20));
    controller.setAlphaLock(controller.activeLayer!.id, true);
    controller.applyStroke(_line(const Offset(0, 32), const Offset(63, 32), size: 12));

    final bytes = await tester.runAsync(
      () => DocumentCodec.encode(controller, name: 'alpha'),
    );
    final decoded = await tester.runAsync(() => DocumentCodec.decode(bytes!));

    final layer = decoded!.layers[1];
    expect(layer.alphaLock, isTrue);
    expect(
      await tester.runAsync(
        () => _alphaAt(layer, decoded.canvasSize, 56, 32),
      ),
      0,
    );
  });
}
