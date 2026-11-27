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
    final audio = project.audioBytes;
    final audioName = project.audioName;
    if (audio != null && audioName != null) {
      final ext = audioName.contains('.') ? audioName.split('.').last : 'bin';
      archive.addFile(ArchiveFile.bytes('audio/track.$ext', audio));
    }

    final references = project.referenceImages;
    for (var i = 0; i < references.length; i++) {
      final data = await references[i].toByteData(format: ImageByteFormat.png);
      if (data == null) continue;
      archive.addFile(ArchiveFile.bytes(
        'references/$i.png',
        data.buffer.asUint8List(),
      ));
    }
    final meta = {
      'version': 1,
      'mode': 'handDrawn',
      'fps': project.fps,
      'width': project.canvasSize.width,
      'height': project.canvasSize.height,
      'frameCount': project.frameCount,
      'playMode': project.playMode.name,
      'onionBefore': project.onionBefore,
      'onionAfter': project.onionAfter,
      'onionOpacity': project.onionOpacity,
      'backgroundColor': project.backgroundColor.toARGB32(),
      'holds': [for (var i = 0; i < project.frameCount; i++) project.holdFor(i)],
      'referenceCount': project.referenceImages.length,
      'audioName': project.audioName,
      'markers': project.markers,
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
    final project = AnimationProject(
      canvasSize: Size(
        (meta['width'] as num).toDouble(),
        (meta['height'] as num).toDouble(),
      ),
      fps: (meta['fps'] as num).toInt(),
      frames: frames,
    );
    for (final mode in PlayMode.values) {
      if (mode.name == meta['playMode']) project.playMode = mode;
    }
    project
      ..onionBefore = (meta['onionBefore'] as num?)?.toInt() ?? 1
      ..onionAfter = (meta['onionAfter'] as num?)?.toInt() ?? 1
      ..onionOpacity = (meta['onionOpacity'] as num?)?.toDouble() ?? 0.22
      ..backgroundColor = Color(
        (meta['backgroundColor'] as num?)?.toInt() ?? 0xFFFFFFFF,
      );
    final holds = (meta['holds'] as List?)?.cast<num>() ?? const [];
    for (var i = 0; i < holds.length; i++) {
      project.setHold(i, holds[i].toInt());
    }
    final audioName = meta['audioName'] as String?;
    if (audioName != null) {
      final ext = audioName.contains('.') ? audioName.split('.').last : 'bin';
      final file = archive.files
          .where((f) => f.name == 'audio/track.$ext')
          .firstOrNull;
      if (file != null) {
        project.setAudio(Uint8List.fromList(file.content), audioName);
      }
    }

    final referenceCount = (meta['referenceCount'] as num?)?.toInt() ?? 0;
    final references = <Image>[];
    for (var i = 0; i < referenceCount; i++) {
      final file = archive.files.firstWhere(
        (f) => f.name == 'references/$i.png',
        orElse: () => ArchiveFile.bytes('', const []),
      );
      if (file.content.isEmpty) continue;
      final codec = await instantiateImageCodec(file.content);
      final frame = await codec.getNextFrame();
      references.add(frame.image);
    }
    if (references.isNotEmpty) project.setReferenceImages(references);
    final markers = (meta['markers'] as List?)?.cast<num>() ?? const [];
    for (final marker in markers) {
      project.addMarker(marker.toDouble());
    }
    return project;
  }
}
