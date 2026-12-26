shader_type canvas_item;
render_mode unshaded;

uniform float released_at;
uniform float age;
varying vec2 local;
varying vec2 point;
varying float split;
varying float seed;

void vertex() {
  // Freeze the six idle bubbles at their release positions. No burst
  // instances, no new bubbles coming up behind the ones that break.
  float id = float(INSTANCE_ID) - 6.0;
  seed = id * 2.39996 + 0.6;
  float beat = released_at * 0.60 + 0.43 + id * 0.618;
  float life = fract(beat);
  float rise = min(1.0, life / 0.72);
  vec2 center = INSTANCE_CUSTOM.xy;
  center.y -= INSTANCE_CUSTOM.w * rise * (0.82 + 0.18 * rise);
  center.x += 4.0 * sin(floor(beat) * 4.1 + seed) + 3.3 * sin(seed + life * 10.0);
  split = smoothstep(0.0, 0.10, age - 0.008 * (id + 6.0));
  float radius = id < 0.0 ? INSTANCE_CUSTOM.z * (0.14 + 0.32 * rise) : 0.0;
  local = (UV - 0.5) * 4.8;
  point = center + local * radius;
  VERTEX = point;
}

void fragment() {
  float r = length(local);
  float skin = 1.0 - smoothstep(0.10, 0.30, abs(r - 1.0 - split * 0.85));
  float arc = smoothstep(-0.5, 0.0, cos(3.0 * local.x + seed) + sin(4.0 * local.y));
  float safe = smoothstep(0.96, 1.08, length((point - vec2(125, 92)) / vec2(70, 65)));
  float edge = min(min(point.x - 6.0, 244.0 - point.x), min(point.y - 20.0, 173.0 - point.y));
  float alpha = skin * mix(1.0, arc, split) * (1.0 - split) * safe * smoothstep(0.0, 4.0, edge);
  COLOR *= vec4(0.90, 1.0, 0.48, alpha);
}
