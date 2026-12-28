shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float presence;
varying vec4 tint;

void vertex() {
  if (presence <= 0.012) {
    VERTEX = vec2(0.0);
    tint = vec4(0.0);
  } else {
    float j = INSTANCE_CUSTOM.x;
    float life = fract(phase * (0.34 + 0.09 * sin(j)) + j * 0.618);
    float x = 148.0 + sin(j * 1.1 + life * 7.0) * 13.0;
    vec2 pos = vec2(mod(j, 2.0) > 0.5 ? x : -x, 193.0 - life * 377.0);
    float radius = (1.5 + 2.8 * (1.0 + cos(j * 4.83))) * (0.3 + life);
    VERTEX = pos + VERTEX * radius;
    tint = vec4(0.63, 1.0, 0.94, sin(life * PI) * presence) * COLOR;
  }
}

void fragment() {
  COLOR = texture(TEXTURE, vec2(UV.x, 1.0 - UV.y)) * tint;
}
