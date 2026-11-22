import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

enum BoneEasing { linear, easeInOut, step }

/// 一个可绑定到骨骼的部件（图片 + 轴心，轴心是 0..1 的相对坐标）。
class SkeletalPart {
  SkeletalPart({
    required this.id,
    required this.name,
    required this.png,
    this.pivot = const Offset(0.5, 0.5),
  });

  final String id;
  final String name;
  final Uint8List png;
  final Offset pivot;
}

/// 骨骼：rest 状态相对父骨骼原点的偏移与角度。
class Bone {
  Bone({
    required this.id,
    this.parentId,
    this.restX = 0,
    this.restY = 0,
    this.restAngle = 0,
    this.length = 80,
  });

  final String id;
  final String? parentId;
  final double restX;
  final double restY;
  final double restAngle;
  final double length;
}

/// 某根骨骼在某个时间点的关键帧值。
class BoneKey {
  BoneKey({
    required this.time,
    this.rotation = 0,
    this.dx = 0,
    this.dy = 0,
    this.scale = 1,
  });

  final double time;
  final double rotation;
  final double dx;
  final double dy;
  final double scale;
}

class BonePose {
  const BonePose(this.position, this.rotation, this.scale);

  final Offset position;
  final double rotation;
  final double scale;
}

/// 刚体骨骼工程：骨骼树 + 关键帧 + 部件绑定。
///
/// 姿态按时间插值后再沿父链合成世界变换；不涉及网格蒙皮。
class SkeletalProject {
  SkeletalProject({
    required this.size,
    required this.fps,
    this.easing = BoneEasing.easeInOut,
  });

  final Size size;
  final int fps;
  BoneEasing easing;

  final List<SkeletalPart> parts = [];
  final Map<String, Bone> bones = {};
  final Map<String, List<String>> bindings = {};
  final Map<String, List<BoneKey>> tracks = {};

  void addPart(SkeletalPart part) => parts.add(part);

  void addBone(Bone bone) {
    bones[bone.id] = bone;
    tracks.putIfAbsent(bone.id, () => []);
  }

  void bind(String boneId, String partId) {
    bindings.putIfAbsent(boneId, () => []).add(partId);
  }

  void setKey(String boneId, BoneKey key) {
    final list = tracks.putIfAbsent(boneId, () => []);
    list.removeWhere((k) => (k.time - key.time).abs() < 0.5 / fps);
    list
      ..add(key)
      ..sort((a, b) => a.time.compareTo(b.time));
  }

  double get duration {
    var end = 0.0;
    for (final list in tracks.values) {
      for (final key in list) {
        if (key.time > end) end = key.time;
      }
    }
    return math.max(end, 1 / fps);
  }

  BoneKey _sample(List<BoneKey> keys, double time) {
    if (keys.isEmpty) return BoneKey(time: time);
    if (time <= keys.first.time) return keys.first;
    if (time >= keys.last.time) return keys.last;
    for (var i = 0; i < keys.length - 1; i++) {
      final a = keys[i];
      final b = keys[i + 1];
      if (time <= b.time) {
        if (easing == BoneEasing.step) return a;
        var u = (time - a.time) / (b.time - a.time);
        if (easing == BoneEasing.easeInOut) {
          u = u * u * (3 - 2 * u);
        }
        return BoneKey(
          time: time,
          rotation: a.rotation + (b.rotation - a.rotation) * u,
          dx: a.dx + (b.dx - a.dx) * u,
          dy: a.dy + (b.dy - a.dy) * u,
          scale: a.scale + (b.scale - a.scale) * u,
        );
      }
    }
    return keys.last;
  }

  BonePose _worldPose(String boneId, double time, Set<String> visiting) {
    final bone = bones[boneId];
    if (bone == null) return const BonePose(Offset.zero, 0, 1);
    if (!visiting.add(boneId)) {
      return const BonePose(Offset.zero, 0, 1);
    }
    final parentId = bone.parentId;
    final parent = parentId == null
        ? const BonePose(Offset.zero, 0, 1)
        : _worldPose(parentId, time, visiting);
    visiting.remove(boneId);

    final key = _sample(tracks[boneId] ?? const [], time);
    final local = Offset(bone.restX + key.dx, bone.restY + key.dy) * parent.scale;
    final rotated = _rotate(local, parent.rotation);
    return BonePose(
      parent.position + rotated,
      parent.rotation + bone.restAngle + key.rotation,
      parent.scale * key.scale,
    );
  }

  /// 某个时间点所有骨骼的世界姿态。
  Map<String, BonePose> poseAt(double time) => {
        for (final id in bones.keys) id: _worldPose(id, time, <String>{}),
      };

  static Offset _rotate(Offset value, double radians) {
    final cosA = math.cos(radians);
    final sinA = math.sin(radians);
    return Offset(
      value.dx * cosA - value.dy * sinA,
      value.dx * sinA + value.dy * cosA,
    );
  }
}
