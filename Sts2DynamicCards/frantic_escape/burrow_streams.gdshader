shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float strength;
uniform float elapsed;
uniform vec2 bottom;

varying vec4 shade;

void vertex() {
  float seed = INSTANCE_CUSTOM.x;
  float f = fract(INSTANCE_CUSTOM.y + phase * (2.0 + 0.51 * sin(seed * 4.6)));
  float y = f * f;
  if (elapsed < 1.0 && y < smoothstep(0.0, 0.23, elapsed)) {
    VERTEX = vec2(0.0);
    shade = vec4(0.0);
  } else {
    float track = INSTANCE_CUSTOM.z;
    float lane = INSTANCE_CUSTOM.w;
    vec2 p = mix(bottom, vec2(track * 0.63, -1.0), y);
    p.x += track * (1.0 - y) + (6.0 + 10.0 * y) * sin(seed) + 4.2 * cos(4.0 * y + phase * 3.0 + lane);
    vec2 seg = vec2(-track * 0.006, 1.0 + 3.0 * f);
    vec2 perp = normalize(vec2(seg.y, -seg.x)) * 0.44;
    VERTEX = p + seg * (VERTEX.y + 0.5) + perp * (VERTEX.x * 2.0);
    shade = vec4(COLOR.rgb, COLOR.a * strength * sin(PI * f) * (0.62 + 0.35 * cos(seed * 3.0)));
  }
}

void fragment() {
  COLOR = shade;
}
