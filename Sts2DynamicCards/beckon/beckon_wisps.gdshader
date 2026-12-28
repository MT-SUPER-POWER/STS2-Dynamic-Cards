shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float presence;
uniform float heartbeat;
uniform float draw_in;
uniform vec2 pupil;
uniform vec2 heads[8];
varying vec4 tint;

const vec3 SEA = vec3(0.01176471, 0.10980392, 0.15294118);
const vec3 MINT = vec3(0.40392157, 0.89019608, 0.85098039);
const vec3 LIGHT_MINT = vec3(0.76078431, 1.00000000, 0.94117647);

void vertex() {
  int i = int(round(INSTANCE_CUSTOM.x));
  int layer = int(round(INSTANCE_CUSTOM.y));
  vec2 head = heads[i];
  float alpha = presence * smoothstep(3.0, 22.0, length(head - pupil));
  if (presence <= 0.012 || alpha < 0.01) {
    VERTEX = vec2(0.0);
    tint = vec4(0.0);
  } else {
    float seed = 2.4 * float(i);
    float sway = sin(phase * 3.8 + seed);
    float scale_f = (0.96 + 0.13 * sin(seed) + 0.06 * heartbeat) * (1.0 - 0.25 * draw_in);
    float tilt = 0.18 * sway + 0.18 * cos(seed + phase * 1.8);
    float flip_x = (i % 2) == 1 ? -1.0 : 1.0;
    vec2 size = vec2(63.0 - 5.0 * sway, 62.0 + 7.0 * sin(phase * 6.2 + seed));

    vec2 half_sz = size * 0.5;
    vec2 offset = vec2(0.0);
    vec4 col = vec4(1.0);
    if (layer == 0) {
      half_sz += vec2(3.0);
      col = vec4(SEA, alpha * 0.92);
    } else if (layer == 1) {
      vec3 body = mix(MINT, LIGHT_MINT, 0.25 + 0.2 * heartbeat);
      col = vec4(body, alpha);
    } else {
      half_sz = size * vec2(0.28, 0.335);
      offset = vec2(0.0, 5.0);
      col = vec4(0.75, 1.0, 0.93, alpha * 0.85);
    }

    vec2 local_p = VERTEX * half_sz + offset;
    float ct = cos(tilt);
    float st = sin(tilt);
    vec2 rot_p = vec2(local_p.x * ct - local_p.y * st, local_p.x * st + local_p.y * ct);
    VERTEX = head + rot_p * vec2(flip_x * scale_f, scale_f);
    tint = col * COLOR;
  }
}

void fragment() {
  COLOR = texture(TEXTURE, vec2(UV.x, 1.0 - UV.y)) * tint;
}
