import 'dart:typed_data';
import 'dart:ui';

import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/brush_settings.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

const _black = Color(0xFF000000);

Future<Uint8List> _render(
  Stroke stroke, {
  int width = 120,
  int height = 80,
}) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  stroke.paint(canvas);
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  final data = await image.toByteData(format: ImageByteFormat.rawRgba);
  image.dispose();
  return data!.buffer.asUint8List();
}

int _luminance(Uint8List pixels, int width, int x, int y) {
  final offset = (y * width + x) * 4;
  return (pixels[offset] + pixels[offset + 1] + pixels[offset + 2]) ~/ 3;
}

void main() {
  testWidgets('四种笔尖都能在画布上留下墨迹', (tester) async {
    for (final type in [
      BrushType.pen,
      BrushType.pencil,
      BrushType.calligraphy,
      BrushType.brush,
    ]) {
      final stroke = Stroke(brush: Brush(type: type, size: 16, color: _black));
      for (var x = 20.0; x <= 100; x += 4) {
        stroke.add(Offset(x, 40), 1);
      }
      final pixels = (await tester.runAsync(() => _render(stroke)))!;
      expect(
        _luminance(pixels, 120, 60, 40),
        lessThan(140),
        reason: '${type.name} 应该在中线上留下深色',
      );
    }
  });

  testWidgets('低不透明度的软刷不会在重叠处叠成不透明', (tester) async {
    final stroke = Stroke(
      brush: const Brush(
        type: BrushType.brush,
        size: 24,
        opacity: 0.2,
        color: _black,
      ),
    );
    for (var x = 20.0; x <= 100; x += 2) {
      stroke.add(Offset(x, 40), 1);
    }
    final pixels = (await tester.runAsync(() => _render(stroke)))!;
    // 20% 黑压在白纸上：中线亮度应该在 190 以上，而不是被相邻印章叠到近黑。
    expect(_luminance(pixels, 120, 60, 40), greaterThan(180));
  });

  testWidgets('橡皮擦除后该处变透明，角落保留', (tester) async {
    final pixels = (await tester.runAsync(() async {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 100, 60),
        Paint()..color = _black,
      );
      final eraser = Stroke(
        brush: const Brush(type: BrushType.brush, size: 30, erase: true),
      );
      eraser.add(const Offset(30, 30), 1);
      eraser.add(const Offset(70, 30), 1);
      eraser.paint(canvas);

      final picture = recorder.endRecording();
      final image = await picture.toImage(100, 60);
      picture.dispose();
      final data = await image.toByteData(format: ImageByteFormat.rawRgba);
      image.dispose();
      return data!.buffer.asUint8List();
    }))!;

    expect(pixels[((30 * 100) + 50) * 4 + 3], 0);
    expect(pixels[((10 * 100) + 10) * 4 + 3], 255);
  });

  testWidgets('油漆桶填满同色区域，吸管能读回该颜色', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 48));
    await tester.runAsync(() => controller.fillAt(
          const Offset(32, 24),
          color: const Color(0xFFFF0000),
          tolerance: 0.1,
        ));

    expect(controller.activeLayer!.ops, isNotEmpty);

    final sampled = await tester.runAsync(
      () => controller.sampleAt(const Offset(10, 10)),
    );
    expect(sampled, isNotNull);
    expect(sampled!.r, closeTo(1.0, 0.05));
    expect(sampled.g, closeTo(0.0, 0.05));

    controller.dispose();
  });

  testWidgets('填充后撤销能回到空白图层', (tester) async {
    final controller = PaintController(canvasSize: const Size(32, 32));
    await tester.runAsync(() => controller.fillAt(
          const Offset(16, 16),
          color: const Color(0xFF00FF00),
          tolerance: 0.1,
        ));
    expect(controller.activeLayer!.ops, isNotEmpty);
    expect(controller.canUndo, isTrue);

    controller.undo();
    expect(controller.activeLayer!.ops, isEmpty);

    controller.dispose();
  });

  testWidgets('连续四笔都保留在图层上', (tester) async {
    final controller = PaintController(canvasSize: const Size(120, 170));
    for (var i = 0; i < 4; i++) {
      final stroke = Stroke(
        brush: const Brush(type: BrushType.pen, size: 12, color: _black),
      );
      final y = 20.0 + i * 40;
      for (var x = 20.0; x <= 100; x += 4) {
        stroke.add(Offset(x, y), 1);
      }
      controller.applyStroke(stroke);
    }

    expect(controller.activeLayer!.ops, hasLength(4));

    for (var i = 0; i < 4; i++) {
      final y = 20.0 + i * 40;
      final sampled = await tester.runAsync(
        () => controller.sampleAt(Offset(60, y)),
      );
      expect(sampled!.r, lessThan(0.3), reason: '第 $i 笔应当还在图层上');
    }
    controller.dispose();
  });

  testWidgets('马克笔交叉处会叠加变深', (tester) async {
    final stroke = Stroke(
      brush: const Brush(
        type: BrushType.marker,
        size: 16,
        opacity: 0.4,
        color: _black,
      ),
    );
    stroke.add(const Offset(20, 20), 1);
    stroke.add(const Offset(80, 80), 1);
    stroke.add(const Offset(80, 20), 1);
    stroke.add(const Offset(20, 80), 1);

    final pixels = (await tester.runAsync(() => _render(stroke)))!;
    final crossing = _luminance(pixels, 120, 50, 50);
    final single = _luminance(pixels, 120, 30, 30);

    expect(crossing, lessThan(single - 20), reason: '同一笔内的重叠必须变深');
  });

  testWidgets('水彩单次覆盖是半透明的，重涂会加深', (tester) async {
    Stroke makeStroke() {
      final stroke = Stroke(
        brush: const Brush(
          type: BrushType.watercolor,
          size: 40,
          opacity: 1,
          color: _black,
        ),
      );
      for (var x = 40.0; x <= 80; x += 4) {
        stroke.add(Offset(x, 40), 1);
      }
      return stroke;
    }

    final once = (await tester.runAsync(() => _render(makeStroke())))!;
    final twice = (await tester.runAsync(() async {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 120, 80),
        Paint()..color = const Color(0xFFFFFFFF),
      );
      makeStroke().paint(canvas);
      makeStroke().paint(canvas);
      final picture = recorder.endRecording();
      final image = await picture.toImage(120, 80);
      picture.dispose();
      final data = await image.toByteData(format: ImageByteFormat.rawRgba);
      image.dispose();
      return data!.buffer.asUint8List();
    }))!;

    // 单次：明显是浅灰，不是纯黑
    expect(_luminance(once, 120, 60, 40), greaterThan(120));
    // 两次比一次深
    expect(
      _luminance(twice, 120, 60, 40),
      lessThan(_luminance(once, 120, 60, 40)),
    );
  });

  testWidgets('马克笔的浓度由不透明度决定，不是一笔就满黑', (tester) async {
    final stroke = Stroke(
      brush: const Brush(
        type: BrushType.marker,
        size: 20,
        opacity: 0.5,
        color: _black,
      ),
    );
    for (var x = 20.0; x <= 100; x += 3) {
      stroke.add(Offset(x, 40), 1);
    }
    final pixels = (await tester.runAsync(() => _render(stroke)))!;
    final lum = _luminance(pixels, 120, 60, 40);
    expect(lum, greaterThan(90), reason: '50% 的马克笔不该叠成近黑');
    expect(lum, lessThan(175), reason: '50% 的马克笔也不该几乎看不见');
  });

  testWidgets('钢笔急转折处不会挖出空洞', (tester) async {
    // 带状多边形在急转折处会自相交，非零填充下重叠区反相，会挖出一个洞。
    final stroke = Stroke(
      brush: const Brush(type: BrushType.pen, size: 20, color: _black),
    );
    stroke.add(const Offset(20, 60), 1);
    stroke.add(const Offset(50, 20), 1);
    stroke.add(const Offset(80, 60), 1);

    final pixels = (await tester.runAsync(() => _render(stroke)))!;
    for (var y = 22; y <= 32; y++) {
      for (var x = 44; x <= 56; x++) {
        expect(
          _luminance(pixels, 120, x, y),
          lessThan(140),
          reason: '顶点附近 x=$x,y=$y 出现了空洞',
        );
      }
    }
  });

  testWidgets('钢笔随压感变宽', (tester) async {
    final stroke = Stroke(
      brush: const Brush(type: BrushType.pen, size: 40, color: _black),
    );
    stroke.add(const Offset(20, 40), 0.2);
    stroke.add(const Offset(100, 40), 1.0);

    final pixels = (await tester.runAsync(() => _render(stroke)))!;

    int inkHeight(int x) {
      var count = 0;
      for (var y = 0; y < 80; y++) {
        if (_luminance(pixels, 120, x, y) < 128) count++;
      }
      return count;
    }

    expect(inkHeight(28), lessThan(inkHeight(88) - 6), reason: '重压处应更宽');
  });

  testWidgets('笔迹两端收细，中段最宽', (tester) async {
    final stroke = Stroke(
      brush: const Brush(type: BrushType.pen, size: 24, color: _black),
    );
    for (var x = 20.0; x <= 100; x += 2) {
      stroke.add(Offset(x, 40), 1);
    }

    final pixels = (await tester.runAsync(() => _render(stroke)))!;

    int inkHeight(int x) {
      var count = 0;
      for (var y = 0; y < 80; y++) {
        if (_luminance(pixels, 120, x, y) < 128) count++;
      }
      return count;
    }

    final middle = inkHeight(60);
    expect(inkHeight(25), lessThan(middle), reason: '起笔应收细');
    expect(inkHeight(96), lessThan(middle), reason: '收笔应收细');
  });

  testWidgets('收笔强度可调：0 基本不收，1 明显收细', (tester) async {
    Stroke make(double taper) {
      final stroke = Stroke(
        brush: Brush(
          type: BrushType.pen,
          size: 24,
          settings: BrushSettings(hardness: 1, taper: taper),
        ),
      );
      for (var x = 20.0; x <= 100; x += 2) {
        stroke.add(Offset(x, 40), 1);
      }
      return stroke;
    }

    final flat = (await tester.runAsync(() => _render(make(0))))!;
    final sharp = (await tester.runAsync(() => _render(make(1))))!;

    int inkHeight(Uint8List px, int x) {
      var count = 0;
      for (var y = 0; y < 80; y++) {
        if (_luminance(px, 120, x, y) < 128) count++;
      }
      return count;
    }

    expect(inkHeight(sharp, 96), lessThan(inkHeight(sharp, 60) - 3),
        reason: 'taper=1 时末端应明显细');
    expect(inkHeight(flat, 96), closeTo(inkHeight(flat, 60), 2),
        reason: 'taper=0 时末端应与中段同宽');
  });
}
