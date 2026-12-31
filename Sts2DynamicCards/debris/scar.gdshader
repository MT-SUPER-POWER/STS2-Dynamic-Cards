shader_type canvas_item;
render_mode unshaded;

uniform vec4 state; // xy = meteor, z = clock, w = lifting

float hash(vec2 p) {
  vec3 h = fract(p.xyx*vec3(.1031,.103,.0973));
  h += dot(h,h.yzx+33.33);
  return fract((h.x+h.y)*h.z);
}
float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f*f*(3.-2.*f);
  return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
float strike(float t,vec2 p,vec2 hit) {
  if (t<.0) return .0;
  float r=length(p-hit);
  float wave=abs(r-678.*t);
  return exp(-2.7*t)*(.95*exp(-wave*.026)+.49*exp(-.012*r));
}

vec4 wound(vec2 p, float center, float width, float t) {
  float y=(p.y-center)/width;
  if(t<.0 || abs(y)>1. || p.x<122. || p.x>149.)return vec4(.0);
  float chip=abs(y)*10.+abs(fract(y*1.92+.19)*2.-1.)*6.;
  float d=132.+chip-p.x;
  float start=1.-smoothstep(.78,1.,abs(y));
  float hot=.083+exp(-4.*t)*1.1;
  float lip=1.-smoothstep(.0,1.95,abs(d));
  vec3 ash=mix(vec3(.11,.074,.089),vec3(.288,.157,.114),step(.4,fract((p.y+p.x*.5)*.091)));
  ash=mix(vec3(.057,.045,.071),ash,smoothstep(-5.,.0,d));
  ash+=vec3(.84,.251,.035)*hot*exp(-abs(d)*.21)+vec3(.51,.35,.22)*lip;
  return vec4(ash,start*(1.-smoothstep(2.,5.,d)));
}

void fragment() {
  vec2 p=(UV-.5)*vec2(336.,458.);
  vec2 q=abs(p)-vec2(128.,188.);
  float r=length(max(q,vec2(.0)))+min(max(q.x,q.y),.0)-20.;
  if (abs(r)>27.) discard;
  float clock = state.z;
  float impulse=strike(clock,p,vec2(147.,-117.));
  impulse=max(impulse,strike(clock-.23333,p,vec2(-146.,149.)));
  impulse=max(impulse,strike(clock-.48333,p,vec2(99.,199.)));
  float graze=exp(-length(p-state.xy)*.018);
  float face=smoothstep(-18.,-9.,r)*(1.-smoothstep(-1.,.7,r));
  float guard=smoothstep(27.,33.,length(p-vec2(-134.,-194.)));
  guard*=1.-smoothstep(126.,133.,-p.y)*(1.-smoothstep(193.,205.,-p.y));
  float flake=noise(p*.073)*.66+noise(p*.29)*.33;
  float s=hash(floor(p*1.36));
  float chip=smoothstep(.51,.60,flake-r*.001+.05*(s-.5));
  vec3 soot=mix(vec3(.107,.074,.08),vec3(.38,.149,.073),smoothstep(.64,.74,flake));
  vec4 ink=vec4(soot,(.17+.61*chip)*face*guard);
  float blush=.81*impulse+.73*graze+.42*state.w;
  vec3 hot=vec3(1.,.31,.047);
  ink.rgb=mix(ink.rgb,hot,clamp(blush,.0,.98));
  ink.a=max(ink.a,blush*face*guard*.66);
  vec4 split=wound(p,-99.,26.,clock);
  if (p.x<.0) split=wound(vec2(-p.x,p.y),147.,19.,clock-.23333);
  if (p.y>182.) split=wound(vec2(p.y-60.,p.x),98.,25.,clock-.48333);
  ink=mix(ink,split,split.a);
  COLOR=vec4(ink.rgb,ink.a*COLOR.a);
}
