shader_type canvas_item;
render_mode unshaded;

#include "legacy_grip.gdshaderinc"

// The packed portraits have no mipmaps. Subpixel samples keep the painted
// ridges from sparkling as the fingers bend, especially at hand scale.
uniform float phase;
uniform int stage;
uniform float surge;
varying vec4 shade;

void vertex() {
  // CUSTOM0 = (kind, side, digit_or_j, row_or_edge)
  // kind 0: wrist strip (digit_or_j = 0..11)
  // kind 1: finger strip (digit_or_j = digit 0..3, row = floor(w), edge_sign = (w - floor(w)) > 0.25 ? 1 : -1)
  int kind = int(round(CUSTOM0.x));
  float side = CUSTOM0.y;
  vec4 hs = wither_hand_state(side, phase, surge);
  float y = hs.x;
  float cycle = hs.y;
  float hold = hs.z;
  float pulse = hs.w;

  if (hold < 0.01) {
    VERTEX = vec2(0.0);
    shade = vec4(0.0);
  } else if (kind == 0) {
    int j = int(round(CUSTOM0.z));
    vec2 wrist = vec2(-29.0 + 4.0 * (1.0 - hold), 1.5);
    VERTEX = wither_xform(wither_wrist_raw(j, wrist), side, y);
    float a = (1.0 - smoothstep(5.0, 11.0, float(j))) * hold;
    shade = vec4(0.9 + 0.25 * pulse, 0.96, 1.0, a) * COLOR;
  } else {
    int digit = int(round(CUSTOM0.z));
    int packed = int(round(CUSTOM0.w));
    int row = packed / 2;
    float edge_sign = (packed % 2) == 1 ? 1.0 : -1.0;
    vec2 b0; vec2 b1; vec2 b2; vec2 b3; vec2 b4;
    wither_finger_bones(digit, stage, phase, y, cycle, hold, b0, b1, b2, b3, b4);
    vec2 center; vec2 half_v;
    wither_row_frame(row, digit, stage, b0, b1, b2, b3, b4, center, half_v);
    VERTEX = wither_xform(center + half_v * edge_sign, side, y);
    float light = 0.80 + 0.28 * smoothstep(0.0, 1.5, WITHER_PROFILE[row]) + pulse * 0.24;
    vec3 col = edge_sign < 0.0 ? vec3(0.88, 0.96, 1.0) * light : vec3(light);
    shade = vec4(col, hold) * COLOR;
  }
}

void fragment() {
  vec2 dx = dFdx(UV) * 0.25;
  vec2 dy = dFdy(UV) * 0.25;
  vec4 ink = texture(TEXTURE, UV) * 0.28;
  ink += 0.18 * (texture(TEXTURE, UV - dx - dy) + texture(TEXTURE, UV - dx + dy)
    + texture(TEXTURE, UV + dx - dy) + texture(TEXTURE, UV + dx + dy));
  COLOR = shade * ink;
}
