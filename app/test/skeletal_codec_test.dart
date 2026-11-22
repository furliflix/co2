import 'dart:typed_data';
import 'dart:ui';

import 'package:co2/paint/animation/skeletal.dart';
import 'package:co2/paint/animation/skeletal_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('骨骼工程编解码往返', () {
    final project = SkeletalProject(
      size: const Size(100, 100),
      fps: 24,
      easing: BoneEasing.linear,
    )
      ..addPart(SkeletalPart(
        id: 'p1',
        name: '头',
        png: Uint8List.fromList(const [137, 80, 78, 71]),
        pivot: const Offset(0.5, 0.8),
      ))
      ..addBone(Bone(id: 'root', length: 120))
      ..addBone(Bone(id: 'child', parentId: 'root', restX: 100))
      ..bind('child', 'p1')
      ..setKey('root', BoneKey(time: 0))
      ..setKey('root', BoneKey(time: 1, rotation: 0.5));

    final decoded = SkeletalCodec.decode(SkeletalCodec.encode(project));
    expect(decoded.fps, 24);
    expect(decoded.easing, BoneEasing.linear);
    expect(decoded.parts.single.name, '头');
    expect(decoded.parts.single.png, hasLength(4));
    expect(decoded.bones, hasLength(2));
    expect(decoded.bindings['child'], ['p1']);
    expect(decoded.tracks['root'], hasLength(2));
    expect(decoded.duration, closeTo(1, 0.001));
  });
}
