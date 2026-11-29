import 'dart:io';

import 'package:archive/archive.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'animation_codec.dart';
import 'animation_project.dart';

class AnimationStore {
  const AnimationStore._();

  static Future<String> save(AnimationProject project, String name) async {
    final bytes = await AnimationCodec.encode(project);
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/canvas_of_our_own');
    if (!await dir.exists()) await dir.create(recursive: true);
    final safe = name.replaceAll(RegExp(r'[^\w\u4e00-\u9fa5-]'), '_');
    final path = '${dir.path}/$safe.co2m';
    final temp = File('$path.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(path);
    return path;
  }

  /// 逐帧 PNG 打成 zip，帧名 frame_0001.png 起。
  static Future<Uint8List> frameZip(AnimationProject project) async {
    final archive = Archive();
    for (var i = 0; i < project.frameCount; i++) {
      final png = await project.frames[i].exportPng();
      if (png == null) continue;
      final name = 'frame_${(i + 1).toString().padLeft(4, '0')}.png';
      archive.addFile(ArchiveFile.bytes(name, png));
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  static Future<Uint8List?> gifBytes(AnimationProject project) async {
    final frames = await _frames(project);
    if (frames.isEmpty) return null;
    final encoder = img.GifEncoder(delay: 80, repeat: 0);
    for (var i = 0; i < frames.length; i++) {
      final duration =
          (1000 / project.fps * project.holdFor(i) / 10).round().clamp(1, 65535);
      encoder.addFrame(frames[i], duration: duration);
    }
    final bytes = encoder.finish();
    return bytes == null ? null : Uint8List.fromList(bytes);
  }

  /// APNG：保留每一帧各自的停留时间，透明背景和颜色都比 GIF 更完整。
  static Future<Uint8List?> apngBytes(AnimationProject project) async {
    final frames = await _frames(project);
    if (frames.isEmpty) return null;
    for (var i = 0; i < frames.length; i++) {
      frames[i].frameDuration =
          (1000 / project.fps * project.holdFor(i)).round().clamp(1, 65535);
    }
    final encoder = img.PngEncoder()..start(frames.length);
    for (final frame in frames) {
      encoder.addFrame(frame);
    }
    final bytes = encoder.finish();
    return bytes;
  }

  static Future<List<img.Image>> _frames(AnimationProject project) async {
    final frames = <img.Image>[];
    for (var i = 0; i < project.frameCount; i++) {
      final png = await project.frames[i].exportPng();
      if (png == null) continue;
      final frame = img.decodePng(png);
      if (frame != null) frames.add(frame);
    }
    return frames;
  }

  static bool get canSaveToDisk => !kIsWeb;
}
