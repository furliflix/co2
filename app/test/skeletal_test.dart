import 'dart:ui';

import 'package:co2/paint/animation/skeletal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('关键帧在中间线性插值', () {
    final project = SkeletalProject(size: const Size(100, 100), fps: 24)
      ..addBone(Bone(id: 'root'))
      ..setKey('root', BoneKey(time: 0))
      ..setKey('root', BoneKey(time: 1, rotation: 1));
    project.easing = BoneEasing.linear;
    final pose = project.poseAt(0.5)['root']!;
    expect(pose.rotation, closeTo(0.5, 0.01));
  });

  test('子骨骼世界位置沿父骨骼旋转', () {
    final project = SkeletalProject(size: const Size(100, 100), fps: 24)
      ..addBone(Bone(id: 'root'))
      ..addBone(Bone(id: 'child', parentId: 'root', restX: 100))
      ..setKey('root', BoneKey(time: 0, rotation: 1.5707963));
    final pose = project.poseAt(0)['child']!;
    expect(pose.position.dx, closeTo(0, 0.01));
    expect(pose.position.dy, closeTo(100, 0.01));
  });

  test('step 缓动保持上一关键帧', () {
    final project = SkeletalProject(size: const Size(100, 100), fps: 24)
      ..addBone(Bone(id: 'root'))
      ..setKey('root', BoneKey(time: 0))
      ..setKey('root', BoneKey(time: 1, rotation: 1));
    project.easing = BoneEasing.step;
    expect(project.poseAt(0.9)['root']!.rotation, 0);
  });
}
