shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float elapsed;
uniform bool has_surface;
varying vec4 shade;

const vec2 CORE = vec2(8.0, -61.0);
const vec2 ORBIT_RADII = vec2(111.0, 53.0);
const float SLOPE = 0.11;
const float SHARDS = 19.0;
const float TURN = 1.16;
const float STAGGER = 0.16;
const float IMPACT = 1.32;
const float PEAK = 1.50;
const float DURATION = 2.05;

const vec3 SHALE[6] = vec3[6](
  vec3(-1.0, -0.05, 0.0),
  vec3(-0.29, -0.45, 0.0),
  vec3(1.0, 0.09, 0.0),
  vec3(0.26, 0.32, 0.0),
  vec3(0.15, -0.07, 0.36),
  vec3(-0.25, 0.03, -0.28)
);

const vec3 COL_DARK = vec3(0.06274510, 0.04313726, 0.16862746);
const vec3 COL_COOL = vec3(0.72549020, 0.69411765, 1.00000000);
const vec3 COL_HOT = vec3(1.00000000, 0.43921569, 0.40000000);
const vec3 LIGHT_DIR = vec3(-0.38, -0.83, 0.4);

float void_orbit_progress(float i) {
  if (elapsed < 0.0 || elapsed >= PEAK) {
    return 0.0;
  }
  float delay = STAGGER * (0.5 - 0.5 * cos(i * TAU / (SHARDS - 1.0)));
  float u = clamp((elapsed - delay) / TURN, 0.0, 1.0);
  return u * u * (1.82 - 0.82 * u);
}

vec2 void_rim_point(float i, float angle, float at) {
  vec2 ray = vec2(cos(angle), sin(angle));
  float dist = pow(pow(abs(ray.x), 7.0) + pow(abs(ray.y), 7.0), -1.0 / 7.0);
  return ray * dist * vec2(154.0, 216.0) + ray * (8.0 * sin(at * 1.67 + i * 5.3));
}

vec2 void_shard_pos(float i, float progress) {
  float origin = (elapsed >= 0.0 && elapsed < PEAK) ? (phase - elapsed) : phase;
  float start = i * TAU / SHARDS + origin * 0.23 + 0.105 * sin(i * 4.6 + origin * 0.55);
  float sweep = TAU * progress;
  vec2 outer = void_rim_point(i, start + sweep, phase);
  if (!has_surface) {
    return outer;
  }
  float left = 0.85 + mod(PI + 0.27 - start - 0.85, TAU);
  float right = 0.85 + mod(-0.27 - start - 0.85, TAU);
  float gate = min(left, right);
  float entry = sweep - gate;
  if (entry <= -0.43) {
    return outer;
  }
  float side = left < right ? -1.0 : 1.0;
  vec2 radial = void_rim_point(i, start, origin) - CORE;
  radial.y += radial.x * SLOPE;
  vec2 scaled = side * radial / ORBIT_RADII;
  float arc = mod(atan(scaled.y, scaled.x), TAU);
  float inner_a = arc * entry / (TAU - gate);
  vec2 inner = vec2(cos(inner_a), sin(inner_a)) * ORBIT_RADII;
  inner.y -= inner.x * SLOPE;
  float plunge = clamp((progress - 0.53) / 0.47, 0.0, 1.0);
  inner *= (1.0 - plunge * plunge) * side;
  return mix(outer, CORE + inner, smoothstep(-0.43, 0.44, entry));
}

vec3 void_spin(vec3 v, float az, float roll) {
  float cx = cos(roll);
  float sx = sin(roll);
  vec3 rx = vec3(v.x, v.y * cx - v.z * sx, v.y * sx + v.z * cx);
  float cz = cos(az);
  float sz = sin(az);
  return vec3(rx.x * cz - rx.y * sz, rx.x * sz + rx.y * cz, rx.z);
}

void vertex() {
  // CUSTOM0 = (i, j, tip, corner_k)
  float i = CUSTOM0.x;
  int j = int(round(CUSTOM0.y));
  int tip = int(round(CUSTOM0.z));
  int corner = int(round(CUSTOM0.w));
  int next_j = (j + 1) % 4;

  float progress = void_orbit_progress(i);
  float vis = elapsed >= PEAK ? smoothstep(PEAK, DURATION, elapsed) : (1.0 - smoothstep(0.86, 1.0, progress));
  if (vis < 0.03) {
    VERTEX = vec2(0.0);
    shade = vec4(0.0);
  } else {
    vec2 pos = void_shard_pos(i, progress);
    float span = (11.5 + 5.5 * sin(i * 2.83)) * vis * (1.0 + 0.14 * sin(progress * PI));
    vec2 to_pos = pos - CORE;
    float tangent = atan(to_pos.y, to_pos.x) + PI * 0.5;
    float roll = i * 2.73 + phase * 1.75 + progress * 5.3;
    float az = tangent + 0.4 * sin(i + phase);

    vec3 v0 = void_spin(SHALE[j], az, roll);
    vec3 v1 = void_spin(SHALE[next_j], az, roll);
    vec3 vt = void_spin(SHALE[tip], az, roll);
    vec3 normal = normalize(cross(v1 - v0, vt - v0));
    if (tip == 5) {
      normal = -normal;
    }
    if (normal.z <= 0.01) {
      VERTEX = pos;
      shade = vec4(0.0);
    } else {
      vec3 chosen = corner == 0 ? v0 : (corner == 1 ? v1 : vt);
      VERTEX = pos + chosen.xy * span;
      float heat = smoothstep(0.68, 0.96, progress);
      vec3 tint = mix(COL_COOL, COL_HOT, heat);
      float rim_mix = 0.13 + 0.19 * sin(progress * PI);
      float val = 0.23 + 0.88 * dot(normal, LIGHT_DIR) + 0.24 * (1.0 - normal.z);
      vec3 col = mix(COL_DARK, tint, clamp(val, 0.02, 1.0));
      vec3 final_col = corner < 2 ? mix(col, tint, rim_mix) : col;
      shade = vec4(final_col, 1.0) * COLOR;
    }
  }
}

void fragment() {
  COLOR = shade;
}
