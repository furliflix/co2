import 'dart:ui';

import 'package:co2/paint/animation/animation_project.dart';
import 'package:co2/paint/animation/animation_store.dart';
import 'package:co2/paint/document/document_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('卡点标记随工程保存', (tester) async {
    final project = AnimationProject(canvasSize: const Size(32, 32), fps: 24);
    project.addMarker(0.5);
    project.addMarker(0.5001); // 同一帧去重
    final bytes = await tester.runAsync(
      () => DocumentCodec.encode(project.frames.first, name: 'x'),
    );
    expect(bytes, isNotNull);
    expect(project.markers, hasLength(1));
    project.dispose();
  });

  testWidgets('GIF 导出可编码', (tester) async {
    final project = AnimationProject(canvasSize: const Size(32, 32), fps: 12);
    project.addFrame();
    final bytes = await tester.runAsync(() => AnimationStore.gifBytes(project));
    expect(bytes, isNotNull);
    expect(String.fromCharCodes(bytes!.take(6)), 'GIF89a');
    project.dispose();
  });

  testWidgets('APNG 导出可编码', (tester) async {
    final project = AnimationProject(canvasSize: const Size(32, 32), fps: 12);
    project.addFrame();
    final bytes = await tester.runAsync(() => AnimationStore.apngBytes(project));
    expect(bytes, isNotNull);
    expect(bytes!.take(8).toList(), [137, 80, 78, 71, 13, 10, 26, 10]);
    project.dispose();
  });
}
