shader_type canvas_item;
render_mode unshaded;
uniform vec4 state; // xy = stone, z = clock, w = jolt
uniform float sway;
uniform float release;

float hash(vec2 p){
  vec3 h=fract(p.xyx*vec3(.109,.103,.0973));
  h+=dot(h,h.yzx+33.33);
  return fract((h.x+h.y)*h.z);
}
float noise(vec2 p){
  vec2 i=floor(p),f=fract(p);
  f=f*f*(3.-2.*f);
  return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
float cloud(vec2 q){
  mat2 r=mat2(vec2(.82,-.57),vec2(.57,.82));
  float f=.56*noise(q);
  q=r*q*2.16+1.31;
  f+=.28*noise(q);
  q=r*q*2.15;
  f+=.16*noise(q);
  return f;
}
vec4 plume(vec2 p,vec2 origin,float side,float t,float jet){
  vec2 d=(p-origin)*vec2(side,-1.);
  if (t<=.0 || d.x< -5. || d.y< -18. || d.y>179.) return vec4(0.);
  float surge=exp(-max(.0,t-.1)*3.8)+.67*state.w;
  float rise=max(.0,d.y+d.x*.51);
  float z=clamp(rise/166.,.0,1.);
  float drift=length(state.xy-p);
  float pull=exp(-drift*.021);
  float gust=sin(3.4*t-.042*rise)+.48*cos(5.3*t-.11*rise);
  float spread=8.+(24.+17.*surge)*z;
  float plume_x=jet*(10.+surge*18.)*(1.-exp(-rise*.104))+rise*.176;
  plume_x+=gust*(3.+12.*z)+(13.*pull+6.*sway*side)*(1.-exp(-rise*.034));
  float speed=t*1.34+3.*(1.-exp(-1.9*t));
  vec2 q=vec2((d.x-plume_x)/spread,rise*.028-speed);
  vec2 rot=vec2(cloud(q+13.23),cloud(q*1.46+3.2))-.5;
  q+=rot*(.65+.8*z);
  float f=cloud(q*vec2(1.46,1.22));
  float taper=clamp((rise+5.)*.09,.0,1.);
  float width=mix(2.5,spread,taper);
  float center=(d.x-plume_x+rot.x*spread*1.38)/width;
  float density=exp(-center*center*1.33)*(.11+smoothstep(.22,.75,f));
  float rolling=smoothstep(-4.,4.,rise)*(1.-smoothstep(59.,164.,rise));
  rolling*=1.-smoothstep(475.*t-7.,475.*t+11.,rise);
  rolling*=smoothstep(-3.,5.,d.x)*(1.-smoothstep(82.,102.,d.x))*(1.-smoothstep(9.,18.,-d.y));
  float push=.30+.16*sin(3.18*t-.046*rise)+.10*sin(6.*t-.087*rise)+.63*surge;
  float a=clamp(rolling*density*(push+.16*jet),.0,.9);
  vec3 gas=mix(vec3(.225,.185,.192),vec3(.80,.761,.673),smoothstep(.26,.77,f));
  gas+=vec3(.98,.27,.025)*(surge+pull*.33)*exp(-rise*.02);
  gas=mix(gas,vec3(1.,.90,.73),.35*surge);
  return vec4(gas,a);
}
void fragment(){
  vec2 p=(UV-.5)*vec2(536.,620.);
  float clock=state.z;
  vec4 gas=vec4(0.);
  if (p.x>128.) gas=plume(p,vec2(152.,-87.),1.,clock,.72);
  if (p.x< -130.) gas=plume(p,vec2(-154.,145.),-1.,clock-.23333,1.2);
  if (p.y>116. && p.x>40.) {
    vec2 d=p-vec2(105.,204.);
    float q=clock-.48333;
    if (q>.0) {
      float life=exp(-2.93*q);
      float f=cloud(d*vec2(.028,.043)-vec2(q*.92,q*1.1));
      float plume=exp(-length(d*vec2(.71,1.35)-vec2(15.*q,13.*q))/(13.+q*28.));
      gas=vec4(vec3(.43,.265,.218)+f*vec3(.7,.54,.22),smoothstep(.0,.08,q)*life*plume*f*2.);
    }
  }
  gas.a*=1.-smoothstep(-.05,.078,release);
  COLOR=gas;
}
