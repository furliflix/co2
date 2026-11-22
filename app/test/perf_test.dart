import 'dart:ui';

import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('笔迹简化保留端点并减少点数', () {
    final stroke = Stroke(
      brush: Brush(type: BrushType.pen, size: 12, color: const Color(0xFF000000)),
    );
    for (final point in const [
      Offset(0, 0),
      Offset(10, 0.2),
      Offset(20, 0),
      Offset(30, 0.1),
      Offset(40, 0),
      Offset(50, 6),
      Offset(60, 0),
    ]) {
      stroke.add(point, 1);
    }
    final simplified = stroke.simplified(1.5);
    expect(simplified.pointCount, lessThan(stroke.pointCount));
    expect(simplified.points.first.position, stroke.points.first.position);
    expect(simplified.points.last.position, stroke.points.last.position);
    expect(simplified.brush.size, 12);
  });
}
