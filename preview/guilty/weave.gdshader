shader_type canvas_item;
render_mode unshaded;

#include "res://Sts2DynamicCards/ascenders_bane/cloud.gdshaderinc"
#include "res://Sts2DynamicCards/guilty/vapour.gdshaderinc"
#include "res://Sts2DynamicCards/guilty/edge.gdshaderinc"
#include "res://Sts2DynamicCards/guilty/grip_fog.gdshaderinc"

uniform float cycle;
uniform float grip_cycle;
uniform vec4 hand_opacity;
uniform float freedom;
uniform float release;
uniform float nestled;
uniform bool show_light;
uniform sampler2D silhouettes : filter_linear, repeat_disable;

varying vec2 local;
varying float stroke;
varying float along;
varying float depth;
varying float weight;

// Each of the existing seven strips has a front and a return behind the
// frame. The endpoints of the two surviving folds form a reversed S.
vec3 curve(vec3 p, vec3 a, vec3 b, vec3 q, float t, out vec2 normal) {
  vec3 u = mix(p,a,t), v = mix(a,b,t), w = mix(b,q,t);
  vec3 l = mix(u,v,t), r = mix(v,w,t);
  vec2 tangent = r.xy-l.xy;
  normal = normalize(vec2(-tangent.y,tangent.x));
  return mix(l,r,t);
}

vec3 path(int id, float t, float a, out vec2 normal, out float width, out float ink) {
  float breach = smoothstep(.0,.38,freedom);
  float loose = smoothstep(.24,.79,freedom);
  float clear = smoothstep(.55,1.,freedom);
  float lift = 34.*release;
  float drift = sin(a+float(id)*1.9);
  ink = 1.;
  if (id==0) {
    // Far side of the title, then over the right shoulder. As the sky
    // opens, the return no longer reaches into the painting.
    width = mix(15.,9.,clear);
    return curve(vec3(-37.+55.*breach+36.*drift,-207.-29.*breach+9.*drift,-1.),
      vec3(153.,-258.+30.*loose+16.*cos(a),-1.),vec3(251.-6.*clear,-159.+27.*drift,.8),
      vec3(78.+23.*loose+16.*cos(a),-25.-49.*loose-lift+18.*drift,1.),t,normal);
  }
  if (id==1) {
    // First to lose purchase. Draw back towards the banner before
    // vanishing behind it, leaving a permanent opening at three.
    width = 15.-5.*breach;
    ink = 1.-smoothstep(.12,.48,freedom);
    return curve(vec3(-93.,-185.+9.*drift,-1.),vec3(-220.,-150.+65.*breach,-1.),
      vec3(-183.,-80.+57.*breach+21.*drift,1.),vec3(-65.-66.*breach,-26.+39.*breach+17.*drift,1.),t,normal);
  }
  if (id==3) {
    width = mix(15.,9.5,clear);
    return curve(vec3(-117.-22.*clear,2.+74.*loose+23.*drift,-1.),
      vec3(-217.+13.*clear,121.+33.*drift,.26),vec3(-175.,194.+12.*loose,1.),
      vec3(-46.+30.*loose+32.*cos(a),229.+3.*loose+12.*drift-lift,1.),t,normal);
  }
  if (id==4) {
    width = 13.-3.*loose;
    ink = 1.-smoothstep(.69,.98,freedom);
    return curve(vec3(120.,-82.+41.*loose+19.*cos(a),-1.),vec3(236.,-5.+37.*drift,0.),
      vec3(142.,9.+56.*loose,1.),vec3(103.+16.*loose,79.+49.*loose+24.*drift,1.),t,normal);
  }
  if (id==6) {
    width = 15.;
    ink = 1.-smoothstep(.17,.60,freedom);
    return curve(vec3(121.,55.+31.*loose,-1.),vec3(206.,116.+14.*drift,-.4),
      vec3(189.,205.+9.*drift,1.),vec3(24.+66.*loose+17.*drift,232.-29.*loose,1.),t,normal);
  }
  // Broad folds of shadow behind the lower grips. The right one
  // disappears first. Keep the bottom rail clear of the rules.
  width = 37.;
  ink = 1.-smoothstep(.31,.74,freedom);
  return curve(vec3(155.-114.*loose,153.+44.*loose,1.),vec3(97.,261.+5.*drift,1.),
    vec3(-75.,260.-5.*drift,1.),vec3(-154.,157.+23.*loose,1.),t,normal);
}

