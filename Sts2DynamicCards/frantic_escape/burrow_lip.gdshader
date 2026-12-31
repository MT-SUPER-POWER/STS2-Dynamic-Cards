shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float strength;
uniform vec2 radius;

varying vec2 local;
varying float rad;
varying vec4 shade;

void vertex() {
  float seed = INSTANCE_CUSTOM.x;
  float u = fract(INSTANCE_CUSTOM.y + phase * 0.43);
  float angle = seed + u * 1.7;
  vec2 p = radius * vec2(cos(angle), sin(angle)) * (1.72 - u * 0.82);
  p.y -= min(4.0, radius.y * 0.2) * sin(PI * u);
  rad = INSTANCE_CUSTOM.z;
  local = VERTEX * rad;
  VERTEX = p + local;
  shade = vec4(COLOR.rgb, COLOR.a * strength * sin(PI * u));
}

void fragment() {
  if (dot(local, local) > rad * rad) discard;
  COLOR = shade;
}
