import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:archive/archive.dart';

import 'skeletal.dart';

/// 骨骼工程的 `.co2m` 分支：project.json(mode=skeletal) + parts/n.png。
class SkeletalCodec {
  const SkeletalCodec._();

  static Uint8List encode(SkeletalProject project) {
    final archive = Archive();
    final parts = <Map<String, Object?>>[];
    for (var i = 0; i < project.parts.length; i++) {
      final part = project.parts[i];
      archive.addFile(ArchiveFile.bytes('parts/$i.png', part.png));
      parts.add({
        'id': part.id,
        'name': part.name,
        'asset': i,
        'pivot': [part.pivot.dx, part.pivot.dy],
      });
    }
    final meta = {
      'version': 1,
      'mode': 'skeletal',
      'fps': project.fps,
      'width': project.size.width,
      'height': project.size.height,
      'easing': project.easing.name,
      'parts': parts,
      'bones': [
        for (final bone in project.bones.values)
          {
            'id': bone.id,
            'parent': bone.parentId,
            'x': bone.restX,
            'y': bone.restY,
            'angle': bone.restAngle,
            'length': bone.length,
          },
      ],
      'bindings': {
        for (final entry in project.bindings.entries) entry.key: entry.value,
      },
      'tracks': {
        for (final entry in project.tracks.entries)
          entry.key: [
            for (final key in entry.value)
              {
                't': key.time,
                'rot': key.rotation,
                'dx': key.dx,
                'dy': key.dy,
                'scale': key.scale,
              },
          ],
      },
    };
    archive.addFile(
      ArchiveFile.bytes('project.json', utf8.encode(jsonEncode(meta))),
    );
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  static SkeletalProject decode(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final metaFile = archive.files.firstWhere((f) => f.name == 'project.json');
    final meta =
        jsonDecode(utf8.decode(metaFile.content)) as Map<String, dynamic>;
    final project = SkeletalProject(
      size: Size(
        (meta['width'] as num).toDouble(),
        (meta['height'] as num).toDouble(),
      ),
      fps: (meta['fps'] as num).toInt(),
      easing: BoneEasing.values.byName(
        meta['easing'] as String? ?? BoneEasing.easeInOut.name,
      ),
    );
    for (final raw in (meta['parts'] as List).cast<Map<String, dynamic>>()) {
      final asset = (raw['asset'] as num).toInt();
      final png = archive.files.firstWhere((f) => f.name == 'parts/$asset.png');
      final pivot = (raw['pivot'] as List).cast<num>();
      project.addPart(SkeletalPart(
        id: raw['id'] as String,
        name: raw['name'] as String,
        png: Uint8List.fromList(png.content),
        pivot: Offset(pivot[0].toDouble(), pivot[1].toDouble()),
      ));
    }
    for (final raw in (meta['bones'] as List).cast<Map<String, dynamic>>()) {
      project.addBone(Bone(
        id: raw['id'] as String,
        parentId: raw['parent'] as String?,
        restX: (raw['x'] as num).toDouble(),
        restY: (raw['y'] as num).toDouble(),
        restAngle: (raw['angle'] as num).toDouble(),
        length: (raw['length'] as num).toDouble(),
      ));
    }
    for (final entry
        in (meta['bindings'] as Map).cast<String, dynamic>().entries) {
      for (final partId in (entry.value as List).cast<String>()) {
        project.bind(entry.key, partId);
      }
    }
    for (final entry
        in (meta['tracks'] as Map).cast<String, dynamic>().entries) {
      for (final raw in (entry.value as List).cast<Map<String, dynamic>>()) {
        project.setKey(
          entry.key,
          BoneKey(
            time: (raw['t'] as num).toDouble(),
            rotation: (raw['rot'] as num).toDouble(),
            dx: (raw['dx'] as num).toDouble(),
            dy: (raw['dy'] as num).toDouble(),
            scale: (raw['scale'] as num).toDouble(),
          ),
        );
      }
    }
    return project;
  }
}