// Perimeter coordinate, including the rounded corners.
vec2 hem(float s, float across) {
  float arc = max(0.,abs(s)-116.);
  float bend = min(PI*.5,arc/45.);
  vec2 n = vec2(sign(s)*sin(bend),cos(bend));
  return vec2(clamp(s,-116.,116.),178.-max(0.,arc-22.5*PI))+(45.+42.*across)*n;
}

void vertex() {
  int id = int(floor(UV.x*.5));
  stroke = float(id);
  along = UV.x-stroke*2.;
  float a = cycle*TAU;
  weight = 1.;
  depth = 1.;
  if (id==7) {
    VERTEX = hem((along-.5)*1060.,UV.y);
  } else if (id==2) {
    // The narrow beam uses the same strip budget as the old third wisp.
    VERTEX = vec2(-133.+236.*along,-186.+91.*UV.y);
    weight = 1.-smoothstep(.45,.68,freedom);
  } else {
    vec2 n;
    float width;
    vec3 pos = path(id,along,a,n,width,weight);
    float turn = 10.*along+stroke*2.74;
    float wind = 5.3*sin(turn-a)+2.1*sin(turn*1.89-2.*a)+1.3*sin(3.2*turn-3.*a);
    pos.xy += n*wind*(id==5 ? .37 : 1.);
    pos.z += .38*sin(5.*along-a+stroke);
    float back = 1.-smoothstep(-.9,.12,pos.z);
    pos.x -= sign(pos.x)*nestled*mix(5.,10.,back);
    VERTEX = pos.xy+n*UV.y*width;
    depth = pos.z;
  }
  local = VERTEX;
}

// Light travels up from the painted fingertips. On the first successful
// reach a slit opens at the bevel. Later the shared daylight takes over.
vec4 first_light(float d) {
  float a = TAU*cycle;
  float reach = .5-.5*cos(2.*TAU*grip_cycle);
  float start = smoothstep(.02,.25,freedom);
  float open = smoothstep(.25,.51,freedom);
  float x = local.x+26.-.32*(local.y+209.);
  float y = local.y+209.;
  float sep = start*(21.+33.*reach+72.*open);
  float edge = abs(x)-sep;
  float bias = x+34.*sin(a);
  float wing = y+12.-.0027*bias*bias+3.2*sin(.04*x-a)+2.3*sin(.075*x-2.*a);
  float cut = smoothstep(-8.,14.,edge)*(1.-smoothstep(66.,92.,abs(x)));
  float lift = cut*(1.-open)*smoothstep(-1.,3.,d);
  float width = .85+4.8*(.5+.5*sin(x*.048-2.*a));
  float veil = .52*(1.-smoothstep(width-.67,width+.86,abs(wing)))+.14*exp(-abs(wing)*.13);
  float tint = smoothstep(-.1,.86,.51+.34*sin(.045*x-2.*a)+.07*wing);
  vec4 fold = vec4(mix(vec3(.21,.073,.35),vec3(.62,.12,.73),tint),veil*lift);
  if (!show_light || start<=0.) return fold;
  float flare = mix(.57+.30*reach,.84,open)*start;
  float rim = exp(-1.1*abs(d))*exp(-abs(x)/(17.+36.*open));
  float beam = exp(-abs(x)/(4.+7.*reach+14.*open));
  float tip = length(vec2(x*.74,y-68.));
  float glint = .63*exp(-tip*.052)+.27*beam;
  glint *= smoothstep(-59.,-12.,y)*(1.-smoothstep(73.,90.,y));
  glint *= .26+.74*smoothstep(17.,32.,abs(y-33.));
  glint += 1.5*rim+.48*exp(-length(vec2(x*.72,y))*.066);
  glint += .66*exp(-abs(x)*.67-abs(y)*.21)+.71*exp(-abs(x)*.065-abs(y)*1.22);
  // Start each spark beside the gold fingertip. The title interrupts
  // its flight, then the same speck emerges at the opening in the silk.
  for (int i=0; i<3; i++) {
    float seed = float(i);
    float life = fract(4.*grip_cycle+seed*.333);
    vec2 pos = vec2((7.+4.*seed)*sin(life*4.+seed*8.),70.-103.*life);
    float radius = length(vec2(x,y)-pos);
    float clear = smoothstep(14.,23.,abs(y-33.));
    glint += clear*sin(PI*life)*(1.-open)*(.85*exp(-radius*1.1)+.15*exp(-radius*.24));
  }
  return over(fold,vec4(1.,.79,.39,min(.9,flare*glint)));
}

