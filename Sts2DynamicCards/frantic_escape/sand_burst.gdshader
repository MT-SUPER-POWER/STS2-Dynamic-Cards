shader_type canvas_item;
render_mode unshaded;

uniform float age;
varying vec4 shade;

const vec2 CONTACT = vec2(80.0, -17.0);
const float STRIKE = 0.044;
const vec3 INK = vec3(53.0, 20.0, 36.0) / 255.0;
const vec3 OCHRE = vec3(213.0, 128.0, 41.0) / 255.0;
const vec3 SUN = vec3(255.0, 225.0, 147.0) / 255.0;
const vec3 SHALE = vec3(29.0, 54.0, 85.0) / 255.0;
const vec3 SLATE = vec3(87.0, 134.0, 171.0) / 255.0;

void pick_quad(vec2 a, vec2 b, vec2 c, vec2 d, vec4 top, vec4 bottom, int corner,
    out vec2 pos, out vec4 col) {
  if (corner == 0) {
    pos = a; col = top;
  } else if (corner == 1) {
    pos = b; col = top;
  } else if (corner == 2) {
    pos = c; col = bottom;
  } else {
    pos = d; col = bottom;
  }
}

void chip_vertex(vec2 p, float radius, float angle, float fade, int q_idx, int corner,
    out vec2 pos, out vec4 col) {
  vec2 x = vec2(cos(angle), sin(angle)) * radius;
  vec2 y = vec2(x.y, -x.x);
  vec2 a = p - x - y * 0.23;
  vec2 b = p + x * 0.2 - y;
  vec2 c = p + x - y * 0.44;
  vec2 d = p + x * 0.69 + y * 0.58;
  vec2 e = p - x * 0.67 + y;
  if (q_idx == 0) {
    pick_quad(a, c, d, e, vec4(SHALE, fade), vec4(INK, fade), corner, pos, col);
  } else if (q_idx == 1) {
    pick_quad(a, b, c, p + y * 0.12, vec4(SLATE, fade), vec4(SHALE, fade), corner, pos, col);
  } else {
    pick_quad(b, c, c - x * 0.08 + y * 0.36, p - y * 0.77, vec4(SUN, fade), vec4(OCHRE, fade), corner, pos, col);
  }
}

void vertex() {
  int i = int(round(CUSTOM0.x));
  bool rock = CUSTOM0.y > 0.5;
  int q_idx = int(round(CUSTOM0.z));
  int corner = int(round(CUSTOM0.w));
  vec2 pos = vec2(0.0);
  vec4 col = vec4(0.0);

  float fi = float(i);
  float seed = fi * 2.399963;
  bool mist = (i % 4) == 0;
  float delay = STRIKE + (mist ? 0.07 : 0.031) * (0.5 + 0.5 * sin(seed * 3.872));
  float t = (age - delay) / (0.56 + 0.23 * sin(seed * 5.19));
  if (t > 0.0 && t < 1.0) {
    float angle = 0.30 + (rock ? 0.49 : 0.74) * sin(seed) + 0.16 * cos(fi * 4.73);
    vec2 direction = vec2(cos(angle), sin(angle));
    float reach = 140.0 + 137.0 * (0.5 + 0.5 * sin(fi * 9.53)) + 16.0 * cos(seed * 6.0);
    vec2 start = mist ? vec2(15.0 + 31.0 * cos(seed * 2.7), -15.0 + 12.0 * sin(seed * 3.0)) : CONTACT;
    float distance = reach * (1.0 - exp(-5.7 * t));
    vec2 p = start + direction * distance;
    p.y += (rock ? 134.0 : 79.0) * t * t - 37.0 * t;
    float alpha = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.27, 0.94, t));
    float width = 0.9 + 0.66 * sin(seed * 1.37);
    if (rock) {
      chip_vertex(p, 2.7 + 2.6 * width, seed + t * 8.0, alpha, q_idx, corner, pos, col);
    } else {
      float stretch = 1.0 + 7.5 * exp(-8.0 * t);
      float a_s = angle - PI * 0.5;
      vec2 axis = vec2(cos(a_s), sin(a_s)) * width;
      vec2 cross_v = vec2(axis.y, -axis.x) * stretch;
      vec3 base_rgb = (i % 3 != 0) ? SUN : OCHRE;
      float final_a = alpha * (mist ? 0.54 : 1.0);
      pick_quad(p - axis, p - cross_v, p + axis, p + cross_v,
        vec4(base_rgb, final_a), vec4(base_rgb * 0.72, final_a), corner, pos, col);
    }
  }

  VERTEX = pos;
  shade = col * COLOR;
}

void fragment() {
  COLOR = shade;
}
