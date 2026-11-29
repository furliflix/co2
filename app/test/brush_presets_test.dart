import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/brush_presets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:co2/ui_kit.dart';

void main() {
  test('预设覆盖所有分类且类型完整', () {
    expect(brushPresets, isNotEmpty);
    for (final category in BrushCategory.values) {
      expect(brushPresets.any((p) => p.category == category), isTrue);
    }
    expect(brushPresets.map((p) => p.type).toSet().length,
        greaterThanOrEqualTo(10));
    expect(brushPresets.length, greaterThanOrEqualTo(200));
    expect(brushPresets.map((p) => p.name).toSet().length, brushPresets.length);
    expect(brushPresets.any((p) => p.type == BrushType.nature), isTrue);
    expect(brushPresets.any((p) => p.type == BrushType.impasto), isTrue);
  });

  test('应用预设会写入类型、手感与尺寸', () {
    final controller = PaintController(canvasSize: const Size(64, 64));
    final preset = brushPresets.firstWhere((p) => p.type == BrushType.thick);
    controller.applyPreset(preset);
    expect(controller.brush.type, BrushType.thick);
    expect(controller.brush.size, preset.size);
    expect(controller.brush.settings.height, preset.settings.height);
  });
}
