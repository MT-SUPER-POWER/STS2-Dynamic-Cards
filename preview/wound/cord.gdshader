shader_type canvas_item;
render_mode unshaded;
#include "res://preview/wound/stitches.gdshaderinc"

varying flat vec4 detail;
varying float rise;
varying float along;
varying float twine;

vec2 cubic(vec2 a,vec2 b,vec2 c,vec2 d,float t) {
  vec2 ab = mix(a,b,t), bc = mix(b,c,t), cd = mix(c,d,t);
  return mix(mix(ab,bc,t),mix(bc,cd,t),t);
}

void vertex() {
  int i = int(CUSTOM0.x);
  float lip = CUSTOM0.y;
  float arm = CUSTOM0.z;
  float layer = CUSTOM0.w;
  float t = UV.x;
  float age = timing[i];
  float loose = parted[i];
  float taut = pressure[i];
  float seal = 1.-smoothstep(.49,.88,parted.w);
  float clock = motion.x;
  float seed = float(i)*4.3 + lip*1.7 + arm*.89;
  vec2 pin = paper(hole(i,lip,arm));
  float hanging = 1.-smoothstep(.02,.92,taut);
  vec2 knot = paper(vec2(SEATS[i]+2.6*sin(seed-arm*.89-lip*1.7+1.4),-1.4));
  knot.y -= 2.3 + 6.*hanging;
  knot.x += 2.1*arm*hanging + .19*motion.z;
  vec2 delta = knot-pin;
  vec2 bow = vec2(arm*lip*(3.+10.*hanging),-4.1-8.*hanging);
  vec2 b = pin+.29*delta+bow;
  vec2 c = pin+.69*delta+.41*bow;
  // Stored tension first flicks the two ends out of the picture plane.
  // Their free tips then settle independently under gravity.
  float whip = sin(age*27.) * exp(-age*7.7);
  float kick = hump(age,.0,.083,.253);
  float swing = .28*arm+.25*sin(seed)+.22*sin(clock*2.86+seed)
              + 1.3*whip*lip + .049*motion.z;
  float long_end = step(.0,arm*lip*(i==1 ? -1. : 1.));
  float outer = (i==0 || i==1) ? -1. : 1.;
  swing += .42*outer*lip + .23*sin(clock*1.8+seed);
  float tuck = (1.-long_end)*smoothstep(.13,.48,age)*loose;
  float length0 = (8.+14.*long_end+2.*sin(seed))*(1.+.25*kick)*(1.-.94*tuck);
  if (i==2 && lip>.0) { length0 *= .69; }
  vec2 rest = vec2(sin(swing),cos(swing))*length0;
  vec2 spring = (lip*ACROSS-ALONG*arm*.71)*length0;
  vec2 tip = pin + mix(rest,spring,kick);
  vec2 hook = vec2(arm*(8.+4.*whip),-6.-5.*long_end) * (1.-tuck);
  b = mix(b,pin+hook,loose);
  c = mix(c,tip-hook*.75-vec2(0.,3.)*(1.-tuck),loose);
  knot = mix(knot,tip,loose);
  // Frayed plies share the last quarter of each bent cord.
  if (layer>2.5) {
    t = .72+.28*t;
    knot += vec2(4.7*arm,2.5*lip)*loose;
  }
  vec2 axis = mix(mix(b-pin,c-b,t),mix(c-b,knot-c,t),t);
  vec2 n = normalize(vec2(-axis.y,axis.x)+vec2(.0001));
  float radius = (2.28 - .19*taut + .14*arm)*(1.-.85*loose*smoothstep(.21,1.,t));
  radius *= (.69+.31*smoothstep(.0,.18,t))*(1.-.94*tuck);
  if (layer>2.5) { radius = .63*loose; }
  float height = sin(1.52*t)*(1.-.67*loose)+.64*loose*sin(3.14*t);
  if (layer < .5) {
    radius += 1.36;
    pin += vec2(1.2,1.2);
    b += vec2(1.3,3.6);
    c += vec2(1.5,4.4);
    knot += vec2(1.6,3.1);
  }
  float knot_wrap = hump(t,.62,.77,.94)*(1.-loose)*step(0.,arm);
  radius += knot_wrap*1.14;
  vec2 pos = cubic(pin,b,c,knot,t);
  VERTEX = pos + n * radius * UV.y;
  if (seal < .001 || (layer>2.5 && loose<.01)) { VERTEX = vec2(0.); }
  detail = vec4(layer,seal*(1.-tuck),arm,lip);
  twine = knot_wrap;
  rise = height;
  along = t*lip*length(delta);
}

void fragment() {
  float v = UV.y;
  float aa = clamp(fwidth(v)*.63,.095,.6);
  float d = abs(v);
  float layer = detail.x;
  vec4 ink;
  if (layer < .5) {
    ink = vec4(.052,.001,.021, (1.-smoothstep(.28,1.21,d))*.79);
  } else {
    // Waxed black thread: a cool cylindrical glint over a warm reflected edge.
    float u = along*1.98 + v*2.5;
    float twill = .5+.5*sin(u);
    float bevel = 1.-smoothstep(.25,.87,d);
    float ridge = 1.-smoothstep(.05,.35,abs(v+.36*detail.w+.09*sin(u)));
    vec3 base = vec3(.018,.007,.024);
    base += vec3(.13,.104,.16)*bevel*(.53+.47*twill);
    base += vec3(.34,.30,.32)*ridge*(.3+.7*twill)*(.31+.69*rise);
    float warm = 1.-smoothstep(.0,.21,abs(v-.68*detail.w));
    base += vec3(.71,.19,.038)*warm*(.1+.44*rise+.51*motion.y);
    // The standing part winds round the near cord at the crossing.
    float tie = sin(UV.x*126. + .72*v);
    vec3 binding = vec3(.167,.077,.054) + vec3(.36,.239,.13) * max(.0,tie)*bevel;
    base = mix(base,binding,twine);
    if (layer < 1.5) { base *= 1.-smoothstep(.62,.99,UV.x)*.77; }
    if (layer > 2.5) { base += vec3(.27,.048,.02); }
    ink = vec4(base,1.-smoothstep(.96-aa,.97+aa,d));
  }
  COLOR *= ink * vec4(vec3(1.),detail.y);
}
