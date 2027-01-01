shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/frantic_escape/current.gdshaderinc"

// A dusting of ochre settles at the root and on the two exposed lips.
// The texture slides across the card, independent of its perimeter.
varying vec4 tint;
void vertex() {
  tint = COLOR;
}
void fragment() {
  vec2 p = (UV-.5)*vec2(448.,608.);
  float edge = edge_distance(p);
  if (edge < -18. || edge > 34.) discard;
  float t = storm.x;
  vec2 q = vec2(p.x-t*133.,p.y+.12*p.x);
  float wave = .57*sin(.035*q.x+.28*q.y)+.35*sin(.047*q.x+.57*q.y);
  float grain = grit(q*1.22);
  float top = smoothstep(190.,209.,-p.y);
  float foot = smoothstep(176.,212.,p.y);
  float fork = 1.-smoothstep(14.,89.,length((p-vec2(-143.,23.))*vec2(.73,1.)));
  float drift = 1.-smoothstep(9.,104.,length(p-vec2(143.,163.)));
  float fed = gust_at(gusts[0],p.x)*fork + gust_at(gusts[1],p.x)*top;
  fed += .41*gust_at(gusts[2],p.x)*foot;
  float amount = .31+.44*fork+.32*top+.13*foot+.30*fed;
  amount *= .78+.47*storm.y;
  float bank = abs(edge+2.+wave*2.+1.7*(grain-.5));
  float sand = 1.-smoothstep(0.,5.+11.*fork+6.*fed+5.*drift,bank);
  float dust = (1.-smoothstep(2.,14.+11.*fed,bank))*smoothstep(.66,.96,grain);
  vec3 ochre = mix(UMBER,OCHRE,.50+.28*wave+.18*grain);
  vec3 color = mix(ochre,SUNLIT,.61*grain);
  float alpha = amount*(sand*(.59+.21*grain)+dust*.46);
  // A few muted, uneven ochre deposits stain the bevel where the
  // stream hits the wood and where the heavier sand falls out of it.
  float worn = smoothstep(-18.,-6.,edge)*(1.-smoothstep(-1.,1.,edge));
  float patch = clamp(.10+.38*fork+.22*top+.28*drift+.09*fed,0.,1.);
  alpha = max(alpha,worn*patch);
  color = mix(color,mix(UMBER,OCHRE,.72+.19*wave),worn*.51);
  alpha *= 1.-.62*pull.x*foot;
  COLOR = vec4(color,alpha*smoothstep(30.,40.,length(p-medallion)))*tint;
}
