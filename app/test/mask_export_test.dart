import 'dart:convert';

import 'dart:ui';

import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/export_format.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

const _black = Color(0xFF000000);

Stroke _line(Offset from, Offset to, {double size = 18, Brush? brush}) {
  final stroke = Stroke(
    brush: brush ?? Brush(type: BrushType.pen, size: size, color: _black),
  );
  stroke.add(from, 1);
  stroke.add(to, 1);
  return stroke;
}

void main() {
  testWidgets('蒙版里的画笔遮住内容，橡皮恢复', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(_line(const Offset(8, 32), const Offset(56, 32)));

    final solid = await tester.runAsync(
      () => controller.sampleAt(const Offset(32, 32)),
    );
    expect(solid!.r, lessThan(0.2), reason: '蒙版前应该是墨色');

    final layer = controller.activeLayer!;
    controller.toggleMaskEditing(layer.id);
    expect(controller.maskEditing, isTrue);

    // 画笔在蒙版上 = 遮住
    controller.applyStroke(_line(const Offset(32, 16), const Offset(32, 48)));
    final hidden = await tester.runAsync(
      () => controller.sampleAt(const Offset(32, 32)),
    );
    expect(hidden!.r, greaterThan(0.8), reason: '被蒙版遮住的地方应露出白纸');

    final visible = await tester.runAsync(
      () => controller.sampleAt(const Offset(12, 32)),
    );
    expect(visible!.r, lessThan(0.2), reason: '没被遮住的地方仍然是墨色');

    controller.dispose();
  });

  testWidgets('蒙版里的橡皮把遮住的地方恢复回来', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(_line(const Offset(8, 32), const Offset(56, 32)));
    final layer = controller.activeLayer!;
    controller.toggleMaskEditing(layer.id);

    controller.applyStroke(_line(const Offset(32, 16), const Offset(32, 48)));
    final hidden = await tester.runAsync(
      () => controller.sampleAt(const Offset(32, 32)),
    );
    expect(hidden!.r, greaterThan(0.8));

    // 蒙版里换橡皮 = 恢复（笔迹要用控制器的当前笔刷，和画布上一致）
    controller.setErase(true);
    controller.applyStroke(
      _line(
        const Offset(32, 16),
        const Offset(32, 48),
        brush: controller.brush,
      ),
    );
    final restored = await tester.runAsync(
      () => controller.sampleAt(const Offset(32, 32)),
    );
    expect(restored!.r, lessThan(0.2));

    controller.dispose();
  });

  testWidgets('撤销可以退回蒙版操作，也能退回「新建蒙版」', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(_line(const Offset(8, 32), const Offset(56, 32)));
    final layer = controller.activeLayer!;
    controller.toggleMaskEditing(layer.id);
    controller.applyStroke(_line(const Offset(32, 16), const Offset(32, 48)));

    controller.undo();
    final afterUndo = await tester.runAsync(
      () => controller.sampleAt(const Offset(32, 32)),
    );
    expect(afterUndo!.r, lessThan(0.2), reason: '撤销遮住后应恢复可见');

    controller.undo();
    expect(layer.mask, isNull);
    expect(controller.maskEditing, isFalse);

    controller.dispose();
  });

  testWidgets('四种导出格式的字节头正确', (tester) async {
    final controller = PaintController(canvasSize: const Size(32, 32));
    controller.applyStroke(_line(const Offset(4, 16), const Offset(28, 16)));

    final png = (await tester.runAsync(
      () => controller.exportBytes(ExportFormat.png),
    ))!;
    expect(png.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);

    final jpeg = (await tester.runAsync(
      () => controller.exportBytes(ExportFormat.jpeg),
    ))!;
    expect(jpeg[0], 0xFF);
    expect(jpeg[1], 0xD8);

    final tiff = (await tester.runAsync(
      () => controller.exportBytes(ExportFormat.tiff),
    ))!;
    // 小端 "II" 或大端 "MM"
    expect(tiff[0] == 0x49 || tiff[0] == 0x4D, isTrue);

    final svg = (await tester.runAsync(
      () => controller.exportBytes(ExportFormat.svg),
    ))!;
    final head = utf8.decode(svg.sublist(0, 4));
    expect(head, startsWith('<svg'));

    controller.dispose();
  });

  testWidgets('清空当前图层可以撤销', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(_line(const Offset(8, 32), const Offset(56, 32)));
    expect(controller.activeLayer!.content, isNotNull);

    controller.clearLayer();
    expect(controller.activeLayer!.content, isNull);
    expect(controller.canUndo, isTrue);

    controller.undo();
    expect(controller.activeLayer!.content, isNotNull);
    final sampled = await tester.runAsync(
      () => controller.sampleAt(const Offset(32, 32)),
    );
    expect(sampled!.r, lessThan(0.2));

    controller.dispose();
  });

  testWidgets('清空画布会清掉所有图层、蒙版和撤销历史', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(_line(const Offset(8, 32), const Offset(56, 32)));
    controller.addLayer();
    controller.applyStroke(_line(const Offset(8, 40), const Offset(56, 40)));
    controller.toggleMaskEditing(controller.activeLayer!.id);

    controller.clearCanvas();

    for (final layer in controller.layers) {
      expect(layer.content, isNull);
      expect(layer.mask, isNull);
    }
    expect(controller.canUndo, isFalse);
    expect(controller.canRedo, isFalse);
    expect(controller.maskEditing, isFalse);

    final sampled = await tester.runAsync(
      () => controller.sampleAt(const Offset(32, 36)),
    );
    expect(sampled!.r, greaterThan(0.9), reason: '清空后应只剩白纸');

    controller.dispose();
  });
}
