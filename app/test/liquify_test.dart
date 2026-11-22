import 'dart:typed_data';
import 'dart:ui';

import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/layer_op.dart';
import 'package:co2/paint/model/liquify.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

Stroke _line(Offset from, Offset to, {double size = 16}) {
  final stroke = Stroke(
    brush: Brush(type: BrushType.pen, size: size, color: const Color(0xFF000000)),
  );
  stroke.add(from, 1);
  stroke.add(to, 1);
  return stroke;
}

Uint8List _redSquare(int size, Rect rect) {
  final px = Uint8List(size * size * 4);
  for (var y = rect.top.round(); y < rect.bottom.round(); y++) {
    for (var x = rect.left.round(); x < rect.right.round(); x++) {
      final i = (y * size + x) * 4;
      px[i] = 255;
      px[i + 1] = 0;
      px[i + 2] = 0;
      px[i + 3] = 255;
    }
  }
  return px;
}

int _alphaAt(Uint8List px, int size, int x, int y) =>
    px[(y * size + x) * 4 + 3];

void main() {
  test('推挤会把半径内的像素沿拖动方向带走', () {
    final px = _redSquare(48, const Rect.fromLTRB(16, 16, 24, 24));
    LiquifyWarp.apply(
      px,
      48,
      48,
      center: const Offset(20, 20),
      radius: 16,
      strength: 1,
      mode: LiquifyMode.push,
      delta: const Offset(10, 0),
    );

    // 方块被推到了右边，原位开始变空
    expect(_alphaAt(px, 48, 26, 20), greaterThan(80));
    expect(_alphaAt(px, 48, 15, 20), lessThan(200));
  });

  test('扭曲模式会改变像素', () {
    final px = _redSquare(48, const Rect.fromLTRB(16, 16, 24, 24));
    final before = Uint8List.fromList(px);
    LiquifyWarp.apply(
      px,
      48,
      48,
      center: const Offset(20, 20),
      radius: 20,
      strength: 0.8,
      mode: LiquifyMode.ripple,
      delta: Offset.zero,
    );
    expect(px, isNot(equals(before)));
  });

  testWidgets('液化抬笔后记录历史，撤销能还原矢量笔迹', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(
      _line(const Offset(16, 16), const Offset(16, 48), size: 20),
    );
    final layer = controller.activeLayer!;
    final original = layer.ops.single;

    controller.enterLiquify();
    await tester.runAsync(() => controller.beginLiquify(const Offset(16, 32)));
    controller.liquifyTo(const Offset(28, 32));
    await tester.runAsync(() => controller.endLiquify());

    // 栅格化后的图层只剩一张位图操作
    expect(layer.ops, hasLength(1));
    expect(layer.ops.single, isA<ImageOp>());

    controller.undo();
    expect(layer.ops, hasLength(1));
    expect(layer.ops.single, same(original));

    controller.redo();
    expect(layer.ops.single, isA<ImageOp>());
  });

  testWidgets('取消液化会原样恢复矢量操作', (tester) async {
    final controller = PaintController(canvasSize: const Size(64, 64));
    controller.applyStroke(
      _line(const Offset(16, 16), const Offset(16, 48), size: 20),
    );
    final layer = controller.activeLayer!;
    final original = layer.ops.single;

    controller.enterLiquify();
    await tester.runAsync(() => controller.beginLiquify(const Offset(16, 32)));
    controller.liquifyTo(const Offset(24, 32));
    controller.cancelLiquify();

    expect(layer.ops.single, same(original));
  });
}
