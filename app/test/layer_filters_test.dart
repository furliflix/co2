import 'dart:typed_data';
import 'dart:ui';

import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/layer_filters.dart';
import 'package:co2/paint/model/layer_op.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _blank(int w, int h) => Uint8List(w * h * 4);

void _set(Uint8List px, int w, int x, int y, int r, int g, int b, [int a = 255]) {
  final o = (y * w + x) * 4;
  px[o] = r;
  px[o + 1] = g;
  px[o + 2] = b;
  px[o + 3] = a;
}

List<int> _get(Uint8List px, int w, int x, int y) {
  final o = (y * w + x) * 4;
  return [px[o], px[o + 1], px[o + 2], px[o + 3]];
}

void main() {
  test('马赛克按块取平均', () {
    final px = _blank(4, 4);
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 4; x++) {
        if (x < 2) {
          _set(px, 4, x, y, 200, 0, 0);
        } else {
          _set(px, 4, x, y, 0, 0, 200);
        }
      }
    }
    final out = LayerFilters.apply(
      px,
      4,
      4,
      kind: LayerFilterKind.mosaic,
      block: 2,
    );
    expect(_get(out, 4, 0, 0), [200, 0, 0, 255]);
    expect(_get(out, 4, 3, 3), [0, 0, 200, 255]);
  });

  test('色散把红蓝通道左右错开', () {
    final px = _blank(5, 1);
    _set(px, 5, 2, 0, 255, 0, 0);
    _set(px, 5, 2, 0, 255, 0, 0);
    final out = LayerFilters.apply(
      px,
      5,
      1,
      kind: LayerFilterKind.chromatic,
      amount: 0.05,
    );
    // 红通道按 x-1 取样：原来的红点被推到右边一像素
    expect(_get(out, 5, 2, 0)[0], 0);
    expect(_get(out, 5, 3, 0)[0], greaterThan(0));
  });

  test('曲线 LUT 端点不动、提亮变亮、压暗变暗', () {
    final s = LayerFilters.curveLut(CurvePreset.sCurve);
    expect(s[0], 0);
    expect(s[255], 255);
    final bright = LayerFilters.curveLut(CurvePreset.brighten);
    final dark = LayerFilters.curveLut(CurvePreset.darken);
    expect(bright[128], greaterThan(128));
    expect(dark[128], lessThan(128));
  });

  test('动感模糊保留均匀色块和 alpha', () {
    final px = _blank(8, 8);
    for (var i = 0; i < 8 * 8; i++) {
      _set(px, 8, i % 8, i ~/ 8, 100, 120, 140, 200);
    }
    final out = LayerFilters.apply(
      px,
      8,
      8,
      kind: LayerFilterKind.motionBlur,
      amount: 0.4,
      angle: 30,
    );
    expect(_get(out, 8, 4, 4), [100, 120, 140, 200]);
  });

  testWidgets('图层滤镜写回位图，撤销还原矢量', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    final stroke = Stroke(
      brush: Brush(type: BrushType.pen, size: 20, color: const Color(0xFF000000)),
    );
    stroke.add(const Offset(16, 32), 1);
    stroke.add(const Offset(48, 32), 1);
    controller.applyStroke(stroke);
    final layer = controller.activeLayer!;
    final original = layer.ops.single;

    await tester.runAsync(
      () => controller.applyLayerFilter(
        kind: LayerFilterKind.mosaic,
        block: 8,
      ),
    );
    expect(layer.ops.single, isA<ImageOp>());

    controller.undo();
    expect(layer.ops.single, same(original));
  });
}
