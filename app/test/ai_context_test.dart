import 'dart:ui';

import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AI 上下文只含坐标和图层参数，不含像素', () {
    final controller = PaintController(canvasSize: const Size(100, 80));
    controller.applyStroke(Stroke.fromPoints(
      brush: const Brush(type: BrushType.pen, size: 12),
      points: const [
        StrokePoint(Offset(10, 20), 0.4),
        StrokePoint(Offset(80, 50), 0.9),
      ],
    ));
    controller.setSelection(const Rect.fromLTWH(8, 8, 40, 40));
    final context = controller.aiContext();
    expect(context['source'], 'vector-coordinates');
    expect(context['layers'], isNotEmpty);
    expect(context['selection'], isNotNull);
    final encoded = context.toString();
    expect(encoded, contains('points'));
    expect(encoded, isNot(contains('iVBOR')));
    expect(context.containsKey('pixels'), isFalse);
  });
}
