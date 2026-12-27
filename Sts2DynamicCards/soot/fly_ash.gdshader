shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/soot/ignition.gdshaderinc"

varying float heat;
varying float size_class;

void vertex() {
  float i = float(INSTANCE_ID);
  vec3 randoms = fract((i+1.21+variant)*vec3(.1831,.2345,.3281));
  randoms += dot(randoms,randoms.yzx+19.19);
  vec3 r = fract((randoms.xxy+randoms.yzz)*randoms.zyx);
  vec2 p = (r.xy-.5)*vec2(279.,396.);
  if (i<18.) p = vec2(-14.5,-86.)+(r.xy-.5)*vec2(74.,66.);
  float age = (elapsed-front(p,field(p*.126)))/(.23+.34*r.z);
  float t = clamp(age,0.,1.);
  float drag = 1.-(1.-t)*(1.-t);
  vec2 outward = normalize(p+vec2(.1,86.));
  vec2 velocity = outward*(12.+32.*r.x) + vec2(31.*sin(2.4*i),-46.-81.*r.z);
  p += velocity*drag + vec2(sin(i+t*9.)*17.,42.*t)*t;
  float a = i+t*7.+sin(t*6.+i);
  vec2 v = vec2(cos(a),sin(a));
  float span = 1.7+2.5*r.z + step(.86,r.y)*2.6;
  vec2 dimensions = vec2(span*(.27+.5*abs(cos(i+t*7.))),span);
  VERTEX = p + mat2(v,vec2(-v.y,v.x))*dimensions*VERTEX*(1.-t*t)*step(.001,t);
  heat = 1.-smoothstep(.08,.56+.48*r.y,t);
  size_class = r.y;
  COLOR.a *= smoothstep(.0,.055,t)*(1.-smoothstep(.54,.97,t));
}
void fragment() {
  vec2 p = UV*2.-1.;
  float d = max(abs(p.x+p.y*.24)+.54*abs(p.y),abs(p.y)+.16*p.x);
  if (d>1.) discard;
  vec3 flake = mix(vec3(.073,.044,.086),vec3(.35,.265,.298),step(.04,p.y+p.x*.32));
  vec3 fire = mix(vec3(1.,.103,.006),vec3(1.,.87,.36),1.-smoothstep(.12,.79,d));
  COLOR.rgb *= mix(flake,fire,heat*(1.-.58*step(.86,size_class)*step(p.x,.3)));
}
