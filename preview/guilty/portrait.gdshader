shader_type canvas_item;
render_mode unshaded;

uniform float cycle;
uniform float nestled;
// Preview only. Zero is five fights remaining, one is the final fight.
uniform float freedom : hint_range(0.,1.) = 0.;
uniform sampler2D figures : filter_linear;
uniform vec4 left_wrist;
uniform vec4 right_wrist;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;

const vec2 SIZE = vec2(1000.,760.);
const vec2 WRIST = vec2(482.,361.);
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

float beat(float s, float start, float peak, float hold, float end) {
  return smoothstep(start,peak,s)*(1.-smoothstep(hold,end,s));
}

vec2 turn(vec2 p, float a) {
  return vec2(p.x*cos(a)-p.y*sin(a), p.x*sin(a)+p.y*cos(a));
}

float smoke(vec2 uv) {
  return texture(cloud,uv).r-.5;
}

// The four pointed shapes close in from behind the arm. The unpainted
// strip just right of the fingers provides the backdrop as the hand moves.
vec2 shadow_uv(vec2 p, float phase, float tension) {
  float sign_x = p.x < 505. ? -1. : 1.;
  float near = 1.-smoothstep(142.,510.,abs(p.x-505.));
  float reach = 65.*tension - 102.*freedom + 18.*sin(phase*2.+sign_x+p.y*.008);
  p.x += sign_x*near*reach;
  p.y -= near*(42.*tension + 13.*sin(phase+sign_x*1.8));
  // There's a narrow gap between the two blades occupied by the thumb.
  float gap = smoothstep(138.,150.,p.y)*(1.-smoothstep(237.,249.,p.y));
  p.x = sign_x<0. ? min(p.x,393.-26.*gap) : max(p.x,619.);
  return clamp(p/SIZE,vec2(.002),vec2(.998));
}

// A rigid palm turns about the cuff. The bottom of the arm stays embedded
// in the crowd. The fingers open a little at the top of the reach.
vec2 arm_point(vec2 p, vec2 travel, float angle, float stretch) {
  float give = 1.-smoothstep(408.,690.,p.y);
  vec2 q = WRIST+turn(p-WRIST-travel*give,-angle*give);
  // The long pair of fingers yield slightly after the wrist is pulled.
  float bend = 1.-smoothstep(70.,253.,q.y);
  q.x += bend*(2.5-8.*stretch);
  float thumb = (1.-smoothstep(416.,472.,q.x))*(1.-smoothstep(222.,332.,q.y));
  q.x += thumb*stretch*17.;
  q.y += thumb*stretch*7.;
  return q;
}

// The two violet hands hide part of the forearm. Fill just this region
// from the last clear cross section of the wrist in the installed texture.
vec2 arm_uv(vec2 p, out float x) {
  float y = max(0.,p.y-355.);
  float left = 428.+5.*(1.-exp(-.22*y))+16.*(1.-exp(-.016*y))-.00021*y*y;
  float right = 533.-2.*(1.-exp(-.24*y))+.16*y;
  x = (p.x-left)/(right-left);
  float u = x+.095*sin(.016*y)*sin(PI*x)*(1.-smoothstep(90.,290.,y));
  return clamp((y==0. ? p : vec2(428.+105.*u,355.))/SIZE,vec2(.002),vec2(.998));
}

float gold_mask(vec3 ink, vec2 p, float x) {
  float edge = max(smoothstep(-.008,.19,ink.r-ink.b),1.-smoothstep(.06,.24,max(ink.r,ink.b)));
  // Preserve the painted violet reflection along the outside finger.
  float facet = 538.-.145*(p.y-210.);
  edge = max(edge,(1.-smoothstep(10.,13.,abs(facet-p.x)))*smoothstep(75.,95.,p.y));
  edge *= 1.-smoothstep(99.,114.,abs(p.x-475.));
  return mix(edge,1.-smoothstep(.484,.506,abs(x-.5)),smoothstep(354.,361.,p.y));
}

