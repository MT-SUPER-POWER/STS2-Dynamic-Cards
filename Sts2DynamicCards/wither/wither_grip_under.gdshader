shader_type canvas_item;
render_mode unshaded;

#include "wither_grip.gdshaderinc"

uniform float phase;
uniform int stage;
uniform float surge;
varying vec4 shade;

void vertex() {
  // CUSTOM0 = (kind, side, digit_or_slot, row_or_k)
  // UV      = (edge_sign, sub_flag)
  // kind 0: finger cast shadow
  // kind 1: stage-0 palm back fill
  // kind 2: wrist outer rim ribbon
  // kind 3: finger outline ribbon (sub_flag 0=dark SHADE, 1=lit RIM)
  int kind = int(round(CUSTOM0.x));
  float side = CUSTOM0.y;
  vec4 hs = wither_hand_state(side, phase, surge);
  float y = hs.x;
  float cycle = hs.y;
  float hold = hs.z;

  if (hold < 0.01) {
    VERTEX = vec2(0.0);
    shade = vec4(0.0);
  } else if (kind == 0) {
    int digit = int(round(CUSTOM0.z));
    int row = int(round(CUSTOM0.w));
    float edge_sign = UV.x;
    vec2 b0; vec2 b1; vec2 b2; vec2 b3; vec2 b4;
    float grip = wither_finger_bones(digit, stage, phase, y, cycle, hold, b0, b1, b2, b3, b4);
    vec2 center; vec2 half_v;
    wither_row_frame(row, digit, stage, b0, b1, b2, b3, b4, center, half_v);
    float lift = 1.0 - smoothstep(1.0, 4.0, WITHER_PROFILE[row]) * grip;
    vec2 cast_off = vec2(2.1 + lift * 3.2, 2.4 + lift * 3.1);
    vec2 local_p = center + half_v * (1.07 * edge_sign) + cast_off;
    VERTEX = wither_xform(local_p, side, y);
    float a = (0.65 - 0.32 * lift) * smoothstep(-10.0, 3.0, center.x) * hold;
    shade = vec4(WITHER_SHADE, a) * COLOR;
  } else if (kind == 1) {
    if (stage != 0) {
      VERTEX = vec2(0.0);
      shade = vec4(0.0);
    } else {
      int slot = int(round(CUSTOM0.z));
      vec2 wrist = vec2(-29.0 + 4.0 * (1.0 - hold), 1.5);
      vec2 local_p = wrist;
      if (slot >= 1 && slot <= 4) {
        vec2 b0; vec2 b1; vec2 b2; vec2 b3; vec2 b4;
        wither_finger_bones(slot - 1, 0, phase, y, cycle, hold, b0, b1, b2, b3, b4);
        local_p = b1;
      } else if (slot == 5) {
        local_p = wrist + vec2(0.9, 7.0) * 3.0;
      }
      VERTEX = wither_xform(local_p, side, y);
      shade = vec4(WITHER_BACK, hold) * COLOR;
    }
  } else if (kind == 2) {
    int k = int(round(CUSTOM0.w));
    float rib_sign = UV.x;
    vec2 wrist = vec2(-29.0 + 4.0 * (1.0 - hold), 1.5);
    vec2 p = wither_xform(wither_wrist_raw(k * 2, wrist), side, y);
    vec2 p_prev = wither_xform(wither_wrist_raw(max(0, k - 1) * 2, wrist), side, y);
    vec2 p_next = wither_xform(wither_wrist_raw(min(5, k + 1) * 2, wrist), side, y);
    vec2 dir = p_next - p_prev;
    float len_sq = dot(dir, dir);
    vec2 normal = len_sq > 0.0001 ? vec2(-dir.y, dir.x) * inversesqrt(len_sq) : vec2(0.0, -1.0);
    VERTEX = p + normal * (1.75 * rib_sign);
    float fade = k < 3 ? 1.0 : (k == 3 ? 0.8 : (k == 4 ? 0.31 : 0.0));
    shade = vec4(WITHER_RIM, hold * fade) * COLOR;
  } else {
    int digit = int(round(CUSTOM0.z));
    int row = int(round(CUSTOM0.w));
    float rib_sign = UV.x;
    float is_lit = UV.y;
    float edge_sign = is_lit > 0.5 ? 1.0 : -1.0;
    vec2 b0; vec2 b1; vec2 b2; vec2 b3; vec2 b4;
    wither_finger_bones(digit, stage, phase, y, cycle, hold, b0, b1, b2, b3, b4);
    vec2 c_cur; vec2 v_cur;
    wither_row_frame(row, digit, stage, b0, b1, b2, b3, b4, c_cur, v_cur);
    vec2 c_prev; vec2 v_prev;
    wither_row_frame(max(0, row - 1), digit, stage, b0, b1, b2, b3, b4, c_prev, v_prev);
    vec2 c_next; vec2 v_next;
    wither_row_frame(min(12, row + 1), digit, stage, b0, b1, b2, b3, b4, c_next, v_next);
    vec2 p = wither_xform(c_cur + v_cur * edge_sign, side, y);
    vec2 p_prev = wither_xform(c_prev + v_prev * edge_sign, side, y);
    vec2 p_next = wither_xform(c_next + v_next * edge_sign, side, y);
    vec2 dir = p_next - p_prev;
    float len_sq = dot(dir, dir);
    vec2 normal = len_sq > 0.0001 ? vec2(-dir.y, dir.x) * inversesqrt(len_sq) : vec2(0.0, -1.0);
    float half_w = is_lit > 0.5 ? 1.275 : 1.2;
    VERTEX = p + normal * (half_w * rib_sign);
    vec3 col = is_lit > 0.5 ? WITHER_RIM : WITHER_SHADE;
    shade = vec4(col, hold) * COLOR;
  }
}

void fragment() {
  COLOR = shade;
}
