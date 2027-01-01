#include "res://Sts2DynamicCards/frantic_escape/pressure.gdshaderinc"

uniform float phase;
uniform float danger;
uniform vec2 medallion;
uniform float travel;
uniform vec4 front;
uniform vec4 eddy;
uniform vec2 layers[18];
uniform float bed_shift;

// Wrapped distance keeps a gust intact as it crosses the top seam.
float gust_at(vec4 puff, float s) {
  float d = abs(mod(s-puff.x+690.,1380.)-690.);
  return puff.z*(1.-smoothstep(.0,max(1.,puff.y),d));
}

// Local sand depth and lateral drift, including across the wrap point.
vec2 layer_at(float s) {
  float u = mod(s-bed_shift,1380.) * (float(layers.length())/1380.);
  int i = int(floor(u)) % layers.length();
  return mix(layers[i],layers[(i+1)%layers.length()],smoothstep(0.,1.,fract(u)));
}

float clear_of_title(vec2 p) {
  float banner = smoothstep(115.,137.,-p.y) * (1. - smoothstep(190.,207.,-p.y));
  return 1. - banner * (1. - smoothstep(159.,173.,abs(p.x)));
}
