shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float elapsed;
uniform float surge;
varying vec2 point;
varying vec2 local;
varying float pop;
varying float opacity;
varying float wobble;
varying float seed;

void vertex() {
  bool quiet = INSTANCE_ID < 6;
  float id = float(INSTANCE_ID) - 6.0;
  float vent = quiet ? id : floor(id / 4.0);
  float child = quiet ? 0.0 : mod(id, 4.0);
  seed = id * 2.39996 + 0.6;
  float rate = quiet ? 0.60 : 2.35 + 0.45 * sin(vent * 9.1) + child * 0.29;
  float beat = (quiet ? phase : elapsed) * rate + 0.43 + vent * 0.618 - child * 0.185;
  float life = fract(beat);
  float rise = min(1.0, life / 0.72);
  float cycle = floor(beat) * 4.1 + seed;
  pop = smoothstep(0.71, 1.0, life);
  wobble = sin(seed + life * 10.0);
  float scale = child == 0.0 ? 1.0 : 0.67 - child * 0.13;
  float radius = INSTANCE_CUSTOM.z * scale * (0.92 + 0.13 * cos(cycle));
  radius *= quiet ? 0.46 : 0.72 + 0.34 * surge;
  radius *= 0.23 + 0.58 * smoothstep(0.0, 0.44, life) + 0.24 * smoothstep(0.50, 0.72, life);
  vec2 center = INSTANCE_CUSTOM.xy;
  center.y -= INSTANCE_CUSTOM.w * rise * (0.82 + 0.18 * rise);
  center.x += (child == 0.0 ? 4.0 : 11.0) * sin(cycle) + 3.3 * wobble;
  // Deflect whole bubbles around the emblem before they reach the mask.
  vec2 from_mark = center - vec2(125, 92);
  vec2 clearance = vec2(72.0, 66.0) + radius;
  center = vec2(125, 92) + from_mark / min(1.0, length(from_mark / clearance));
  center = clamp(center, vec2(7.0, 21.0) + radius, vec2(243.0, 172.0) - radius);
  opacity = smoothstep(0.0, 0.12, life) * (quiet ? 0.70 : min(1.0, surge * 1.6));
  // Six sparse streams in hand. Collapse unused quads before rasterization.
  if (!quiet && surge <= 0.0) {
    radius = 0.0;
  }
  local = (UV - 0.5) * (2.4 + 2.1 * pop);
  vec2 axis = vec2(1.0 + 0.08 * wobble, 1.10 - 0.07 * wobble - 0.13 * rise);
  point = center + local * radius * axis;
  VERTEX = point;
}

float spot(vec2 p, vec2 center, float radius) {
  return 1.0 - smoothstep(radius * 0.66, radius, length(p - center));
}

void fragment() {
  // Fade before the bevel, type plaque, banner and central emblem.
  vec2 inset = min(point - vec2(5, 17), vec2(245, 174) - point);
  float mask = smoothstep(0.0, 5.0, min(inset.x, inset.y));
  float safe = length((point - vec2(125, 92)) / vec2(70, 65));
  mask *= smoothstep(0.98, 1.07, safe);
  vec2 p = local;
  p.x += 0.10 * p.y * wobble + 0.09 * p.y * p.y;
  float r = length(p);
  float aa = clamp(fwidth(r), 0.025, 0.25);
  // Inked teal underside, translucent middle and a sharp lime reflection.
  vec3 ink = mix(vec3(0.12, 0.55, 0.24), vec3(0.56, 0.91, 0.14), 0.5 - p.y * 0.42);
  float shadow = smoothstep(0.72 - aa, 0.72 + aa, length(p - vec2(0.09, -0.13)));
  ink = mix(ink, vec3(0.005, 0.24, 0.20), shadow * 0.90);
  float edge = smoothstep(0.82 - aa, 0.82 + aa, r);
  ink = mix(ink, vec3(0.84, 1.0, 0.24), edge * smoothstep(-1.0, 0.7, p.x - p.y));
  float shine = spot(p * vec2(1.0, 1.48), vec2(0.27, -0.81), 0.26);
  shine += spot(p, vec2(-0.14, -0.68), 0.095);
  shine += 0.62 * smoothstep(0.72, 0.88, p.y - 0.7 * p.x) * (1.0 - smoothstep(0.68, 0.79, r));
  ink = mix(ink, vec3(0.99, 1.0, 0.70), shine);
  float alpha = (1.0 - smoothstep(1.0 - aa, 1.0 + aa, r)) * (0.27 + 0.71 * max(edge, max(shadow, shine)));

  if (pop > 0.0) {
    // The skin opens, leaving a broken ring and three separating beads.
    float split = smoothstep(0.0, 0.22, pop);
    float rim = 1.0 - smoothstep(0.06, 0.15 + aa, abs(r - 1.0 - pop * 0.46));
    float arcs = smoothstep(-0.4, 0.2, sin(p.x * 5.0 + p.y * 3.0 + seed));
    float beads = 0.0;
    for (int i = 0; i < 3; i++) {
      float angle = seed + float(i) * 2.094;
      vec2 d = vec2(cos(angle), sin(angle)) * (0.88 + 0.92 * pop);
      beads += spot(p, d, 0.24 - 0.08 * pop);
    }
    ink = mix(ink, vec3(0.92, 1.0, 0.54), split);
    alpha = mix(alpha, max(beads, rim * arcs), split) * (1.0 - pop * pop);
  }
  COLOR *= vec4(ink, alpha * mask * opacity);
}
