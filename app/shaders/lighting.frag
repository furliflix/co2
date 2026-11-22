#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;
uniform vec2 u_light;
uniform float u_bands;
uniform float u_relief;
uniform vec4 u_light_color;
uniform float u_shadow;
uniform float u_ambient;
uniform float u_rim;
uniform sampler2D u_texture_input;
uniform sampler2D u_height;

out vec4 frag_color;

void main() {
  vec2 uv = FlutterFragCoord().xy / u_size;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  vec4 base = texture(u_texture_input, uv);
  vec2 texel = 1.0 / u_size;

  float l = dot(texture(u_texture_input, uv + vec2(texel.x, 0.0)).rgb,
                vec3(0.299, 0.587, 0.114));
  float r = dot(texture(u_texture_input, uv - vec2(texel.x, 0.0)).rgb,
                vec3(0.299, 0.587, 0.114));
  float b = dot(texture(u_texture_input, uv + vec2(0.0, texel.y)).rgb,
                vec3(0.299, 0.587, 0.114));
  float t = dot(texture(u_texture_input, uv - vec2(0.0, texel.y)).rgb,
                vec3(0.299, 0.587, 0.114));

  float h = texture(u_height, uv).a;
  float hx = texture(u_height, uv + vec2(texel.x, 0.0)).a -
             texture(u_height, uv - vec2(texel.x, 0.0)).a;
  float hy = texture(u_height, uv + vec2(0.0, texel.y)).a -
             texture(u_height, uv - vec2(0.0, texel.y)).a;
  vec2 grad;
  if (abs(hx) + abs(hy) > 0.001) {
    grad = -vec2(hx, hy) * (6.0 + u_relief * 30.0);
  } else {
    grad = vec2(r - l, b - t) * (2.0 + u_relief * 24.0);
  }
  vec3 normal = normalize(vec3(grad, 1.0));
  vec3 light_dir = normalize(vec3(u_light, 0.9));
  float lambert = clamp(dot(normal, light_dir), 0.0, 1.0);

  float shade = lambert;
  if (u_bands >= 2.0) {
    float bands = u_bands;
    shade = floor(lambert * bands) / max(1.0, bands - 1.0);
    shade = clamp(shade, 0.0, 1.0);
  }
  // 方向阴影：沿光方向找更高的高度，遮挡当前像素。
  float hs = texture(u_height, uv + u_light * texel * 14.0).a;
  float shadow = clamp((hs - h) * 4.0, 0.0, 1.0) * u_shadow;
  // 环境遮蔽：邻域平均高度高于当前，说明处在凹陷。
  float hb = (texture(u_height, uv + vec2(texel.x, 0.0) * 6.0).a +
              texture(u_height, uv - vec2(texel.x, 0.0) * 6.0).a +
              texture(u_height, uv + vec2(0.0, texel.y) * 6.0).a +
              texture(u_height, uv - vec2(0.0, texel.y) * 6.0).a) * 0.25;
  float ao = 1.0 - clamp((hb - h) * 3.0, 0.0, 1.0) * u_shadow * 0.6;

  float low = mix(0.25, 0.78, u_ambient);
  float lit_amount = mix(low, 1.18, shade);
  vec3 lit = base.rgb * lit_amount * u_light_color.rgb;
  lit *= (1.0 - shadow * 0.55) * ao;
  float rim = pow(1.0 - clamp(normal.z, 0.0, 1.0), 3.0) * u_rim;
  lit += base.rgb * rim * u_light_color.rgb;
  frag_color = vec4(mix(base.rgb, lit, u_light_color.a), base.a);
}
