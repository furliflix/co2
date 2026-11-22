import 'dart:ui';

import 'package:co2/paint/document/document_codec.dart';
import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/brush_settings.dart';
import 'package:co2/paint/model/document_effects.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:co2/paint/model/layer_op.dart';
import 'package:co2/paint/model/symmetry.dart';
import 'package:flutter_test/flutter_test.dart';

const _black = Color(0xFF000000);

Stroke _line(Offset from, Offset to, {double size = 16, Brush? brush}) {
  final stroke = Stroke(
    brush: brush ?? Brush(type: BrushType.pen, size: size, color: _black),
  );
  stroke.add(from, 1);
  stroke.add(to, 1);
  return stroke;
}

void main() {
  testWidgets('文档编解码往返保真', (tester) async {
    final controller = PaintController(canvasSize: const Size(120, 90));
    controller.applyStroke(_line(const Offset(10, 30), const Offset(110, 30)));
    await tester.runAsync(() => controller.fillAt(
          const Offset(60, 70),
          color: const Color(0xFF3366FF),
          tolerance: 0.1,
        ));

    // 蒙版 + 蒙版里的一笔
    final first = controller.activeLayer!;
    controller.toggleMaskEditing(first.id);
    controller.applyStroke(_line(const Offset(60, 10), const Offset(60, 80)));

    // 第二个图层：对称笔迹（带自定义手感）
    controller.setBrush(controller.brush.copyWith(
      settings: const BrushSettings(
        spacing: 1.8,
        hardness: 0.4,
        flow: 0.7,
        taper: 0.2,
      ),
    ));
    controller.addLayer();
    controller.setSymmetry(const Symmetry(mode: SymmetryMode.vertical));
    controller.applyStroke(_line(
      const Offset(20, 20),
      const Offset(40, 20),
      brush: controller.brush,
    ));

    controller.setEffects(const DocumentEffects(
      brightness: 0.2,
      saturation: -0.4,
      lightOn: true,
      lightAngle: 90,
      temperature: 0.5,
      lightBlend: LightBlend.screen,
    ));

    final bytes = (await tester.runAsync(
      () => DocumentCodec.encode(controller, name: '测试作品'),
    ))!;
    final decoded = (await tester.runAsync(
      () => DocumentCodec.decode(bytes),
    ))!;

    expect(decoded.name, '测试作品');
    expect(decoded.canvasSize, const Size(120, 90));
    expect(decoded.layers, hasLength(3));

    final paintLayer = decoded.layers[1];
    expect(paintLayer.mask, isNotNull);
    expect(paintLayer.ops.whereType<ImageOp>(), hasLength(1));
    expect(paintLayer.ops.whereType<StrokeOp>(), hasLength(1));

    final symmetrical = decoded.layers[2].ops.whereType<StrokeOp>().single;
    expect(symmetrical.symmetry.mode, SymmetryMode.vertical);

    expect(decoded.effects.brightness, 0.2);
    expect(decoded.effects.saturation, -0.4);
    expect(decoded.effects.lightOn, isTrue);
    expect(decoded.effects.lightAngle, 90);
    expect(decoded.effects.lightBlend, LightBlend.screen);

    final strokeWithSettings = decoded.layers[2]
        .ops
        .whereType<StrokeOp>()
        .single
        .stroke
        .brush
        .settings;
    expect(strokeWithSettings.spacing, 1.8);
    expect(strokeWithSettings.hardness, 0.4);
    expect(strokeWithSettings.flow, 0.7);
    expect(strokeWithSettings.taper, 0.2);

    // 用解出的文档重建，采样颜色要和原文档一致
    final restored = PaintController.fromDecoded(decoded);
    final before = (await tester.runAsync(
      () => controller.sampleAt(const Offset(30, 60)),
    ))!;
    final after = (await tester.runAsync(
      () => restored.sampleAt(const Offset(30, 60)),
    ))!;
    expect(after.r, closeTo(before.r, 0.03));
    expect(after.g, closeTo(before.g, 0.03));
    expect(after.b, closeTo(before.b, 0.03));

    controller.dispose();
    restored.dispose();
  });
}
