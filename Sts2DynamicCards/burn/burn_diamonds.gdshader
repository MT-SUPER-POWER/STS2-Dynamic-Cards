shader_type canvas_item;
render_mode unshaded, blend_add;

#include "burn_sparks.gdshaderinc"

uniform float phase;
uniform float surge;
uniform float elapsed;
uniform vec2 beats;
varying vec4 tint;

const vec3 SPARK_C0 = vec3(1.00000000, 0.97254902, 0.67450980);
const vec3 SPARK_C1 = vec3(1.00000000, 0.74117647, 0.20784314);
const vec3 SPARK_C2 = vec3(1.00000000, 0.25490196, 0.03529412);
const vec3 SPARK_C3 = vec3(1.00000000, 0.56470588, 0.13333334);

void vertex() {
  int kind = int(round(CUSTOM0.x));
  float i = CUSTOM0.y;
  int corner = int(round(CUSTOM0.z));
  vec2 pos; float span; float angle;
  burn_spark_state(kind, i, phase, surge, elapsed, beats, pos, span, angle);
  if (span < 0.35) {
    VERTEX = vec2(0.0);
    tint = vec4(0.0);
  } else {
    vec2 axis = vec2(cos(angle), sin(angle)) * span;
    vec2 tip = vec2(axis.y, -axis.x) * 2.2;
    vec3 col = SPARK_C0;
    if (corner == 0) {
      VERTEX = pos + tip;
      col = SPARK_C0;
    } else if (corner == 1) {
      VERTEX = pos + axis;
      col = SPARK_C1;
    } else if (corner == 2) {
      VERTEX = pos - tip;
      col = SPARK_C2;
    } else {
      VERTEX = pos - axis;
      col = SPARK_C3;
    }
    tint = vec4(col, 1.0) * COLOR;
  }
}

void fragment() {
  COLOR = tint;
}
