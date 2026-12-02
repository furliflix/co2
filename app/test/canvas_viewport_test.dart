import 'dart:ui';

import 'package:co2/paint/engine/canvas_viewport.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fit 把画布水平垂直居中，并留出呼吸边', () {
    final viewport = CanvasViewport();
    viewport.fit(const Size(400, 800), const Size(1000, 1000), notify: false);

    // min(400/1000, 800/1000) * 0.96
    expect(viewport.scale, closeTo(0.384, 1e-9));

    final rect = Rect.fromLTWH(
      viewport.offset.dx,
      viewport.offset.dy,
      1000 * viewport.scale,
      1000 * viewport.scale,
    );
    expect(rect.center.dx, closeTo(200, 1e-6));
    expect(rect.center.dy, closeTo(400, 1e-6));
  });

  test('缩放时锚点下方的画布内容保持不动', () {
    final viewport = CanvasViewport();
    viewport.fit(const Size(400, 800), const Size(1000, 1000), notify: false);

    const focal = Offset(120, 300);
    final before = viewport.toDocument(focal);

    viewport.transform(focal, 2.0, Offset.zero);

    final after = viewport.toDocument(focal);
    expect(after.dx, closeTo(before.dx, 1e-6));
    expect(after.dy, closeTo(before.dy, 1e-6));
  });

  test('缩放范围被限制在 0.2–8 之间', () {
    final viewport = CanvasViewport();
    viewport.fit(const Size(400, 800), const Size(1000, 1000), notify: false);

    viewport.transform(Offset.zero, 1000, Offset.zero);
    expect(viewport.scale, 8.0);

    viewport.transform(Offset.zero, 0.0001, Offset.zero);
    expect(viewport.scale, 0.2);
  });

  test('水平翻转后输入坐标仍然对得上', () {
    final viewport = CanvasViewport();
    viewport.fit(const Size(400, 800), const Size(1000, 1000), notify: false);
    viewport.toggleFlipX();
    expect(viewport.flipX, isTrue);
    final screen = Offset(
      viewport.offset.dx + 1000 * viewport.scale,
      viewport.offset.dy,
    );
    final doc = viewport.toDocument(screen);
    expect(doc.dx, closeTo(0, 1e-6));
    expect(doc.dy, closeTo(0, 1e-6));

    final focal = const Offset(120, 300);
    final before = viewport.toDocument(focal);
    viewport.transform(focal, 1.7, Offset.zero);
    final after = viewport.toDocument(focal);
    expect(after.dx, closeTo(before.dx, 1e-6));
    expect(after.dy, closeTo(before.dy, 1e-6));
  });

  test('平移直接作用于屏幕位移', () {
    final viewport = CanvasViewport();
    viewport.fit(const Size(400, 800), const Size(1000, 1000), notify: false);
    final before = viewport.offset;

    viewport.transform(Offset.zero, 1.0, const Offset(10, -5));

    expect(viewport.offset.dx, closeTo(before.dx + 10, 1e-9));
    expect(viewport.offset.dy, closeTo(before.dy - 5, 1e-9));
  });
}
