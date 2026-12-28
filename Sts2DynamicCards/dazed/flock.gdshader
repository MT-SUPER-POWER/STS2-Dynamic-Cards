shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float phase;
uniform float flow;
uniform float surge;
varying vec4 tint;

const vec3 AQUA = vec3(0.14117647, 0.79607844, 0.93333334);
const vec3 LILAC = vec3(0.59607846, 0.45490196, 0.93333334);

vec2 orbit_pos(float i, float angle, float p, float s) {
  float x = cos(angle) * (158.0 + 12.0 * sin(i * 2.4) + 12.0 * s);
  float slope = mod(i, 2.0) > 0.5 ? 0.14 : -0.13;
  float y = -80.0 + sin(angle) * 44.0 + x * slope;
  y += sin(angle * 3.0 + i + p * 3.7) * 6.0;
  return vec2(x, y);
}

float orbit_vis(vec2 pos, float depth) {
  float behind = smoothstep(-0.65, 0.05, depth);
  return max(behind, smoothstep(67.0, 117.0, abs(pos.x))) * (0.78 + 0.22 * depth);
}

void vertex() {
  float kind = CUSTOM0.x;
  if (kind < 0.5) {
    float i = CUSTOM0.y;
    float j = UV.x;
    float edge_sign = UV.y;
    float angle = TAU * i / 5.0 + flow;
    float span_a = 0.45 + surge * 0.58;
    float t = j / 12.0;
    float a = angle - t * span_a;
    vec2 p = orbit_pos(i, a, phase, surge);
    float j_prev = max(j - 1.0, 0.0);
    float j_next = min(j + 1.0, 12.0);
    vec2 p_prev = orbit_pos(i, angle - (j_prev / 12.0) * span_a, phase, surge);
    vec2 p_next = orbit_pos(i, angle - (j_next / 12.0) * span_a, phase, surge);
    vec2 dir = p_next - p_prev;
    float len_sq = dot(dir, dir);
    vec2 normal = len_sq > 0.0001 ? vec2(-dir.y, dir.x) * inversesqrt(len_sq) : vec2(0.0, -1.0);
    float half_w = (1.1 + surge) * 1.15;
    VERTEX = p + normal * (edge_sign * half_w);
    float fade = orbit_vis(p, sin(a)) * (1.0 - t);
    vec3 col = mod(i, 2.0) < 0.5 ? AQUA : LILAC;
    float alpha = abs(edge_sign) < 0.5 ? fade * (0.4 + 0.4 * surge) : 0.0;
    tint = vec4(col, alpha) * COLOR;
  } else {
    vec2 pos = vec2(0.0);
    float idx = 0.0;
    float span = 0.0;
    float roll = 0.0;
    vec3 col = AQUA;
    float alpha = 0.0;

    if (kind < 1.5) {
      float i = CUSTOM0.y;
      float angle = TAU * i / 5.0 + flow;
      pos = orbit_pos(i, angle, phase, surge);
      float depth = sin(angle);
      float vis = orbit_vis(pos, depth);
      idx = i;
      if (vis > 0.01) {
        span = 0.85 + depth * 0.23;
        roll = cos(angle) * 0.52 + sin(phase * 3.6 + i) * 0.23;
        col = mod(i, 2.0) < 0.5 ? AQUA : LILAC;
        alpha = vis;
      }
    } else {
      float side = CUSTOM0.y;
      float beat_s = phase * 1.66 + side;
      float y = 144.0 + 36.0 * cos(beat_s) - surge * 74.0;
      float arc = atan(y * 0.71, side * 152.0);
      float x = 152.0 + sin(arc * 4.0 - flow) * (7.0 + 4.0 * surge) + 3.0 * cos(arc * 7.0 + phase);
      pos = vec2(side * (x + 5.0 * sin(beat_s)), y);
      idx = side + 7.0;
      span = 0.83;
      roll = -side * (0.54 + 0.21 * sin(beat_s));
      col = side < 0.0 ? LILAC : AQUA;
      alpha = 1.0;
    }

    if (CUSTOM0.z > 0.5) {
      VERTEX = pos + VERTEX * (1.85 * span);
    } else {
      float wing_side = UV.x;
      float beat = phase * (16.0 + sin(idx) * 2.0) + idx * 3.7;
      float pitch = 0.64 + 0.54 * sin(beat);
      float flap = pitch + wing_side * 0.16 * cos(beat);
      vec2 raw_axis = vec2(wing_side * cos(flap), -0.53 * sin(flap));
      float cr = cos(roll);
      float sr = sin(roll);
      vec2 axis = vec2(raw_axis.x * cr - raw_axis.y * sr, raw_axis.x * sr + raw_axis.y * cr);
      vec2 down = vec2(-sr, cr);
      VERTEX = pos + axis * (VERTEX.x * span) + down * (VERTEX.y * span);
    }

    vec3 tip = mix(col, vec3(1.0), 0.74);
    vec3 final_col = UV.y > 0.5 ? tip : col;
    tint = vec4(final_col, alpha) * COLOR;
  }
}

void fragment() {
  COLOR = tint;
}
