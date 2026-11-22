import 'package:co2/paint/model/gltf_light.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('解析 KHR_lights_punctual 的方向光颜色与强度', () {
    const json = '{"extensions":{"KHR_lights_punctual":{"lights":['
        '{"type":"directional","color":[1.0,0.5,0.2],"intensity":2.0}]}},'
        '"nodes":[]}';
    final lights = parseGltfLights(json);
    expect(lights, hasLength(1));
    expect(lights.first.type, 'directional');
    expect((lights.first.color.r * 255).round(), 255);
    expect(lights.first.intensity, 2.0);
    expect(lights.first.isRadial, isFalse);
  });

  test('没有灯光扩展时返回空', () {
    expect(parseGltfLights('{}'), isEmpty);
  });
}
