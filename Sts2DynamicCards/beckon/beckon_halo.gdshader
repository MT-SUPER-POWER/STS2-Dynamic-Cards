shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float phase;
uniform float presence;
uniform float heartbeat;
uniform float glimmer;
uniform float aperture;
uniform float release;
uniform vec2 pupil;
uniform vec2 heads[8];
varying vec4 tint;

const vec3 MINT = vec3(0.40392157, 0.89019608, 0.85098039);
const vec3 AMBER = vec3(1.00000000, 0.73725490, 0.22352941);

void vertex() {
  int kind = int(round(INSTANCE_CUSTOM.x));
  if (kind == 0) {
    float core = 0.08 + 0.16 * heartbeat + 0.12 * glimmer;
    float brightness = core * aperture * (1.0 - release);
    vec2 half_sz = vec2(85.0, 67.5) * (0.8 + 0.74 * glimmer);
    VERTEX = pupil + VERTEX * half_sz;
    tint = vec4(mix(AMBER, MINT, glimmer), brightness) * COLOR;
  } else if (presence <= 0.01) {
    VERTEX = vec2(0.0);
    tint = vec4(0.0);
  } else {
    int j = int(round(INSTANCE_CUSTOM.y));
    vec2 p = heads[j];
    float strength = (0.26 + 0.23 * sin(float(j) * 2.1 + phase * 3.2)) * smoothstep(0.0, 45.0, length(p - pupil));
    VERTEX = p + VERTEX * 36.0;
    tint = vec4(MINT, strength * presence) * COLOR;
  }
}

void fragment() {
  COLOR = texture(TEXTURE, vec2(UV.x, 1.0 - UV.y)) * tint;
}