// Accelerating folds and long tapered tips share the same ten-second
// current. A short, angular split repeats the cuts in the portrait.
vec4 silk(float y) {
  float a = cycle*TAU;
  float t = along;
  float z = stroke*2.1;
  float roll = 11.*t-2.*a+z;
  float wave = sin(roll+.43*sin(5.*t-a));
  float swell = smoothstep(-.86,.98,wave);
  float tail = min(min(t*3.1,1.),(1.-t)*2.4);
  float pulse = smoothstep(-.69,.34,cos(a-7.*t-z));
  float open = smoothstep(.38,1.,freedom);
  float heat = smoothstep(.40,1.,freedom+.054*wave);
  float noise = facets(vec2(t*6.2+cos(a),z+y*.84+sin(a)));
  float ridge = y+.13*sin(16.*t-2.*a+z)+.23*noise;
  float width = tail*(.17+.54*swell+.09*sin(2.*roll)+.21*noise)*(.38+.62*pulse);
  float aa = clamp(fwidth(ridge)*.58,.018,.15);
  float shell = 1.-smoothstep(width-aa,width+aa,abs(ridge));
  float diagonal = ridge-.88*width+max(0.,t-.34-.09*wave)*1.21;
  float slash = (1.-smoothstep(.01,.04+.41*width,abs(diagonal)))*smoothstep(.28,.45,t);
  float body = shell*(1.-.93*slash);
  float facet = smoothstep(-aa,aa,ridge+.08+.21*wave+.14*noise);
  float turn = clamp(.22+.42*swell+.22*facet+.27*noise,0.,1.);
  vec3 purple = mix(vec3(.255,.066,.46),vec3(.815,.13,.83),turn);
  vec3 amber = mix(vec3(.52,.313,.42),vec3(1.,.81,.52),turn);
  vec3 color = mix(purple,amber,heat);
  color = mix(color,vec3(.83,.53,.83),.32*sin(PI*freedom));
  float fine = ridge-(.58+.12*noise)*sin(8.*t-a+z);
  float filament = 1.-smoothstep(.01,.037+.05*tail+aa,abs(fine));
  float shine = 1.-smoothstep(.0,.066+aa,abs(ridge-.74*width));
  vec3 rim = mix(vec3(.80,.46,.96),vec3(1.,.895,.67),heat);
  color = mix(color,rim,.35*filament+.18*shine);
  float veil = .11*tail*(1.-smoothstep(.0,.99,abs(ridge)));
  float alpha = max(.96*body,.57*filament*tail)+veil;
  alpha *= mix(.53+.47*pulse,.79+.21*pulse,open)*smoothstep(.0,.09,t)*(1.-smoothstep(.86,1.,t));
  return vec4(color,min(.93,alpha)*(1.-smoothstep(.84,1.,abs(y)))*(1.-.17*open));
}

