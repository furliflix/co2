import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:image/image.dart' as img;

import 'skeletal.dart';

/// 导出用：不带骨骼线，只画部件。
Future<Uint8List?> renderSkeletalPng(
  SkeletalProject project,
  Map<String, ui.Image> images,
  double time,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  paintSkeletal(canvas, project, images, time);
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    project.size.width.round(),
    project.size.height.round(),
  );
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data?.buffer.asUint8List();
}

void paintSkeletal(
  ui.Canvas canvas,
  SkeletalProject project,
  Map<String, ui.Image> images,
  double time, {
  bool bones = false,
  String? selected,
  Map<String, double> extraRotation = const {},
}) {
  final poses = project.poseAt(time);
  for (final bone in project.bones.values) {
    final pose = poses[bone.id];
    if (pose == null) continue;
    final rotation = pose.rotation + (extraRotation[bone.id] ?? 0);
    for (final partId in project.bindings[bone.id] ?? const <String>[]) {
      final image = images[partId];
      if (image == null) continue;
      canvas.save();
      canvas.translate(pose.position.dx, pose.position.dy);
      canvas.rotate(rotation);
      canvas.scale(pose.scale);
      canvas.drawImage(
        image,
        ui.Offset(-image.width / 2, -image.height / 2),
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
      canvas.restore();
    }
    if (bones) {
      final tip = pose.position +
          ui.Offset(
            math.cos(rotation) * bone.length,
            math.sin(rotation) * bone.length,
          );
      final color = bone.id == selected
          ? const ui.Color(0xFF0066CC)
          : const ui.Color(0x800066CC);
      canvas.drawLine(
        pose.position,
        tip,
        ui.Paint()
          ..color = color
          ..strokeWidth = 2,
      );
      canvas.drawCircle(pose.position, 4, ui.Paint()..color = color);
    }
  }
}

Future<Uint8List> skeletalFrameZip(
  SkeletalProject project,
  Map<String, ui.Image> images,
) async {
  final archive = Archive();
  final count = math.max(1, (project.duration * project.fps).ceil());
  for (var i = 0; i < count; i++) {
    final png = await renderSkeletalPng(project, images, i / project.fps);
    if (png == null) continue;
    archive.addFile(ArchiveFile.bytes(
      'frame_${(i + 1).toString().padLeft(4, '0')}.png',
      png,
    ));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

Future<Uint8List?> skeletalGif(
  SkeletalProject project,
  Map<String, ui.Image> images,
) async {
  final delay = (1000 / project.fps).round();
  final encoder = img.GifEncoder(delay: delay, repeat: 0);
  final count = math.max(1, (project.duration * project.fps).ceil());
  for (var i = 0; i < count; i++) {
    final png = await renderSkeletalPng(project, images, i / project.fps);
    if (png == null) continue;
    final frame = img.decodePng(png);
    if (frame == null) continue;
    encoder.addFrame(frame);
  }
  final bytes = encoder.finish();
  return bytes == null ? null : Uint8List.fromList(bytes);
}
