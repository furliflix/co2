import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

/// glTF (KHR_lights_punctual) 里的一盏灯，映射到画布平面光照。
class GltfLightInfo {
  const GltfLightInfo({
    required this.type,
    required this.color,
    required this.intensity,
    required this.angle,
  });

  final String type;
  final Color color;
  final double intensity;

  /// 画布方向光角度（度），0 = 从上到下。
  final double angle;

  bool get isRadial => type != 'directional';
}

List<GltfLightInfo> parseGltfLights(String text) {
  final root = jsonDecode(text) as Map<String, dynamic>;
  final ext = root['extensions'];
  List? lightsRaw;
  if (ext is Map) {
    final punctual = ext['KHR_lights_punctual'];
    if (punctual is Map) lightsRaw = punctual['lights'] as List?;
  }
  if (lightsRaw == null) return const [];

  // 节点里引用灯的 rotation 决定方向；未引用时默认从上方照。
  final nodeRotations = <int, List<double>>{};
  final nodes = root['nodes'];
  if (nodes is List) {
    for (final node in nodes) {
      if (node is! Map) continue;
      final nodeExt = node['extensions'];
      num? lightIndex;
      if (nodeExt is Map) {
        final punctual = nodeExt['KHR_lights_punctual'];
        if (punctual is Map) lightIndex = punctual['light'] as num?;
      }
      if (lightIndex == null) continue;
      final rotation = node['rotation'];
      if (rotation is List && rotation.length == 4) {
        nodeRotations[lightIndex.toInt()] =
            rotation.map((v) => (v as num).toDouble()).toList();
      }
    }
  }

  final result = <GltfLightInfo>[];
  for (var i = 0; i < lightsRaw.length; i++) {
    final raw = lightsRaw[i];
    if (raw is! Map) continue;
    final colorRaw = raw['color'];
    var r = 1.0;
    var g = 1.0;
    var b = 1.0;
    if (colorRaw is List && colorRaw.length >= 3) {
      r = (colorRaw[0] as num).toDouble().clamp(0.0, 1.0);
      g = (colorRaw[1] as num).toDouble().clamp(0.0, 1.0);
      b = (colorRaw[2] as num).toDouble().clamp(0.0, 1.0);
    }
    final direction = _directionFromQuaternion(nodeRotations[i]);
    // glTF 是 Y 向上，画布是 Y 向下：取 x 与 -y。
    final dx = direction.dx;
    final dy = -direction.dy;
    final angle = math.atan2(dx, dy) * 180 / math.pi;
    result.add(GltfLightInfo(
      type: raw['type'] as String? ?? 'directional',
      color: Color.fromARGB(255, (r * 255).round(), (g * 255).round(),
          (b * 255).round()),
      intensity: (raw['intensity'] as num?)?.toDouble() ?? 1,
      angle: angle,
    ));
  }
  return result;
}

Offset _directionFromQuaternion(List<double>? q) {
  if (q == null || q.length != 4) return const Offset(0, 1);
  final x = q[0], y = q[1], z = q[2], w = q[3];
  // 灯沿 -Z 照射；旋转后取屏幕平面分量。
  final vx = 0.0, vy = 0.0, vz = -1.0;
  final tx = 2 * (y * vz - z * vy);
  final ty = 2 * (z * vx - x * vz);
  final tz = 2 * (x * vy - y * vx);
  final rx = vx + w * tx + (y * tz - z * ty);
  final ry = vy + w * ty + (z * tx - x * tz);
  final length = math.sqrt(rx * rx + ry * ry);
  if (length < 0.0001) return const Offset(0, 1);
  return Offset(rx / length, ry / length);
}
