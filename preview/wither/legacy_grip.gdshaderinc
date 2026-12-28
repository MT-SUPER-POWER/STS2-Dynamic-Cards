#include "res://Sts2DynamicCards/wither/wither_grip.gdshaderinc"

const float WITHER_SPACING[3] = float[3](17.5, 20.5, 22.0);
const float WITHER_TIP_LEN[3] = float[3](14.5, 16.0, 25.0);
const vec3 WITHER_BACK = vec3(0.14509805, 0.28627452, 0.34509805);

// Returns vec4(y, cycle, hold, pulse) for the given side (-1 or +1).
vec4 wither_hand_state(float side, float clock, float surge) {
  float stride = clock * 0.239 + (side < 0.0 ? 0.22 : 0.72);
  float cycle = fract(stride);
  float hold = smoothstep(0.0, 0.17, cycle) * (1.0 - smoothstep(0.74, 0.99, cycle));
  float plant = 18.0 + 82.0 * sin(floor(stride) * 2.31 + side * 1.7);
  float y = plant + 46.0 * (1.0 - smoothstep(0.0, 0.28, cycle)) + 24.0 * smoothstep(0.64, 1.0, cycle);
  float pulse = 1.0 - smoothstep(0.0, 0.22, abs((198.0 - y) / 420.0 - 1.27 * surge));
  return vec4(y, cycle, hold, pulse);
}

// Computes the 5 articulated bone joints for finger idx (0..3) and returns grip.
float wither_finger_bones(
  int idx, int stage, float clock, float y, float cycle, float hold,
  out vec2 b0, out vec2 b1, out vec2 b2, out vec2 b3, out vec2 b4
) {
  float fi = float(idx);
  float fs = float(stage);
  vec2 wrist = vec2(-29.0 + 4.0 * (1.0 - hold), 1.5);
  float t = cycle - (0.023 + 0.008 * fs) * fi;
  float press = smoothstep(0.02, 0.30 - 0.05 * fs, t) * (1.0 - smoothstep(0.60, 0.88, t));
  float flex = 0.5 + 0.5 * sin(clock * 4.1 - 1.23 * fi + y * 0.014);
  float contact_y = (fi - 1.5) * WITHER_SPACING[stage];
  float room = 1.0 - smoothstep(-46.0, 21.0, y + contact_y);
  float grip = press * (0.78 + 0.22 * flex);
  float size_ratio = WITHER_SIZES[idx];
  float fan = (fi - 1.4) * (0.17 + 0.05 * fs - grip * 0.11) - 0.28 - 0.06 * flex;
  b0 = wrist + vec2(0.9, 7.0) * fi;
  vec2 joint = vec2(-14.5 + 6.3 * room - 1.9 * abs(fi - 1.0) - 3.0 * (1.0 - grip), contact_y + 4.0 * flex);
  b1 = joint;
  float turn = 0.74 + 0.38 * (1.0 - grip) - 0.46 * room;
  float dip = 0.68 + 0.29 * (1.0 - grip) - 0.59 * grip * room;
  float curl = 0.91 + 0.27 * (1.0 - flex) - 0.53 * grip * room;
  joint += vec2(cos(fan), sin(fan)) * (18.0 * size_ratio * cos(turn));
  b2 = joint;
  float a2 = fan + 0.32 + 0.14 * flex;
  joint += vec2(cos(a2), sin(a2)) * (15.0 * size_ratio * cos(dip));
  b3 = joint;
  float hook = 0.73 - 0.22 * grip + (stage == 2 ? 0.38 * grip : 0.0);
  float a3 = fan + hook;
  joint += vec2(cos(a3), sin(a3)) * (WITHER_TIP_LEN[stage] * size_ratio * cos(curl));
  b4 = joint;
  float overlap = max(0.0, joint.x - (17.0 + 30.0 * room));
  b1.x -= overlap * 0.61;
  b2.x -= overlap * 0.74;
  b3.x -= overlap * 0.87;
  b4.x -= overlap * 1.00;
  return grip;
}

// Computes local center and half-width normal v for a finger row.
void wither_row_frame(
  int row, int idx, int stage, vec2 b0, vec2 b1, vec2 b2, vec2 b3, vec2 b4,
  out vec2 center, out vec2 half_v
) {
  center = wither_bone_sample(row, b0, b1, b2, b3, b4);
  vec2 prev = wither_bone_sample(max(0, row - 1), b0, b1, b2, b3, b4);
  vec2 next = wither_bone_sample(min(12, row + 1), b0, b1, b2, b3, b4);
  vec2 dir = next - prev;
  float len_sq = dot(dir, dir);
  vec2 tangent = len_sq > 0.000001 ? dir * inversesqrt(len_sq) : vec2(1.0, 0.0);
  half_v = vec2(tangent.y, -tangent.x) * (wither_radius(stage, row) * WITHER_SIZES[idx]);
}
