shader_type canvas_item;
render_mode unshaded;

uniform float released_at;
uniform float age;
varying vec2 local;
varying vec2 point;
varying float split;
varying float seed;
varying float opacity;

void vertex() {
  // Freeze the six idle bubbles at their release positions. No burst
  // instances, no new bubbles coming up behind the ones that break.
  float id = float(INSTANCE_ID) - 6.0;
  seed = id * 2.39996 + 0.6;
  float beat = released_at * 0.60 + 0.43 + id * 0.618;
  float life = fract(beat);
  float rise = min(1.0, life / 0.72);
  float radius = INSTANCE_CUSTOM.z * 0.46 * (0.92 + 0.13 * cos(floor(beat) * 4.1 + seed));
  radius *= 0.23 + 0.58 * smoothstep(0.0, 0.44, life) + 0.24 * smoothstep(0.50, 0.72, life);
  opacity = smoothstep(0.0,0.12,life) * (1.0 - smoothstep(0.71,1.0,life));
  vec2 center = INSTANCE_CUSTOM.xy;
  center.y -= INSTANCE_CUSTOM.w * rise * (0.82 + 0.18 * rise);
  center.x += 4.0 * sin(floor(beat) * 4.1 + seed) + 3.3 * sin(seed + life * 10.0);
  split = smoothstep(0.0, 0.125, age - 0.008 * (id + 6.0));
  vec2 to_hub = vec2(125,92) - center;
  center += (0.60 * to_hub - 0.32 * vec2(-to_hub.y,to_hub.x)) * split * split;
  if (id >= 0.0) {
    radius = 0.0;
  }
  local = (UV - 0.5) * 4.8;
  point = center + local * radius;
  VERTEX = point;
}

void fragment() {
  float r = length(local);
  float skin = 1.0 - smoothstep(0.10, 0.29, abs(r - 1.0 - split * 0.69));
  float arc = smoothstep(-0.5, 0.0, cos(3.0 * local.x + seed) + sin(4.0 * local.y));
  float drop = 1.0 - smoothstep(0.18,0.51,length(local));
  float safe = smoothstep(0.64, 0.92, length((point - vec2(125, 92)) / vec2(70, 65)));
  float edge = min(min(point.x - 6.0, 244.0 - point.x), min(point.y - 20.0, 173.0 - point.y));
  float opening = smoothstep(0.0,0.32,split);
  float pieces = mix(0.65 * skin, max(skin * arc,drop), opening);
  float alpha = pieces * (1.0 - split) * safe * smoothstep(0.0,4.0,edge);
  vec3 ink = mix(vec3(0.24,0.66,0.14), vec3(0.90,1.0,0.48), opening);
  COLOR *= vec4(ink, alpha * opacity);
}