// Separate left/right arms at the existing gap in the painting. Wrists
// follow the hero hand, while the nearest fingers slip independently.
vec2 crowd_uv(vec2 p, vec2 travel, vec2 grip, float phase) {
  float dx = p.x-492.-travel.x;
  // Split at the gap between the gripping hands. Below the cuffs the
  // displacement must converge gently or it would fold the lower fingers.
  float release = smoothstep(.0,.48,freedom);
  float high = mix(smoothstep(-12.,15.,dx),step(0.,dx),release);
  float right = mix(high,smoothstep(-162.,162.,dx),smoothstep(532.,611.,p.y));
  float lock = mix(grip.x,grip.y,right);
  float side = right*2.-1.;
  float inner = 1.-smoothstep(74.,281.,abs(dx));
  float sway = sin(phase*2.+p.x*.013) + .38*sin(phase*3.-p.y*.008);
  float pin = 1.-smoothstep(522.,742.,p.y);
  // The high hand slips first. The lower one keeps its grip for longer.
  float loose = mix(smoothstep(.24,.96,freedom),smoothstep(.02,.73,freedom),right);
  float reach = mix(68.,46.,right)*lock;
  float curl = 1.-smoothstep(40.,142.,abs(p.y-(445.-87.*right+travel.y-reach)));
  vec2 outer = vec2(side*(44.*freedom-40.*lock+8.*sway),13.*sway-58.*lock+36.*freedom);
  vec2 grasp = travel*vec2(1.,.63)+vec2(side*(19.-27.*lock-9.*lock*curl),29.-reach);
  grasp += vec2(side*70.,24.)*loose;
  vec2 shift = mix(outer,grasp,inner)*pin;
  shift.y += 6.*sway;
  shift.x *= smoothstep(0.,120.,min(p.x,1000.-p.x));
  return (p-shift)/SIZE;
}

float crowd_mask(vec3 ink, vec2 p) {
  float palm = smoothstep(-.012,.022,ink.g-.47*ink.r)*smoothstep(.02,.09,ink.b-ink.r);
  return max(palm,smoothstep(644.,670.,p.y))*smoothstep(355.,361.,p.y);
}

// Only the front pair cast silhouettes across the portrait. Sample each
// moving hand again at an inward angle, anchored to its actual screen wrist.
// The trailing sleeve goes back into the same mist at the side of the frame.
vec4 grasp(vec2 p, vec4 source, vec2 wrist, float side, float reach, float noise) {
  if (source.z<.1 || reach<.002) return vec4(0.);
  vec2 inward = normalize(vec2(-side,-.54+(.43-.06*side)*reach));
  float edge_y = clamp(4.*(source.y+168.-.98*source.z),248.,663.);
  vec2 entry = vec2(500.+500.*side,edge_y);
  vec2 end = wrist+vec2(side*143.,-41.-side*22.);
  vec2 heel = mix(entry-inward*128.,end,reach);
  vec2 r = p-heel;
  float along = dot(r,inward);
  float across = dot(r,vec2(-inward.y,inward.x));
  vec2 dir = normalize(vec2(-side*.60,-.80));
  vec2 offset = (along*dir+across*vec2(-dir.y,dir.x)) / 71.;
  vec2 at = .5+(source.xy+source.z*offset)/vec2(600.,640.);
  vec4 ghost = texture(figures,at);
  float glint = 1.-texture(figures,at-vec2(.0006,.0023)).a;
  float pad = (1.-smoothstep(2.05,2.33,length(offset)))*smoothstep(-13.,14.,along);
  float shape = ghost.a*pad;
  float span = max(1.,(entry.x-heel.x)*side);
  float ratio = (entry.x-p.x)*side/span;
  float u = clamp(ratio,0.,1.);
  float middle = mix(edge_y,heel.y,u)+sin(PI*u)*(33.+41.*noise);
  float h = p.y-middle;
  float w = mix(59.,22.,u);
  float billow = (1.-u)*noise*45.;
  float haze = 2.+(1.-u)*36.;
  float sleeve = (1.-smoothstep(w-haze,w+haze,abs(h+billow)))*(1.-smoothstep(.92,1.08,ratio));
  float fringe = (1.-smoothstep(0.,23.,abs(h-.86*w-1.9*billow)))*(1.-smoothstep(.12,.78,u));
  sleeve = max(sleeve,.73*fringe)*smoothstep(0.,105.,span);
  float seam = 1.-smoothstep(.5,6.,abs(h+.62*w+billow));
  float cuff = 1.-smoothstep(10.,26.,length(r));
  float body = max(cuff,sleeve);
  float fingers = smoothstep(.30,.92,ghost.g);
  vec3 limb = mix(vec3(.102,.050,.208),vec3(.30,.18,.47),.48+noise+.18*u);
  limb += vec3(.22,.11,.285)*seam*4.*u*(1.-u);
  vec3 tips = vec3(.69,.498,.938)+vec3(.207,.223,.092)*glint;
  vec3 ink = mix(limb,tips,fingers*shape);
  float opacity = max(shape,body*mix(.60,.97,u))*smoothstep(.0,.53,reach)*(.32+.68*reach);
  return vec4(ink,opacity);
}

