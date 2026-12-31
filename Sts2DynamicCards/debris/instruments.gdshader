shader_type canvas_item;
render_mode unshaded;

uniform float clock;
uniform float jolt;
uniform float sway;
uniform float release = -1.;
varying flat float kind;
varying vec2 local;
varying float lit;

mat2 turn(float a) {
  vec2 v=vec2(cos(a),sin(a));
  return mat2(v,vec2(-v.y,v.x));
}

void vertex() {
  int tag = int(round(UV.x));
  float f=max(.0,clock-.23333);
  float z=max(.0,clock-.48333);
  float jerk=sin(37.*f)*exp(-4.*f);
  vec2 hub=vec2(-140.,109.);
  local=VERTEX;
  kind=float(tag);
  lit=1.;
  if (tag==1 || tag==2) {
    float lamp=.2+.8*pow(max(.0,sin(clock*4.8-1.2)),12.);
    lit=mix(lamp,.80+.20*sin(clock*64.),jolt);
    local-=vec2(-139.65,-61.);
  } else if (tag==3) {
    local=turn(-.037)*(local-vec2(140.,7.));
  } else if (tag>=4 && tag<=7) {
    float tilt=.26*(1.-smoothstep(.0,.29,f))+.15*jerk;
    if (tag==5) {
      float angle=-2.4+2.71*smoothstep(.0,.073,f)-.72*smoothstep(.11,.67,f)+.9*jerk+.14*sin(11.*f)*smoothstep(.12,.28,f);
      tilt+=mix(angle,.31-.12*sin(clock*45.),jolt);
    }
    if (tag!=6) VERTEX=hub+turn(tilt)*(VERTEX-hub)+vec2(1.52,-3.)*jerk;
    if ((tag==6 && clock>=.23333) || (tag==7 && f<.04)) VERTEX=vec2(.0);
  } else if (tag==8 || tag==9) {
    vec2 root=tag==8?vec2(137.,-116.):vec2(139.,-77.);
    float power=sin(clock*32.)*exp(-4.3*max(clock,.0));
    float wind=sin(clock*7.)*.8+sway;
    float reach=smoothstep(.0,.145,clock);
    vec2 shift=vec2(11.*power+3.*wind,wind+3.*power);
    VERTEX=mix(root,VERTEX+shift*smoothstep(2.,19.,length(VERTEX-root)),reach);
  } else if (tag==10 || tag==11) {
    float u=local.x,w=local.y;
    float loose=smoothstep(.0,.24,z);
    float swing=.19-1.017*cos(7.74*z)*exp(-2.68*z)+loose*(.12*sin(clock*4.1)+.07*sin(clock*8.7)-sway*.12);
    swing=mix(swing,-.26+.056*sin(clock*30.),jolt);
    vec2 axis=vec2(sin(swing),cos(swing));
    float flap=loose*(5.4*sin(u*5.-clock*6.)+3.*cos(clock*8.-u*4.)+9.*exp(-3.*z))*(1.-.71*jolt);
    float fold=.90+.083*cos(10.*u-clock*3.);
    float tip=loose*smoothstep(.8,1.,u)*(-1.+4.2*sin(12.*w+1.4));
    VERTEX=vec2(140.,151.)+axis*(u*61.7+tip)+vec2(axis.y,-axis.x)*(w*6.8*fold+u*flap);
    if (tag==10) VERTEX+=vec2(1.8+loose*1.8,2.7);
    lit=1.+.14*sin(clock*4.5-u*12.)*loose;
  } else if (tag==12 && clock>.48333) {
    vec2 p=VERTEX-vec2(100.,197.);
    VERTEX=vec2(100.,197.)+turn(z*14.)*p+vec2(136.*z,65.*z+237.*z*z);
    COLOR.a*=1.-smoothstep(.18,.63,z);
    if (z>.64) VERTEX=vec2(.0);
  }
}

void fragment() {
  vec4 ink=COLOR;
  if (kind==1.) {
    ink.rgb*=lit;
  } else if (kind==2.) {
    ink.a*=lit*.65*exp(-dot(local,local)*.021);
  } else if (kind==3.) {
    float y=3.+sin(clock*3.1)*1.35+sway-17.*jolt+smoothstep(.0,.27,release)*31.;
    float d=local.y+.25*local.x-y;
    if (d<.0) discard;
    ink.rgb=mix(vec3(.69,.17,.035),vec3(1.,.52,.04),smoothstep(-2.,.6,local.x));
    ink.rgb+=vec3(.5,.54,.28)*(1.-smoothstep(.0,1.92,d));
  } else if (kind==10.) {
    ink=vec4(.065,.046,.073,ink.a*.64);
  } else if (kind==11.) {
    float band=fract(3.64*local.x-.34*local.y);
    float light=smoothstep(.46,.52,band)*(1.-smoothstep(.95,1.,band));
    ink.rgb=mix(vec3(.135,.095,.075),vec3(.96,.69,.115),light);
    ink.rgb=mix(ink.rgb,vec3(.16,.094,.065),smoothstep(.81,.91,abs(local.y)));
    ink.rgb+=vec3(.55,.39,.17)*smoothstep(.80,.93,local.y);
    ink.rgb*=lit;
  }
  COLOR=ink;
}