// A broken dark hem joins the bottom wrists. It is a shadow with an
// illuminated fold, not another bright ribbon spanning the rules.
vec4 hem_shadow(float y) {
  float a = cycle*TAU;
  float t = along;
  float plane = facets(vec2(t*8.+cos(a),y+.86*sin(a)));
  float ridge = abs(t-.5+.035*sin(a));
  float fold = abs(fract(t*4.6+.18*sin(a)+.07)-.5);
  float point = 1.-smoothstep(.01,.5,ridge);
  float edge = y+.31*plane+.15*sin(15.*t-a)+.21*point;
  float width = (.51+.18*cos(18.*t-2.*a)+.21*plane+.27*fold)*sin(PI*t);
  float bank = 1.-smoothstep(width-.05,width+.08,abs(edge));
  // Two nested, tapered planes with a torn edge. Avoid a straight line
  // joining the wrists when they are at different depths.
  float high = edge-.22-.25*sin(12.*t-2.*a+.9)-.67*fold;
  float sweep = edge+.46-.44*fold+.16*sin(18.*t+a);
  float upper = (1.-smoothstep(.04,.14,abs(high)))*smoothstep(.1,.43,fold);
  float lower = 1.-smoothstep(.06,.14,abs(sweep)+.11*plane);
  float glint = smoothstep(-.06,.09,plane+.20*edge+.26*sin(23.*t+2.*a));
  vec3 ink = mix(vec3(.065,.035,.128),vec3(.16,.097,.253),glint);
  ink += vec3(.20,.107,.26)*(upper+.64*lower)*(.42+.54*glint);
  return vec4(ink,.83*max(bank,.47*lower*point)*smoothstep(.0,.21,min(t,1.-t)));
}

#include "res://preview/guilty/wrist_mist.gdshaderinc"

void fragment() {
  if (weight<.002 || release>=1.) discard;
  float d = bezel(local);
  float front = smoothstep(-.31,.38,depth);
  float mask = room(local,d)*mix(smoothstep(-1.,2.,d),1.,front);
  if (mask<.001) discard;
  vec4 color;
  if (stroke==2.) {
    color = first_light(d);
  } else if (stroke==7.) {
    color = mist_at_edge(d);
  } else if (stroke==5.) {
    color = hem_shadow(UV.y);
  } else {
    color = silk(UV.y);
    float text = smoothstep(24.,47.,local.y)*(1.-smoothstep(145.,173.,local.y));
    float art = 1.-smoothstep(-10.,20.,local.y);
    mask *= 1.-max(text,art)*(1.-smoothstep(55.+43.*text,110.+10.*text,abs(local.x)));
    color.rgb *= mix(.68,1.,front);
    color.a *= mix(.71,1.,front);
  }
  if (wandering && stroke!=2.) {
    int i = grip_at(local);
    // The silk disappears behind the hand, never over the fingertips.
    vec2 uv = (local-field.xy)/field.zw;
    vec4 hand = texture(silhouettes,clamp(uv,vec2(.001),vec2(.999)));
    float reach = dot(local-roots[i].xy,roots[i].zw);
    float above = smoothstep(-5.,13.,reach-45.*(1.-wakes[i].x));
    float palm = hand.a*smoothstep(.16,.80,wakes[i].x)*(1.-smoothstep(.14,.72,immersion[i]));
    palm *= smoothstep(.0,.55,hand_opacity[i]);
    if (stroke==7.) {
      // The bevel is visible through the transparent wrist. Carry the
      // actual painted hand across that edge before the smoke takes over.
      color.a *= 1.-palm*smoothstep(13.,30.,reach);
      float cuff = smoothstep(-14.,6.,reach)*(1.-smoothstep(15.,41.,reach));
      float blend = smoothstep(-23.,-7.,d)*(1.-smoothstep(21.,49.,d));
      vec3 tint = hand.rgb/max(.001,hand.a);
      tint = mix(tint,vec3(.53,.406,.74),.3);
      tint *= mix(vec3(1.),vec3(1.21,1.18,.87),smoothstep(.38,1.,freedom));
      color = over(color,vec4(tint,palm*cuff*blend*hand_opacity[i]*(i<2 ? .39 : .66)));
    } else {
      if (stroke==5.) mask *= 1.-wrist_tail(i,local).a;
      mask *= 1.-palm*above;
    }
  }
  COLOR = vec4(color.rgb,color.a*weight*mask*(1.-.23*nestled)*(1.-release));
}
