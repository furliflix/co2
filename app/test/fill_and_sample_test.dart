import 'dart:ui';

import 'package:co2/design/performance_prefs.dart';
import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/layer_op.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

Future<int> _alphaAt(PaintController controller, int x, int y) async {
  final size = controller.canvasSize;
  final image = controller.activeLayer!
      .picture(size)
      .toImageSync(size.width.round(), size.height.round());
  final data = await image.toByteData(format: ImageByteFormat.rawRgba);
  image.dispose();
  return data!.getUint8((y * size.width.round() + x) * 4 + 3);
}

Image _gapBarrier() {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  final paint = Paint()..color = const Color(0xFF000000);
  // x=32 的竖线，中间留 2px 缺口。
  canvas.drawRect(const Rect.fromLTWH(31, 0, 2, 30), paint);
  canvas.drawRect(const Rect.fromLTWH(31, 32, 2, 32), paint);
  final picture = recorder.endRecording();
  final image = picture.toImageSync(64, 64);
  picture.dispose();
  return image;
}

void main() {
  testWidgets('缝隙检测能挡住小缺口泄漏', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.activeLayer!.addOp(ImageOp(_gapBarrier()));

    PerformancePrefs.fillGap.value = false;
    await tester.runAsync(() => controller.fillAt(
          const Offset(10, 32),
          color: const Color(0xFFFF0000),
          tolerance: 0.1,
        ));
    expect(await tester.runAsync(() => _alphaAt(controller, 50, 32)),
        greaterThan(0));

    final blocked = PaintController(canvasSize: const Size(64, 64));
    blocked.activeLayer!.addOp(ImageOp(_gapBarrier()));
    PerformancePrefs.fillGap.value = true;
    await tester.runAsync(() => blocked.fillAt(
          const Offset(10, 32),
          color: const Color(0xFFFF0000),
          tolerance: 0.1,
        ));
    expect(await tester.runAsync(() => _alphaAt(blocked, 50, 32)), 0);
    PerformancePrefs.fillGap.value = true;
  });

  testWidgets('吸管默认取合并色，可切回当前图层', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    final stroke = Stroke(brush: const Brush(type: BrushType.pen, size: 20, color: Color(0xFFFF0000)))
      ..add(const Offset(16, 16), 1)
      ..add(const Offset(48, 16), 1);
    controller.applyStroke(stroke);
    controller.addLayer();

    PerformancePrefs.sampleMerged.value = true;
    final merged =
        await tester.runAsync(() => controller.sampleAt(const Offset(32, 16)));
    expect(merged, isNotNull);
    expect(merged!.r, greaterThan(0.5));

    PerformancePrefs.sampleMerged.value = false;
    final layerOnly =
        await tester.runAsync(() => controller.sampleAt(const Offset(32, 16)));
    expect(layerOnly, isNull);
    PerformancePrefs.sampleMerged.value = true;
  });
}
