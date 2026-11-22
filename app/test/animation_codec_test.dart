import 'dart:typed_data';
import 'dart:ui';

import 'package:co2/paint/animation/animation_codec.dart';
import 'package:co2/paint/animation/animation_project.dart';
import 'package:co2/paint/model/brush.dart';
import 'package:co2/paint/model/stroke.dart';
import 'package:flutter_test/flutter_test.dart';

Stroke _line(Offset from, Offset to) {
  final stroke = Stroke(
    brush: Brush(type: BrushType.pen, size: 12, color: const Color(0xFF000000)),
  );
  stroke.add(from, 1);
  stroke.add(to, 1);
  return stroke;
}

void main() {
  testWidgets('动画工程增删复制与编解码', (tester) async {
    final project = AnimationProject(
      canvasSize: const Size(64, 64),
      fps: 24,
    );
    project.controller.applyStroke(_line(const Offset(8, 32), const Offset(56, 32)));
    project.addFrame();
    project.controller.applyStroke(_line(const Offset(32, 8), const Offset(32, 56)));
    expect(project.frameCount, 2);

    await tester.runAsync(() => project.duplicateFrame());
    expect(project.frameCount, 3);
    expect(project.activeIndex, 2);

    final reference = await tester.runAsync(() async {
      final recorder = PictureRecorder();
      Canvas(recorder).drawRect(
        const Rect.fromLTWH(0, 0, 8, 8),
        Paint()..color = const Color(0xFFFF0000),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(8, 8);
      picture.dispose();
      return image;
    });
    project.setReferenceImages([reference!]);
    project.setAudio(Uint8List.fromList(const [1, 2, 3, 4]), 'track.mp3');

    final bytes = await tester.runAsync(() => AnimationCodec.encode(project));
    final decoded = await tester.runAsync(() => AnimationCodec.decode(bytes!));
    expect(decoded!.fps, 24);
    expect(decoded.frameCount, 3);
    expect(decoded.canvasSize, const Size(64, 64));
    expect(decoded.frames[1].activeLayer!.ops, isNotEmpty);
    expect(decoded.referenceImages, hasLength(1));
    expect(decoded.hasAudio, isTrue);
    expect(decoded.audioBytes, hasLength(4));
    decoded.dispose();
    project.dispose();
  });
}
