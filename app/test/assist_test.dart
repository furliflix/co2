import 'dart:typed_data';
import 'dart:ui';

import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/perspective.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:co2/paint/model/symmetry.dart';
import 'package:flutter_test/flutter_test.dart';

const _black = Color(0xFF000000);

Future<Uint8List> _render(
  Stroke stroke, {
  int size = 100,
  Symmetry symmetry = const Symmetry(),
}) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  stroke.paint(
    canvas,
    symmetry: symmetry,
    documentSize: Size(size.toDouble(), size.toDouble()),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(size, size);
  picture.dispose();
  final data = await image.toByteData(format: ImageByteFormat.rawRgba);
  image.dispose();
  return data!.buffer.asUint8List();
}

int _lum(Uint8List pixels, int width, int x, int y) {
  final offset = (y * width + x) * 4;
  return (pixels[offset] + pixels[offset + 1] + pixels[offset + 2]) ~/ 3;
}

void main() {
  testWidgets('左右对称在另一侧画出镜像', (tester) async {
    final stroke = Stroke(
      brush: const Brush(type: BrushType.pen, size: 10, color: _black),
    );
    stroke.add(const Offset(20, 50), 1);
    stroke.add(const Offset(30, 50), 1);

    final pixels = (await tester.runAsync(
      () => _render(stroke, symmetry: const Symmetry(mode: SymmetryMode.vertical)),
    ))!;

    expect(_lum(pixels, 100, 25, 50), lessThan(80));
    expect(_lum(pixels, 100, 75, 50), lessThan(80));
    expect(_lum(pixels, 100, 50, 50), greaterThan(200));
  });

  testWidgets('径向对称把一笔复制成四份', (tester) async {
    final stroke = Stroke(
      brush: const Brush(type: BrushType.pen, size: 8, color: _black),
    );
    stroke.add(const Offset(20, 50), 1);
    stroke.add(const Offset(30, 50), 1);

    final pixels = (await tester.runAsync(
      () => _render(
        stroke,
        symmetry: const Symmetry(mode: SymmetryMode.radial, segments: 4),
      ),
    ))!;

    expect(_lum(pixels, 100, 25, 50), lessThan(80));
    expect(_lum(pixels, 100, 75, 50), lessThan(80));
    expect(_lum(pixels, 100, 50, 25), lessThan(80));
    expect(_lum(pixels, 100, 50, 75), lessThan(80));
  });

  test('一点透视的消失点在画布中上方', () {
    const guide = PerspectiveGuide(mode: PerspectiveMode.onePoint);
    final points = guide.vanishingPoints(const Size(100, 100));
    expect(points, hasLength(1));
    expect(points.single.dx, closeTo(50, 1e-9));
    expect(points.single.dy, closeTo(46, 1e-9));
  });

  test('吸附后的点落在起点与消失点的连线上', () {
    const guide = PerspectiveGuide(mode: PerspectiveMode.onePoint);
    const size = Size(100, 100);
    const start = Offset(20, 80);
    const current = Offset(35, 60);

    final direction = guide.directionFor(start, current, size);
    expect(direction, isNotNull);
    final snapped = guide.project(start, direction!, current);

    final vp = guide.vanishingPoints(size).single;
    final cross = (snapped.dx - start.dx) * (vp.dy - start.dy) -
        (snapped.dy - start.dy) * (vp.dx - start.dx);
    expect(cross.abs(), lessThan(1e-6));
  });

  test('两点透视按方向选择消失点', () {
    const guide = PerspectiveGuide(mode: PerspectiveMode.twoPoint);
    const size = Size(200, 200);
    const start = Offset(100, 100);

    final right = guide.directionFor(start, const Offset(140, 80), size)!;
    expect(right.dx, greaterThan(0));

    final left = guide.directionFor(start, const Offset(60, 80), size)!;
    expect(left.dx, lessThan(0));
  });

  test('笔迹投影到反方向时退回起点，不会穿过消失点', () {
    const guide = PerspectiveGuide(mode: PerspectiveMode.onePoint);
    const start = Offset(50, 90);
    final direction = guide.directionFor(
      start,
      const Offset(50, 80),
      const Size(100, 100),
    )!;
    final behind = guide.project(start, direction, const Offset(50, 99));
    expect(behind, start);
  });
}
