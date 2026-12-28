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
const float WITHER_SIZES[4] = float[4](0.95, 1.04, 0.96, 0.77);

const vec3 WITHER_SHADE = vec3(0.06274510, 0.04705882, 0.10588235);
const vec3 WITHER_RIM = vec3(0.70588237, 0.05490196, 0.32549021);

vec2 wither_xform(vec2 p, float side, float y) {
  return vec2(side * (145.0 - p.x), y + p.y);
}

float wither_radius(int stage, int row) {
  if (stage == 0) {
    return WITHER_RADII_0[row];
  } else if (stage == 1) {
    return WITHER_RADII_1[row];
  }
  return WITHER_RADII_2[row];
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
