shader_type canvas_item;
render_mode unshaded, blend_add;

#include "burn_sparks.gdshaderinc"

uniform float phase;
uniform float surge;
uniform float elapsed;
uniform vec2 beats;
varying vec4 tint;

const vec4 GLOW_COLOR = vec4(1.0, 0.29, 0.025, 0.57);

void vertex() {
  int kind = int(round(INSTANCE_CUSTOM.x));
  float i = INSTANCE_CUSTOM.y;
  vec2 pos; float span; float angle;
  burn_spark_state(kind, i, phase, surge, elapsed, beats, pos, span, angle);
  if (span < 0.35) {
    VERTEX = vec2(0.0);
    tint = vec4(0.0);
  } else {
    VERTEX = pos + VERTEX * (span * 6.0);
    tint = GLOW_COLOR * COLOR;
  }
}

void fragment() {
  COLOR = texture(TEXTURE, vec2(UV.x, 1.0 - UV.y)) * tint;
}
