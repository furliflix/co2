import 'dart:ui';

import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/brush_settings.dart';
import 'package:co2/paint/model/custom_brush.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Image> _tip(WidgetTester tester) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawCircle(
    const Offset(24, 24),
    18,
    Paint()..color = const Color(0xFF000000),
  );
  final picture = recorder.endRecording();
  final image = await tester.runAsync(() => picture.toImage(48, 48));
  picture.dispose();
  return image!;
}

void main() {
  testWidgets('.co2p 能保存和读回位图笔尖与手感', (tester) async {
    final image = await _tip(tester);
    final brush = CustomBrush(
      id: 'test-brush',
      name: '我的石头笔',
      type: BrushType.custom,
      settings: const BrushSettings(
        spacing: 1.4,
        hardness: 0.7,
        flow: 0.8,
        pressureOpacity: 0.6,
        grain: 0.9,
        clump: 0.5,
        seed: 42,
      ),
      size: 36,
      opacity: 0.9,
      tip: BrushTip(
        id: 'tip-test',
        name: '我的石头笔',
        image: image,
        sourceSize: 48,
        spacing: 0.12,
      ),
    );

    final bytes = await tester.runAsync(() => CustomBrushCodec.encode(brush));
    final decoded = await tester.runAsync(
      () => CustomBrushCodec.decode(bytes!),
    );
    expect(decoded!.name, '我的石头笔');
    expect(decoded.type, BrushType.custom);
    expect(decoded.tip, isNotNull);
    expect(decoded.tip!.image.width, 48);
    expect(decoded.settings.grain, 0.9);
    expect(decoded.settings.seed, 42);
    expect(decoded.size, 36);
  });

  testWidgets('选区能截取成笔尖', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(
      Stroke(brush: const Brush(type: BrushType.pen, size: 18))
        ..add(const Offset(20, 32), 1)
        ..add(const Offset(44, 32), 1),
    );
    controller.setSelection(const Rect.fromLTWH(14, 18, 36, 28));
    final tip = await tester.runAsync(() => controller.captureBrushTip());
    expect(tip, isNotNull);
    expect(tip!.width, greaterThan(2));
    expect(tip.height, greaterThan(2));
    tip.dispose();
  });
}
