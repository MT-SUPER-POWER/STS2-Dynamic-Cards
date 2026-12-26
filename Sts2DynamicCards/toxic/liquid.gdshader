shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float surge;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

// Lift the painted globules with the current while the biohazard mark stays still.
vec2 swell(vec2 p, vec2 center, float radius, float beat) {
  vec2 d = p - center;
  float mask = 1.0 - smoothstep(0.52, 1.42, length(d) / radius);
  return mask * (vec2(1.5 * cos(beat), 3.6 * sin(beat)) + d * (0.10 * sin(beat + 0.7) + 0.16 * surge));
}

void fragment() {
  vec2 size = vec2(250.0, 190.0);
  vec2 p = UV * size;
  float liquid = smoothstep(0.95, 1.13, length((p - vec2(125.0, 92.0)) / vec2(70.0, 65.0)));
  float t = phase * 2.4;
  vec2 motion = swell(p, vec2(51, 55), 20.0, t);
  motion += swell(p, vec2(20, 80), 21.0, t + 2.7);
  motion += swell(p, vec2(33, 148), 24.0, t + 4.6);
  motion += swell(p, vec2(196, 122), 32.0, t + 1.5);
  motion += swell(p, vec2(221, 73), 17.0, t + 5.1);
  float flow = sin(p.y * 0.15 + t * 1.7 + sin(p.x * 0.14 - t));
  motion += vec2(flow, cos(p.x * 0.17 + flow + t)) * (0.45 + 1.95 * surge);
  vec2 uv = clamp((p - liquid * motion) / size, vec2(0.003), vec2(0.997));
  vec4 ink = texture(TEXTURE, uv);
  float heat = liquid * surge * (0.67 + 0.33 * flow);
  ink.rgb += vec3(0.12, 0.18, 0.015) * heat * smoothstep(0.18, 0.72, ink.g);
  COLOR = ink * tint;
}
