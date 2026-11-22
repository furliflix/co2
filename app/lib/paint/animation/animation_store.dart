import 'dart:io';

import 'package:archive/archive.dart';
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

  static bool get canSaveToDisk => !kIsWeb;
}
