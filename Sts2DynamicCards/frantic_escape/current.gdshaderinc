uniform float phase;
uniform float danger;
uniform vec2 medallion;
uniform float travel;
uniform vec4 front;
uniform vec4 eddy;

// Wrapped distance keeps a gust intact as it crosses the top seam.
float gust_at(vec4 puff, float s) {
  float d = abs(mod(s-puff.x+690.,1380.)-690.);
  return puff.z*(1.-smoothstep(.0,max(1.,puff.y),d));
}

float bend_at(float arc) {
  return sin(arc*5. - travel*1.8) + .56*cos(arc*12. - travel*3.4);
}

float clear_of_title(vec2 p) {
  float banner = smoothstep(115.,137.,-p.y) * (1. - smoothstep(190.,207.,-p.y));
  return 1. - banner * (1. - smoothstep(159.,173.,abs(p.x)));
}
