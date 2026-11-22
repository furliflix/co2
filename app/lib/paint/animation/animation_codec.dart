import 'dart:convert';
import 'dart:ui';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../document/document_codec.dart';
import '../engine/paint_controller.dart';
import 'animation_project.dart';

/// `.co2m`：project.json + 每帧一份 `.co2` 字节。
class AnimationCodec {
  const AnimationCodec._();

  static Future<Uint8List> encode(AnimationProject project) async {
    final archive = Archive();
    for (var i = 0; i < project.frameCount; i++) {
      final bytes = await DocumentCodec.encode(project.frames[i], name: 'frame $i');
      archive.addFile(ArchiveFile.bytes('frames/$i.co2', bytes));
    }
    final meta = {
      'version': 1,
      'mode': 'handDrawn',
      'fps': project.fps,
      'width': project.canvasSize.width,
      'height': project.canvasSize.height,
      'frameCount': project.frameCount,
    };
    archive.addFile(
      ArchiveFile.bytes('project.json', utf8.encode(jsonEncode(meta))),
    );
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  static Future<AnimationProject> decode(Uint8List bytes) async {
    final archive = ZipDecoder().decodeBytes(bytes);
    final metaFile = archive.files.firstWhere((f) => f.name == 'project.json');
    final meta =
        jsonDecode(utf8.decode(metaFile.content)) as Map<String, dynamic>;
    final count = (meta['frameCount'] as num).toInt();
    final frames = <PaintController>[];
    for (var i = 0; i < count; i++) {
      final file = archive.files.firstWhere((f) => f.name == 'frames/$i.co2');
      final document = await DocumentCodec.decode(file.content);
      frames.add(PaintController.fromDecoded(document));
    }
    return AnimationProject(
      canvasSize: Size(
        (meta['width'] as num).toDouble(),
        (meta['height'] as num).toDouble(),
      ),
      fps: (meta['fps'] as num).toInt(),
      frames: frames,
    );
  }
}
