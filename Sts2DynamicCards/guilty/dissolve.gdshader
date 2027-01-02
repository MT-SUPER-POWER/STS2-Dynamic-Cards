shader_type canvas_item;
render_mode unshaded;

#include "res://Sts2DynamicCards/ascenders_bane/cloud.gdshaderinc"

// The transparent canvas group contains just this card, including its text.
uniform sampler2D face : hint_screen_texture, repeat_disable, filter_nearest;
uniform float sweep;
varying vec2 local;

void vertex() {
  local = VERTEX;
}

void fragment() {
  vec4 paper = textureLod(face,SCREEN_UV,0.);
  if (paper.a < .001) discard;
  paper.rgb /= paper.a;
  vec2 p = local;
  float bank = facets(p/vec2(36.,52.));
  float n = facets(p/vec2(11.,16.) + bank);
  float slope = 34.*sin(.017*p.x+.6) + .0017*p.x*p.x;
  float front = mix(276.,-352.,sweep)-p.y-slope;
  float grain = facets(p/vec2(3.,5.) + bank*2. + n);
  float distance = front - 57.*bank - 23.*n - 13.*grain;
  float hot = exp(-abs(distance)*.16);
  float halo = exp(-abs(front)*.019);
  float glow = (.88*hot+.42*halo)*smoothstep(.0,.1,sweep);
  float flecks = smoothstep(.21,.31,grain+.4*n)*smoothstep(-34.,-8.,distance)
               * (1.-smoothstep(-2.,10.,distance));
  paper.rgb = mix(paper.rgb,vec3(1.,.76,.35),min(1.,glow+flecks));
  paper.rgb += glow*vec3(.41,.33,.26);
  paper.a *= max(flecks,smoothstep(-1.8,1.6,distance));
  COLOR = paper;
}
