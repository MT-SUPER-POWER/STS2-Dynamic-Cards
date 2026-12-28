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
  float kind = INSTANCE_CUSTOM.x;
  vec2 pos = vec2(0.0);
  float radius = 0.0;
  vec3 col = AQUA;
  float alpha = 0.0;

  if (kind < 0.5) {
    float i = INSTANCE_CUSTOM.y;
    float j = INSTANCE_CUSTOM.z;
    float angle = TAU * i / 5.0 + flow;
    float t = j / 12.0;
    float a = angle - t * (0.45 + surge * 0.58);
    vec2 pt = orbit_pos(i, a, phase, surge);
    float fade = orbit_vis(pt, sin(a)) * (1.0 - t);
    float drift_ang = i * 7.3 + j * 2.4 + phase * 2.6;
    pos = pt + vec2(cos(drift_ang), sin(drift_ang)) * (3.0 + 11.0 * t);
    radius = (1.1 + 0.57 * sin(j * 3.8 + phase * 5.2)) * 3.2;
    col = mod(i, 2.0) < 0.5 ? AQUA : LILAC;
    alpha = fade * 0.95;
  } else if (kind < 1.5) {
    float i = INSTANCE_CUSTOM.y;
    float angle = TAU * i / 5.0 + flow;
    pos = orbit_pos(i, angle, phase, surge);
    float depth = sin(angle);
    float vis = orbit_vis(pos, depth);
    if (vis > 0.01) {
      float span = 0.85 + depth * 0.23;
      radius = 44.0 * span;
      col = mod(i, 2.0) < 0.5 ? AQUA : LILAC;
      alpha = vis * 0.47;
    }
  } else {
    float side = INSTANCE_CUSTOM.y;
    float beat = phase * 1.66 + side;
    float y = 144.0 + 36.0 * cos(beat) - surge * 74.0;
    float arc = atan(y * 0.71, side * 152.0);
    float x = 152.0 + sin(arc * 4.0 - flow) * (7.0 + 4.0 * surge) + 3.0 * cos(arc * 7.0 + phase);
    pos = vec2(side * (x + 5.0 * sin(beat)), y);
    radius = 44.0 * 0.83;
    col = side < 0.0 ? LILAC : AQUA;
    alpha = 0.47;
  }

  VERTEX = pos + VERTEX * radius;
  tint = vec4(col, alpha) * COLOR;
}

void fragment() {
  COLOR = texture(TEXTURE, vec2(UV.x, 1.0 - UV.y)) * tint;
}
