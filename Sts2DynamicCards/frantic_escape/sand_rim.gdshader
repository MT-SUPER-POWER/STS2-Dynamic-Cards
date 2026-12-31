shader_type canvas_item;
render_mode unshaded;

#include "res://Sts2DynamicCards/frantic_escape/current.gdshaderinc"

uniform float vanish;
varying vec4 shade;

const vec3 INK = vec3(53.0, 20.0, 36.0) / 255.0;
const vec3 OCHRE = vec3(213.0, 128.0, 41.0) / 255.0;
const vec3 SAND = vec3(243.0, 181.0, 71.0) / 255.0;
const vec3 SUN = vec3(255.0, 225.0, 147.0) / 255.0;
const vec3 SHALE = vec3(29.0, 54.0, 85.0) / 255.0;
const vec3 SLATE = vec3(87.0, 134.0, 171.0) / 255.0;

vec2 edge_point(float distance, float offset) {
  float s = mod(distance + 690.0, 1380.0) - 690.0;
  float u = min(abs(s), 690.0 - abs(s));
  vec2 side = vec2(s < 0.0 ? -1.0 : 1.0, abs(s) > 345.0 ? -1.0 : 1.0);
  if (u <= 120.0) return side * vec2(u, 209.0 + offset);
  if (u >= 164.0) return side * vec2(148.0 + offset, 345.0 - u);
  float a = (u - 120.0) * PI / 88.0;
  return side * (vec2(120.0, 181.0) + (28.0 + offset) * vec2(sin(a), cos(a)));
}

float clearance(vec2 p) {
  if (p.y > -112.0) return 1.0;
  return clear_of_title(p) * smoothstep(30.0, 39.0, length(p - medallion));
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
  int kind = int(round(CUSTOM0.x));
  int q_idx = int(round(CUSTOM0.z));
  int corner = int(round(CUSTOM0.w));
  vec2 pos = vec2(0.0);
  vec4 col = vec4(0.0);

  if (kind == 0) {
    // Shoulder: 3 fixed stones opposite the energy medallion, 6 quads each.
    float seed = VERTEX.x;
    float base_w = VERTEX.y;
    float start = UV.x;
    float length_val = UV.y;
    float wave = sin(phase * 1.88 - 0.032 * start + 1.0);
    float size_v = 0.72 + 0.38 * danger + 0.12 * wave;
    float w = base_w * size_v * 0.85;
    float d = 1.9 * sin(seed) + wave * 1.3;
    float end_s = start + length_val;
    float s = start + length_val * 0.41;
    vec2 heel = edge_point(start - 4.0, d - w * 0.55);
    vec2 root = edge_point(s + 3.0, d - w * 0.89);
    vec2 point = edge_point(end_s, d - w * 0.05);
    vec2 crown = edge_point(s + 3.0, d + w * 1.08);
    vec2 edge = edge_point(start + 3.0, d + w * 0.56);
    vec2 ridge = edge_point(s + 5.0, d + w * 0.30);
    if (q_idx == 0) {
      pick_quad(heel, root, point, ridge, vec4(INK, 1.0), vec4(SHALE, 1.0), corner, pos, col);
    } else if (q_idx == 1) {
      pick_quad(heel, ridge, crown, edge, vec4(SHALE, 1.0), vec4(INK, 1.0), corner, pos, col);
    } else if (q_idx == 2) {
      pick_quad(ridge, point, crown, crown, vec4(SLATE, 1.0), vec4(SHALE, 1.0), corner, pos, col);
    } else if (q_idx == 3) {
      pick_quad(edge, crown, point, mix(crown, ridge, 0.31), vec4(OCHRE, 1.0), vec4(SUN, 1.0), corner, pos, col);
    } else if (q_idx == 4) {
      pick_quad(heel, edge, mix(crown, ridge, 0.31), mix(edge, ridge, 0.35), vec4(INK, 1.0), vec4(OCHRE, 1.0), corner, pos, col);
    } else {
      vec2 tip = mix(root, ridge, 0.45);
      pick_quad(heel, tip, ridge, mix(heel, ridge, 0.27), vec4(SLATE, 1.0), vec4(SHALE, 1.0), corner, pos, col);
    }
    pos.y *= -1.0;
  } else if (kind == 1) {
    // Stream rocks: every 34th trajectory from the sand procession.
    float clock = mix(phase, travel, 0.72);
    float seed = VERTEX.x;
    float s = VERTEX.y + clock * UV.x + bed_shift;
    float u = s * TAU / 1380.0;
    float grain = UV.y;
    float spray = smoothstep(0.25, 1.0, grain) * (0.53 + 0.47 * sin(clock * 1.8 + 4.0 * u + seed));
    vec2 layer = layer_at(s);
    float r = -4.0 + 5.0 * layer.y + 8.0 * grain + spray * (16.0 + 13.0 * danger) * (0.36 + 1.2 * layer.x);
    r += (4.0 + 16.0 * grain) * (gust_at(front, s) + gust_at(eddy, s));
    vec2 p = edge_point(s, r);
    float opacity = clearance(p) * (0.68 + 0.32 * cos(seed + phase * 2.2));
    opacity *= 1.0 - smoothstep(205.0, 224.0, abs(p.x));
    if (opacity >= 0.01) {
      chip_vertex(p, 2.5 + 2.2 * grain + danger, seed + clock * 1.17, opacity, q_idx, corner, pos, col);
    }
  } else {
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
  }

  VERTEX = pos;
  shade = col * COLOR;
}

void fragment() {
  COLOR = shade;
}
