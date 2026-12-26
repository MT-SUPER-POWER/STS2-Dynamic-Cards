shader_type canvas_item;
render_mode unshaded;

uniform float progress;   // 0..1 over the turn-end lift and recovery
uniform float last_start;

varying vec2 point;
varying vec2 local;
varying float split;
varying float opacity;
varying float seed;
varying float wobble;
varying float leader;

void vertex() {
  // The first six quads belong to the quiet layer. Each remaining group
  // shares one vent, with three smaller bubbles trailing its large one.
  float id = float(INSTANCE_ID) - 6.0;
  float vent = floor(id / 4.0);
  float child = mod(id, 4.0);
  leader = child == 0.0 ? 1.0 : 0.0;
  float size = mix(0.65 - 0.13 * child, 1.0, leader);

  // Work backwards from the final birth. Negative cycles prime the first
  // frame and cycle zero is the last rise, however far apart frames are.
  // Stagger the two banks by about half a beat. Use a slower offset for
  // lifetime so neighbouring columns never empty at the same time.
  float born = last_start * (0.18 + 0.81 * fract(vent * 0.558 + child * 0.27 + 0.04));
  float span = 0.21 + 0.126 * size + 0.154 * fract(vent * 0.13 + child * 0.477 + 0.70);
  // A single longer column finishes last, just inside the left fork.
  bool last = vent == 4.0 && child == 0.0;
  if (last) {
    born = last_start;
    span = 1.0 - born;
  }
  float clock = (progress - born) / span;
  float life = fract(clock);
  seed = id * 2.39996 + floor(clock) * 4.1;
  float rise = min(1.0, life / 0.72);
  split = smoothstep(0.70, 0.98, life);
  opacity = smoothstep(0.0, 0.13, life);
  wobble = sin(seed + rise * 7.6);

  float radius = INSTANCE_CUSTOM.z * size * (1.10 + 0.13 * cos(seed));
  radius *= 0.22 + 0.57 * smoothstep(0.0, 0.44, life) + 0.29 * smoothstep(0.47, 0.72, life);
  if (last) {
    radius *= 0.81;
  }
  vec2 center = INSTANCE_CUSTOM.xy;
  float side = sign(center.x - 125.0);
  float roll = sin(PI * rise);
  center.y -= INSTANCE_CUSTOM.w * rise * (0.83 + 0.29 * rise) * (last ? 1.33 : 1.0);
  center.x += (child == 0.0 ? 4.2 : 10.5) * sin(seed) + 3.3 * wobble + side * 4.2 * roll;

  // The two columns wrap around the emblem. Keep their edges off the
  // gold bevel and allow the shallow bottom vents to roll sideways.
  vec2 d = center - vec2(125, 92);
  center = vec2(125, 92) + d / min(1.0, length(d / (vec2(72, 66) + radius)));
  center = clamp(center, vec2(7, 21) + radius, vec2(243, 172) - radius);
  float squeeze = smoothstep(0.48, 0.71, life) * size;
  vec2 axis = vec2(1.0 + 0.13 * squeeze + 0.07 * wobble, 1.0 + 0.13 * roll - 0.11 * squeeze);
  if (id < 0.0 || clock >= 1.0) {
    radius = 0.0;
  }
  local = (UV - 0.5) * (2.5 + 2.0 * split);
  point = center + local * radius * axis;
  VERTEX = point;
}

float spot(vec2 p, float radius, float aa) {
  return 1.0 - smoothstep(radius - aa, radius + aa, length(p));
}

void fragment() {
  vec2 inset = min(point - vec2(5, 17), vec2(245, 174) - point);
  float mask = smoothstep(0.0, 5.0, min(inset.x, inset.y));
  mask *= smoothstep(0.98, 1.07, length((point - vec2(125, 92)) / vec2(70, 65)));
  vec2 p = local;
  p.x += 0.11 * p.y * wobble + 0.07 * p.y * p.y;
  float r = length(p);
  float aa = clamp(fwidth(r), 0.026, 0.21);

  // A deep lower lip and two cel highlights echo the painted bubbles.
  float shadow = smoothstep(0.70 - aa, 0.70 + aa, length(p - vec2(0.13,-0.17)));
  float lip = smoothstep(0.82 - aa, 0.82 + aa, r);
  float light = smoothstep(-0.65, 0.52, p.x - p.y);
  vec3 ink = mix(vec3(0.35,0.78,0.08), vec3(0.005,0.24,0.19), shadow);
  ink = mix(ink, vec3(0.85,1.0,0.22), lip * light);
  float glint = spot((p - vec2(0.27,-0.55)) * vec2(1.0,1.6), 0.215, aa);
  glint += spot(p - vec2(-0.13,-0.65), 0.085, aa);
  ink = mix(ink, vec3(1.0,1.0,0.72), glint);
  float alpha = (1.0 - smoothstep(1.0 - aa, 1.0 + aa, r)) * (0.27 + 0.71 * max(lip, max(glint,shadow)));

  if (split > 0.0) {
    // First open the thin cap. The lower crescent spreads out and three
    // pieces of the skin peel away, then drop back under gravity.
    float open = smoothstep(0.0, 0.27, split);
    vec2 q = local;
    q.y += 0.12 * sin(seed + q.x * 3.5);
    q.y *= 1.0 + 0.68 * open;
    float ring = length(q) - (0.92 + 0.78 * split);
    float arc = smoothstep(-0.35, 0.55, q.y + 0.38 * sin(q.x * 4.0 + seed));
    arc *= leader * (1.0 - smoothstep(0.33, 0.90, split));
    float film = arc * (1.0 - smoothstep(0.075, 0.18 + aa, abs(ring)));
    float drops = 0.0;
    for (int i = 0; i < 3; i++) {
      float a = seed + float(i) * 2.094;
      vec2 pos = vec2(cos(a),sin(a)) * (0.86 + 0.76 * split);
      pos.y -= 2.15 * split * (1.0 - split);
      drops += spot(local - pos, 0.23 - 0.095 * split, aa);
    }
    vec3 shine = mix(vec3(0.12,0.53,0.20), vec3(0.95,1.0,0.56), max(drops, 1.0 - smoothstep(0.0,0.12,ring)));
    ink = mix(ink, shine, open);
    alpha = mix(alpha, max(film,drops), open) * (1.0 - split * split);
  }
  COLOR *= vec4(ink, opacity * mask * alpha);
}
