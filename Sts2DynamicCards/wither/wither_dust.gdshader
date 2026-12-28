shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float phase;
uniform float age;
varying vec4 tint;

const vec3 HOT = vec3(0.93725490, 0.14117648, 0.49019608);
const vec3 COLD = vec3(0.72941178, 0.96470588, 0.87450981);

void vertex() {
  float kind = INSTANCE_CUSTOM.x;
  if (kind < 0.5) {
    float i = INSTANCE_CUSTOM.y;
    float side = mod(i, 2.0) > 0.5 ? -1.0 : 1.0;
    float life = fract(phase * (0.47 + 0.14 * sin(i * 5.0)) + i * 0.618);
    float amount = sin(PI * life);
    vec2 pos = vec2(
      side * (145.0 + 10.0 * sin(9.0 * life + i * 1.5) + 14.0 * life),
      185.0 - mod(i * 44.62 + life * 92.0, 372.0)
    );
    float scale_px = 2.0 + mod(i, 5.0) * 2.0;
    vec3 col = mod(i, 5.0) < 1.5 ? COLD : HOT;
    VERTEX = pos + VERTEX * scale_px;
    tint = vec4(col, amount * 0.78) * COLOR;
  } else {
    float side = INSTANCE_CUSTOM.y;
    vec2 pos = vec2(side * (153.0 + 18.0 * age), 162.0 - 301.0 * age);
    vec2 half_sz = vec2(11.0, 19.5) * (0.78 + age * 0.54);
    VERTEX = pos + VERTEX * half_sz;
    tint = vec4(COLD, sin(age * PI) * 0.84) * COLOR;
  }
}

void fragment() {
  COLOR = texture(TEXTURE, vec2(UV.x, 1.0 - UV.y)) * tint;
}
