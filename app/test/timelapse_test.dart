import 'dart:ui';

import 'package:co2/paint/engine/paint_controller.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:co2/paint/timelapse/timelapse_recorder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('录屏记录初始帧、笔迹帧并可导出 GIF', (tester) async {
    final controller = PaintController(canvasSize: const Size(320, 240));
    final recorder = TimelapseRecorder(
      controller,
      maxWidth: 160,
      initialInterval: const Duration(seconds: 10),
    );
    await tester.runAsync(() => recorder.start());
    expect(recorder.recording, isTrue);
    expect(recorder.frameCount, 1);
    expect(recorder.captureSize, const Size(160, 120));

    final stroke = Stroke(brush: const Brush(type: BrushType.pen, size: 12))
      ..add(const Offset(20, 120), 1)
      ..add(const Offset(300, 120), 1);
    controller.applyStroke(stroke);
    await tester.runAsync(() => recorder.captureNow());
    expect(recorder.frameCount, 2);

    final recording = (await tester.runAsync(() => recorder.stop()))!;
    expect(recording.frames.length, greaterThanOrEqualTo(2));
    final gif = await tester.runAsync(() => recording.toGif());
    expect(gif, isNotNull);
    expect(gif!.length, greaterThan(10));
    recorder.dispose();
  });
}
