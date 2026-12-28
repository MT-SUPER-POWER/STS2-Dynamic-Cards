const float WITHER_PROFILE[13] = float[13](
  0.0, 0.53, 0.86, 1.0, 1.29, 1.74, 2.0, 2.30, 2.78, 3.0, 3.27, 3.70, 4.0
);
const float WITHER_RADII_0[13] = float[13](
  6.5, 7.2, 8.1, 9.0, 7.6, 7.1, 8.1, 6.8, 6.6, 7.4, 6.8, 5.9, 3.1
);
const float WITHER_RADII_1[13] = float[13](
  5.1, 4.1, 5.3, 8.8, 5.2, 4.7, 7.8, 4.5, 4.4, 6.9, 5.8, 5.0, 2.3
);
const float WITHER_RADII_2[13] = float[13](
  4.9, 3.5, 4.4, 8.1, 4.2, 3.9, 7.3, 3.9, 3.7, 6.6, 4.5, 2.0, 0.15
);
const float WITHER_SPACING[3] = float[3](17.5, 20.5, 22.0);
const float WITHER_TIP_LEN[3] = float[3](14.5, 16.0, 25.0);
const float WITHER_SIZES[4] = float[4](0.95, 1.04, 0.96, 0.77);

const vec3 WITHER_SHADE = vec3(0.06274510, 0.04705882, 0.10588235);
const vec3 WITHER_RIM = vec3(0.70588237, 0.05490196, 0.32549021);
const vec3 WITHER_BACK = vec3(0.14509805, 0.28627452, 0.34509805);

vec2 wither_xform(vec2 p, float side, float y) {
  return vec2(side * (145.0 - p.x), y + p.y);
}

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

float wither_radius(int stage, int row) {
  if (stage == 0) {
    return WITHER_RADII_0[row];
  } else if (stage == 1) {
    return WITHER_RADII_1[row];
  }
  return WITHER_RADII_2[row];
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

vec2 wither_bone_sample(int row, vec2 b0, vec2 b1, vec2 b2, vec2 b3, vec2 b4) {
  float u = WITHER_PROFILE[row];
  if (u < 1.0) {
    return mix(b0, b1, u);
  } else if (u < 2.0) {
    return mix(b1, b2, u - 1.0);
  } else if (u < 3.0) {
    return mix(b2, b3, u - 2.0);
  }
  return mix(b3, b4, u - 3.0);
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

vec2 wither_wrist_raw(int j, vec2 wrist) {
  if (j == 0) return wrist + vec2(-1.0, -6.0);
  if (j == 1) return wrist + vec2(9.0, 4.0);
  if (j == 2) return vec2(-40.0, 7.0);
  if (j == 3) return vec2(-17.0, 22.0);
  if (j == 4) return vec2(-44.0, 22.0);
  if (j == 5) return vec2(-20.0, 32.0);
  if (j == 6) return vec2(-37.0, 39.0);
  if (j == 7) return vec2(-16.0, 37.0);
  if (j == 8) return vec2(-18.0, 53.0);
  if (j == 9) return vec2(-7.0, 39.0);
  if (j == 10) return vec2(0.0, 56.0);
  return vec2(0.0, 42.0);
}
