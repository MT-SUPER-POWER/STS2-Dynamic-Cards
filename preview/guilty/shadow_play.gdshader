shader_type canvas_item;
render_mode unshaded;

#include "res://preview/guilty/vapour.gdshaderinc"

// The painted hand, its captors and their shadows all come from the portrait.
uniform sampler2D art : filter_linear, repeat_disable;
uniform sampler2D sky_ink : filter_linear_mipmap, repeat_disable;
uniform float cycle;
uniform float release;
uniform float freedom : hint_range(0., 1.) = 0.;
uniform bool wandering;
uniform vec4 pressure;
const vec2 SIZE = vec2(1000.,760.);
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

vec2 turn(vec2 p, float a) {
  float c = cos(a);
  float s = sin(a);
  return vec2(p.x*c-p.y*s,p.x*s+p.y*c);
}

float phrase(float t, vec4 keys) {
  return smoothstep(keys.x,keys.y,t)*(1.-smoothstep(keys.z,keys.w,t));
}

vec3 sample_art(vec2 p) {
  return texture(art,clamp(p,vec2(1.),SIZE-1.)/SIZE).rgb;
}

// Blue over red isolates the violet sleeves, green separates the palms
// from the magenta shapes in the sky.
float violet(vec3 c) {
  return smoothstep(.022,.091,c.b-c.r)*smoothstep(-.012,.029,c.g-.47*c.r);
}

// Sample the four painted purple wisps independently of the moving arm.
// Clear sky just to the right of the wrist supplies their background.
vec3 breathing_sky(vec2 p, float a, out float streak, out float haze) {
  float side = sign(p.x-500.);
  float x = 500.-abs(p.x-500.);
  float height = p.y + .46*x;
  // Move from the edge towards the light and slightly upwards. The two
  // sides have different phases, but neither follows the tug on the wrist.
  vec2 flow = vec2(x/632.-cycle+.37*side,height/525.+.04*sin(a+side));
  float plume = cloud_at(flow);
  float curl = cloud_at(flow*2.+vec2(.17*plume,.28*plume+.43));
  float fold = cloud_at(flow*3.+vec2(.18*curl,-.26*plume));
  float n = .76*plume+.34*curl+.13*fold;
  float drift = x*.015-a+1.55*side;
  vec2 q = p+vec2(side*(10.*sin(drift)+21.*plume),34.*plume+9.*sin(drift)-9.*curl);
  vec3 sky = sample_art(vec2(595.,min(p.y,465.)));
  // A soft bank under a narrower moving fold keeps the painted contour,
  // without tracing several hard copies of its edge as it moves.
  float bank = textureLod(sky_ink,q/SIZE,2.85).b;
  float fold_blue = textureLod(sky_ink,(q+vec2(0.,fold*16.))/SIZE,.85).b;
  float wings = 1.-smoothstep(602.,653.,q.y+.78*x);
  float pigment = mix(bank,fold_blue,.33+.19*curl)-sky.b;
  streak = clamp(pigment*4.3,0.,1.)*wings;
  float shine = smoothstep(-.24,.23,n+.09*sin(drift));
  float air = smoothstep(70.,221.,p.y)*(1.-smoothstep(452.,625.,p.y));
  haze = air*smoothstep(-.19,.30,n+.14*streak);
  vec3 purple = mix(vec3(.37,.13,.55),vec3(.66,.17,.76),smoothstep(5.,357.,x));
  vec3 col = mix(sky,purple,streak*(.40+.49*shine));
  col += vec3(.12,.058,.17)*haze;
  col += vec3(.076,.045,.105)*streak*smoothstep(.08,.32,curl);
  return col;
}

// The open hand low on the left of the painting throws a shadow on each
// side of the light. Its original sleeve continues past the image edge.
float cast_hand(vec2 p, vec2 heel, float angle, float size, float close) {
  vec2 q = turn((p-heel)/size,-angle);
  q += vec2(172.,594.);
  float tip = 1.-smoothstep(526.,584.,q.y);
  q.x += 5.*tip*close;
  q.y -= 4.*tip*close;
  float crop = smoothstep(501.,520.,q.y)*(1.-smoothstep(244.,257.,q.x));
  crop *= smoothstep(67.,168.,q.x);
  crop *= 1.-smoothstep(681.,705.,q.y+.563*q.x);
  if (crop <= 0.) return 0.;
  // Use the filtered portrait for the penumbra. Keep the original crisp
  // fingertips for the painted crowd below, never magnify them into the sky.
  vec3 soft = textureLod(sky_ink,q/SIZE,.92).rgb;
  float palm = smoothstep(.012,.22,soft.b-soft.r)*smoothstep(.02,.25,soft.g-.47*soft.r);
  return palm*crop;
}

