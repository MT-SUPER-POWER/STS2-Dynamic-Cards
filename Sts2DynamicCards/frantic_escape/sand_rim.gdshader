shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform vec2 medallion;

uniform float danger;
uniform float vanish;
varying vec4 shade;

const vec3 INK = vec3(53.0, 20.0, 36.0) / 255.0;
const vec3 OCHRE = vec3(213.0, 128.0, 41.0) / 255.0;
const vec3 SAND = vec3(243.0, 181.0, 71.0) / 255.0;
const vec3 SUN = vec3(255.0, 225.0, 147.0) / 255.0;
const vec3 SHALE = vec3(29.0, 54.0, 85.0) / 255.0;
const vec3 SLATE = vec3(87.0, 134.0, 171.0) / 255.0;

float clearance(vec2 p) {
  if (p.y > -112.0) return 1.0;
  float banner = smoothstep(115.,137.,-p.y)*(1.-smoothstep(190.,207.,-p.y));
  float clear = 1.-banner*(1.-smoothstep(159.,173.,abs(p.x)));
  return clear*smoothstep(30.,39.,length(p-medallion));
}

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

void speck_vertex(vec2 p, float radius, float angle, vec4 color, int corner,
    out vec2 pos, out vec4 col) {
  vec2 axis = vec2(cos(angle), sin(angle)) * radius;
  vec2 cross_v = vec2(axis.y, -axis.x);
  pick_quad(p - axis, p - cross_v, p + axis, p + cross_v,
    color, vec4(color.rgb * 0.72, color.a), corner, pos, col);
}

void vertex() {
  int q_idx = int(round(CUSTOM0.z));
  int corner = int(round(CUSTOM0.w));
  vec2 pos = vec2(0.0);
  vec4 col = vec4(0.0);

  // Whirlpool particles around the energy medallion when danger > 0.18.
  if (danger > 0.18 && vanish < 1.0) {
    float seed = VERTEX.x;
    float opacity = smoothstep(0.18, 0.62, danger) * (1.0 - vanish);
    float life = fract(VERTEX.y + phase * UV.x);
    float angle = seed + 3.7 * life + phase;
    vec2 p = medallion + vec2(cos(angle), sin(angle)) * mix(50.0, 27.0, life);
    float fade = opacity * sin(PI * life) * clearance(p);
    if (int(round(CUSTOM0.y)) % 16 == 0) {
      chip_vertex(p, 3.3 * (1.0 - life), angle * 2.0, fade, q_idx, corner, pos, col);
    } else {
      speck_vertex(p, UV.y, angle, vec4(SAND, fade), corner, pos, col);
    }
  }

  VERTEX = pos;
  shade = col * COLOR;
}

void fragment() {
  COLOR = shade;
}
