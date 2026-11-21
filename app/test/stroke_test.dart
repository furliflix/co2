
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('稀疏事件按固定间距插值，采样点足够密', () {
    final stroke = Stroke(brush: const Brush(size: 8));
    stroke.add(const Offset(0, 0), 1);
    stroke.add(const Offset(120, 0), 1);

    expect(stroke.pointCount, greaterThan(50));
  });

  test('包围盒覆盖所有点并留出笔宽', () {
    final stroke = Stroke(brush: const Brush(size: 20));
    stroke.add(const Offset(50, 50), 1);
    stroke.add(const Offset(100, 50), 1);

    final bounds = stroke.bounds;
    expect(bounds.left, lessThan(50 - 10));
    expect(bounds.right, greaterThan(100 + 10));
    expect(bounds.contains(const Offset(75, 50)), isTrue);
  });

  test('空笔迹包围盒不被使用', () {
    final stroke = Stroke(brush: const Brush(size: 10));
    expect(stroke.isEmpty, isTrue);
    expect(stroke.pointCount, 0);
  });
}