// The pulling hands cover the wrist in the original. The narrow section
// above their fingertips supplies the ink exposed as they slide back.
vec3 open_wrist(vec2 q, vec3 paper, out float edge) {
  float d = max(q.y-347.,0.);
  float left = 422.+22.*(1.-exp(-d*.040))-.00049*d*d;
  float right = 535.-8.*(1.-exp(-d*.04))+.124*d;
  float x = (q.x-left)/(right-left);
  float u = clamp(x+.032*sin(.021*d)*sin(PI*x),0.,1.);
  vec3 ink = sample_art(vec2(422.+113.*u,347.));
  float depth = smoothstep(377.,527.+42.*freedom,q.y);
  ink = mix(ink,sample_art(vec2(510.,537.)),depth);
  edge = 1.-smoothstep(.482,.505,abs(x-.5));
  return mix(paper,ink,edge);
}

void fragment() {
  vec2 p = UV*SIZE;
  float t = cycle*10.;
  float a = TAU*cycle;
  float hold = 1.-freedom;
  float dawn = smoothstep(.08,1.,freedom);

  // Preserve the timing of the ghost hands. Only the painted fingers
  // take their grip directly from the fast contact cues.
  float first = phrase(t,vec4(2.13,2.65,2.83,3.74));
  float next = phrase(t,vec4(4.28,4.82,5.02,5.96));
  float grasp_l = phrase(t,vec4(1.48,2.33,2.85,3.63))+phrase(t,vec4(5.42,6.2,6.97,7.95));
  float grasp_r = phrase(t,vec4(3.3,4.33,5.02,5.68))+phrase(t,vec4(5.85,6.5,7.,7.83));
  vec2 grip = vec2(grasp_l,grasp_r)*(1.-smoothstep(vec2(.30,.04),vec2(1.,.82),vec2(freedom)));
  if (wandering) {
    grip = mix(grip,pressure.xy*hold,.19);
  }

  // A slow vertical breath and a small, delayed recovery. The pull is
  // shared between both sides, so changing hands cannot twist the image.
  float try_up = .5-.5*cos(2.*a);
  float pull = hold*(.67*phrase(t,vec4(1.71,2.81,2.88,3.89))
                    +.79*phrase(t,vec4(3.93,4.99,5.08,6.09))
                    +phrase(t,vec4(6.12,6.99,7.08,8.22)));
  float settle = phrase(t,vec4(2.91,3.91,3.99,4.88)) + phrase(t,vec4(5.09,6.01,6.1,6.93))
               + phrase(t,vec4(7.27,8.35,8.46,9.75));
  float rise = mix(46.,9.,freedom)+12.*pull-2.8*settle*hold-mix(18.,3.,freedom)*try_up;
  float tilt = .007*sin(a)*(1.-release);
  vec2 travel = vec2(1.7*sin(a-.35),rise);
  travel = mix(travel,vec2(0.,-16.),release);
  float center = 1.-smoothstep(120.,405.,abs(p.x-482.));
  float pin = 1.-smoothstep(425.,735.,p.y);
  vec2 pivot = vec2(483.,358.);
  vec2 q = pivot+turn(p-pivot-travel*center*pin,-tilt*center*pin);
  q.y = max(q.y,7.);
  vec3 base = sample_art(q);

  // A separate inverse map moves the original violet hands across the
  // wrist. At the bottom it rejoins the unmodified painting.
  float right = mix(step(491.,q.x),smoothstep(403.,584.,q.x),smoothstep(499.,572.,q.y));
  float side = 2.*right-1.;
  float lock = mix(grip.x,grip.y,right);
  float slack = mix(smoothstep(.20,.97,freedom),smoothstep(.01,.78,freedom),right);
  float near = 1.-smoothstep(85.,280.,abs(q.x-491.));
  float anchor = 1.-smoothstep(500.,643.,q.y);
  vec2 near_shift = vec2(side*(17.*slack-4.*lock+43.*release),28.*slack-17.*lock+48.*release);
  vec2 far_shift = vec2(side*(22.*freedom-4.*pull),27.*freedom-9.*pull+3.*sin(2.*a+q.x*.012));
  vec2 shift = mix(far_shift,near_shift,near)*anchor;
  shift.x *= smoothstep(0.,105.,min(p.x,SIZE.x-p.x));
  vec2 h = q-shift*mix(smoothstep(346.,446.,q.y),1.,near);
  vec3 crowd = sample_art(h);
  float center_wrist = smoothstep(366.,399.,h.x)*(1.-smoothstep(648.,684.,h.x));
  vec3 paper = sample_art(vec2(392.,clamp(q.y,340.,462.)));
  vec3 gap = mix(crowd,paper,center_wrist);
  float under = smoothstep(345.,354.,q.y);
  float wrist;
  base = mix(base,open_wrist(q,gap,wrist),under);
  float mask = violet(crowd)*smoothstep(356.,359.,h.y);
  mask *= mix(smoothstep(-1.,3.,side*(h.x-491.)),1.,smoothstep(526.,610.,h.y));
  mask = max(mask,smoothstep(623.,714.,h.y));

  // Negative space between the two large shadows opens with each stage.
  float l = (.50+.10*sin(2.*a+.35)+.32*grasp_l+.17*first+.23*next)*pow(hold,.72);
  float r = (.48+.14*cos(3.*a)+.48*grasp_r)*hold;
  if (wandering) {
    l *= .29+.85*pressure.z;
    r *= .29+.85*pressure.w;
  }
  vec2 left = vec2(-128.+204.*l,492.-54.*l+16.*sin(2.*a));
  vec2 right_heel = vec2(-142.+225.*r,249.+72.*r+18.*cos(a));
  float west = cast_hand(p,left,-.06+.23*l,3.22,l);
  float east = cast_hand(vec2(SIZE.x-p.x,p.y),right_heel,.76-.16*r,2.72,r);
  float shade = max(west,east*.88)*smoothstep(.0,.45,hold);
  shade *= smoothstep(124.,273.,abs(p.x-500.));

  float gold = smoothstep(.01,.18,base.r-base.b);
  float ink = 1.-smoothstep(.08,.19,max(base.r,base.b));
  float body = max(max(gold,ink),under*wrist);

  // Backlight the wrist from the horizon, leaving the gold outline dark
  // against the lavender sky. Carry the original painted slashes into dawn.
  float height = smoothstep(44.,674.,p.y);
  float streak;
  float haze;
  vec3 violet_sky = breathing_sky(p,a,streak,haze);
  float air = smoothstep(54.,127.,abs(p.x-500.))*(1.-smoothstep(502.,623.,p.y));
  base = mix(base,violet_sky,(1.-body)*air);
  vec2 distance_to_sun = (p-vec2(490.+10.*sin(a),536.))/vec2(408.,325.);
  float sun = exp(-dot(distance_to_sun,distance_to_sun));
  vec3 sky = mix(vec3(.33,.25,.42),vec3(.72,.51,.54),height);
  sky = mix(sky,vec3(.98,.76,.46),sun*(.73+.08*try_up));
  sky = mix(sky,vec3(1.,.82,.70),(.26+.28*height)*streak*air);
  vec3 lit = mix(base,sky,dawn*(1.-body));
  lit += vec3(.048,.036,.02)*dawn*sun*(1.-body);
  lit += (vec3(1.,.93,.56)-lit)*(.23*dawn+.34*release)*gold*smoothstep(.21,.76,base.g);
  vec3 umbra = mix(lit*.48,sample_art(vec2(273.,660.))*.72,.5);
  lit = mix(lit,umbra,shade*(.12+.23*hold)*(1.-body)*(1.-.48*haze));
  lit += vec3(.037,.019,.053)*haze*air*hold*(1.-body);

  float value = dot(crowd,vec3(.299,.587,.114));
  vec3 warm = mix(vec3(.20,.15,.23),vec3(.94,.80,.78),smoothstep(.02,.78,value));
  warm += vec3(.24,.16,.08)*sun*smoothstep(.1,.52,value);
  vec3 sleeves = mix(crowd,warm,.79*dawn);
  COLOR = vec4(mix(lit,sleeves,mask),1.)*tint;
}