void fragment() {
  vec2 p = UV*SIZE;
  float a = cycle*TAU;
  float s = cycle*10.;
  float up = beat(s,.35,1.96,2.23,2.68) + beat(s,2.98,4.08,4.36,4.85)
           + beat(s,5.18,5.92,6.13,6.56) + beat(s,7.10,8.44,8.76,9.98);
  float first = beat(s,2.16,2.65,2.76,3.58);
  float second = beat(s,4.32,4.80,4.95,5.61);
  float last = beat(s,6.02,6.57,6.87,7.92);
  float down = first*.77+second*.96+last;
  vec2 grip = vec2(
    max(beat(s,1.58,2.33,2.78,3.87),beat(s,3.77,4.52,4.98,5.94)),
    max(beat(s,2.68,3.44,3.92,4.70),beat(s,5.23,6.17,6.81,7.94)));
  grip.x = max(grip.x,.78*beat(s,5.94,6.46,6.74,7.63));
  float restraint = 1.-freedom;
  grip *= vec2(1.-smoothstep(.23,1.,freedom),1.-smoothstep(.02,.84,freedom));
  float tension = max(grip.x,grip.y);
  float lean = grip.y-grip.x;
  float breath = sin(a*2.-.5);
  // Keep the bright fingertips below the banner. At the same instant in
  // the cycle each successive stage has a higher resting point, less recoil.
  float lift = mix(65.,-3.,freedom) + (51.+7.*nestled)*down*restraint;
  lift -= mix(57.,5.,freedom)*up;
  vec2 travel = vec2(22.*lean+6.*sin(a*3.),lift+5.*breath);
  float angle = -.091*lean + .043*sin(a*2.)-.044*second*restraint;
  float pressure = tension*.58+down*.42*restraint;

  vec2 back = shadow_uv(p,a,pressure);
  vec3 sky = texture(TEXTURE,vec2(.615,clamp(UV.y,.002,.60))).rgb;
  vec3 blades = texture(TEXTURE,back).rgb;
  float sides = smoothstep(105.,158.,abs(p.x-505.)+pressure*58.);
  float shade = sides*(1.-smoothstep(350.,462.,back.y*SIZE.y));
  vec3 color = mix(sky,blades,shade);

  vec2 air = UV*vec2(1.42,1.06)+vec2(.023*sin(a),cycle);
  float eddy = smoke(air);
  float fold = smoke(air*2.+vec2(eddy*.54,eddy*.38)+vec2(.41,.15));
  float n = .74*eddy+.42*fold;
  float low = smoothstep(91.,552.,p.y+83.*n);
  float hollow = smoothstep(100.,510.,abs(p.x-488.));
  color *= 1.-(.13+.17*pressure)*hollow;
  color += vec3(.225,.133,.26)*freedom*(1.-.67*low)*(1.-.61*hollow);
  color += vec3(.079,.023,.123)*(1.-hollow)*up;
  color += vec3(.19,.085,.28)*n*(.45+low);
  color = mix(color,vec3(.084,.039,.172),low*(.19+.43*pressure));

  vec2 q = arm_point(p,travel,angle,up);
  float x;
  vec2 uv = arm_uv(q,x);
  vec3 hand = texture(TEXTURE,uv).rgb;
  float gold = gold_mask(hand,q,x);
  float cuff = smoothstep(355.,546.+96.*freedom,q.y);
  hand = mix(hand,vec3(.076,.02,.056),cuff);
  float weight = smoothstep(156.,480.,q.y);
  hand *= 1.-vec3(.34,.43,.15)*weight*pressure;
  hand += vec3(.06,.046,.078)*up*smoothstep(.30,.82,hand.g);
  color = mix(color,hand,gold);

  vec2 hand_uv = crowd_uv(p,travel,grip,a);
  vec3 paint = texture(TEXTURE,clamp(hand_uv,vec2(.002),vec2(.998))).rgb;
  float mass = crowd_mask(paint,hand_uv*SIZE);
  // Keep one side's withdrawing fingers from reappearing on the other.
  float side = sign(p.x-492.-travel.x);
  float split = smoothstep(-2.,5.,side*(hand_uv.x*SIZE.x-492.));
  mass *= mix(split,1.,smoothstep(605.,637.,p.y));
  float fingers = smoothstep(.43,.90,paint.b);
  paint += vec3(.085,.041,.116)*tension*fingers;
  float cast_l = beat(s,3.08,4.59,4.93,5.85)*(1.-smoothstep(.06,1.,freedom));
  float cast_r = beat(s,4.72,6.06,6.57,7.54)*(1.-smoothstep(.0,.90,freedom));
  vec4 shadow_l = grasp(p,left_wrist,WRIST+travel,-1.,cast_l,n);
  vec4 shadow_r = grasp(p,right_wrist,WRIST+travel,1.,cast_r,n);
  // Slip behind the foreground fingers, with a contact shadow on the gold.
  float touch = max(shadow_l.a,shadow_r.a)*gold;
  color *= 1.-vec3(.12,.20,.08)*touch;
  color = mix(color,shadow_l.rgb,shadow_l.a);
  color = mix(color,shadow_r.rgb,shadow_r.a);
  color = mix(color,paint,mass);

  // Mist is pulled uphill along the two painted sleeves. Leave the
  // reaching fingers and the bright upper palm clear.
  float dx = abs(p.x-(488.+travel.x));
  float ribbon = p.y-424.-.31*dx + 109.*pressure+94.*n+18.*sin(.016*p.x+a*2.);
  float front = smoothstep(-65.,64.,ribbon);
  float band = (1.-smoothstep(4.,74.,abs(ribbon)))*(.48+.46*fold);
  // As the grip closes, the mist leaves a narrow crest behind the moving front.
  float streak = 1.-smoothstep(0.,7.+11.*low,abs(ribbon+32.*fold+10.*eddy));
  float draw_in = smoothstep(46.,147.,dx)*(1.-smoothstep(430.,564.,dx));
  streak *= draw_in*(.09+.32*pressure)*smoothstep(-.24,.31,n+.11);
  float mask = 1.-.91*fingers*mass;
  vec3 purple = mix(vec3(.094,.047,.19),vec3(.40,.20,.62),.43+n);
  color = mix(color,purple,mask*(.46*band+.47*front*(.62+n))*(1.-.72*freedom));
  color += vec3(.29,.17,.48)*mask*streak;
  float trail = 1.-smoothstep(0.,87.,abs(p.y-610.+92.*n+27.*sin(p.x*.013+a)));
  color = mix(color,vec3(.251,.105,.38),.41*trail*freedom*mask);
  color *= 1.-.23*smoothstep(532.,795.,p.y+117.*n);
  COLOR = vec4(color,1.)*tint;
}
