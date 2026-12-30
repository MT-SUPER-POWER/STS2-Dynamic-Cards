shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/wound/cut.gdshaderinc"

varying vec4 tint;
const vec2 SIZE = vec2(250., 190.);
const vec2 ORIGIN = vec2(125., 168.);

void vertex() {
  tint = COLOR;
}

// Each painted drop stretches from its own neck. A bead briefly clings to
// the lower lip, breaks free, accelerates and disappears inside the portrait.
vec3 bead(vec3 paint, vec2 p, float cycle, float radius) {
  float release = clamp((cycle - .72) / .22, 0., 1.);
  if (cycle < .51 || cycle >= .95) {
    return paint;
  }
  float size = radius * smoothstep(.51, .74, cycle) * (1. - smoothstep(.88, .95, cycle));
  p.y -= size + 34. * release * release;
  p.x += motion.z * release * .65;
  float stretch = 1. + .84 * sin(release * PI);
  p *= vec2(sqrt(stretch), 1. / stretch);
  float edge = length(p) - size;
  vec3 color = mix(RED, GOLD, 1. - smoothstep(-max(.01, size), 0., edge));
  color += vec3(1., .92, .45) * (1. - smoothstep(.12, .88, length(p + size * .28)));
  return mix(paint, color, (1. - smoothstep(-.48, .48, edge)) * smoothstep(.0, .6, size));
}

// The tips keep their volume. Stretch the thin neck first and let each
// bulb swing as a mass, with a faster rebound on the smaller one.
vec2 fall(float t, float cycle, float large, float stage, float beat) {
  float refill = smoothstep(.03,.67,cycle) * (1. - smoothstep(.77,.89,cycle));
  float draw = max(0.,motion.y-.103-large*.027);
  float jerk = max(0.,contact.y-.017*(1.-large));
  float after = sin(draw * (24. - 5.*large)) * exp(-draw*6.);
  float shake = sin(jerk*(39.-11.*large)) * exp(-jerk*8.);
  float pull = 1.-smoothstep(.0,.35,draw);
  float wave = sin(t*(3.14-.98*large)+large*2.);
  float shift = (.59+.41*large)*motion.z + 2.4*wave + 9.*shake - 9.*after;
  float weight = -5.6 + 9.5*stage + 6.6*refill + 2.3*wave;
  weight += 4.*beat + motion.w + 4.7*shake + 4.9*after;
  float stretch = mix(weight,-17.,pull) * mix(.58,1.,large);
  return vec2(shift,stretch);
}

// Fine splits follow the grain of the painting. The impulse moves along
// their length instead of tinting the whole image on a damage event.
float vein(vec2 p, vec2 start, vec2 end, float kink, float radius) {
  vec2 axis = end-start;
  float u = dot(p-start,axis) / dot(axis,axis);
  float t = clamp(u,.0,1.);
  float v = dot(p-start,normalize(vec2(-axis.y,axis.x)));
  float bend = 3.*t - 7.*max(.0,t-.23) + 12.*max(.0,t-.45)
    - 13.*max(.0,t-.56) + 7.*max(.0,t-.78);
  float line = abs(v - bend*kink);
  return (1.-smoothstep(.0,radius*(1.-t)+.6,line))*smoothstep(-.02,.06,u)*(1.-smoothstep(.56,1.,u));
}

vec3 grain(vec3 paint, vec2 p, float d, float stage, float beat, float hit) {
  float sign_y = sign(d);
  vec2 q = sign_y * vec2(-p.x,p.y+79.);
  float f = vein(q,vec2(22.,3.),vec2(94.,49.),6.,3.8);
  f += vein(q,vec2(52.,26.),vec2(126.,32.),5.,1.74);
  f += vein(q,vec2(34.,-5.),vec2(138.,-19.),-6.,3.1);
  f += vein(q,vec2(-32.,30.),vec2(-87.,107.),7.,2.53);
  f += vein(q,vec2(-55.,63.),vec2(-104.,69.),4.,1.72);
  f += vein(q,vec2(-16.,31.),vec2(-62.,110.),-7.,1.89);
  float y = abs(d);
  float strength = smoothstep(7.,25.,y)*(1.-smoothstep(76.,99.,y));
  float flare = window_at(contact.y-y*.00135,-.04,.068,.26) * (1.-contact.z);
  float brush = (.5+.5*sin(y*.24+p.x*.052+1.8*motion.x));
  float shade = (.13+.33*stage+.21*beat)*strength;
  vec3 background = paint*(1.-shade*(.17+.32*f+.42*brush));
  background += RED * f * strength * (.045 + .18*stage + .11*beat + .81*flare);
  background += vec3(.38,.006,.058)*(1.-smoothstep(.0,38.,y))*(.36+beat+.41*hit);
  return background;
}

void fragment() {
  vec2 p = UV * SIZE - ORIGIN;
  float d = distance_to_cut(p);
  float stage = pulse.x;
  float hit = impact()*.59 + shock(p.x)*.71;
  float beat = pulse.y * (.46 + stage * .54);
  float slit = 1. - smoothstep(78., 111., abs(p.x));
  // The painted black centre sits just above the two gold necks.
  float axis = d + 4.8 * (1. - smoothstep(28., 79., abs(p.x)));
  float gap = (stage * 7.6 + beat * 1.45 + hit * 4.6) * slit * (1. - pulse.w);
  float travel = clamp(axis, -gap, gap) * (1. - smoothstep(60., 91., abs(d)));
  // On exhaust the pigment travels back to the cut before it seals.
  // Remap along gravity, keeping the thin end of each neck pinned.
  float retract = smoothstep(.0,.64,pulse.w);
  float reach_back = max(0.,axis) / (1. - .968*retract);
  vec2 q = p - vec2(0.,travel);
  q.y += min(94.,reach_back - max(0.,axis));

  float t = motion.x + contact.w;
  vec2 cycle = fract(t * vec2(.238, .187) + vec2(.31, 0.));
  vec2 heavy = fall(t,cycle.x,1.,stage,beat);
  vec2 light = fall(t,cycle.y,0.,stage,beat);
  float left = 1.-smoothstep(-7.,3.,p.x-.5*(heavy.x+light.x));
  float neck = mix(-69., -87., left);
  float below = max(0., q.y - neck);
  float drops = (1.-smoothstep(27.,59.,abs(p.x))) * (1.-smoothstep(81.,103.,below));
  vec2 pull = mix(light,heavy,left);
  float full = mix(22.,42.,left);
  float tip = smoothstep(.0,full+pull.y,below);
  float swell = 1. + drops*tip*(.14 + .19*stage + .09*beat);
  q.y -= drops*tip*pull.y;
  q.x = (q.x - drops*tip*pull.x) / swell;
  vec3 paint = texture(TEXTURE, clamp((q + ORIGIN) / SIZE, .001, .999)).rgb;
  float split = 1. - smoothstep(-.44, .44, abs(axis) - gap);
  paint = mix(paint, vec3(.016, .001, .005), split * smoothstep(.0, .6, gap));
  float red = smoothstep(.63,.96,paint.r);
  float background = smoothstep(.02,.21,paint.r)*(1.-smoothstep(.62,.78,paint.r));
  paint = mix(paint,grain(paint,p,d,stage,beat,hit),background);
  float warmth = exp(-length((q-vec2(-13.,-50.))*vec2(.067,.06)));
  warmth += .72*exp(-length((q-vec2(12.,-53.))*vec2(.078,.07)));
  paint += vec3(.59,.076,.008)*warmth*(.43+.47*beat+.51*hit);
  float gleam = 1. - smoothstep(.0, .12, abs(fract(q.y * .022 - t * .46 + .23 * left) - .5));
  paint += red * (.17 + .7 * paint.g) * gleam * vec3(.66, .46, .14);
  paint *= 1. + (.1 * beat + .025 * sin(t * 2.)) * (1. - red);
  float lip = abs(d - gap - 1.);
  paint += (RED * (.28 * beat + .9 * hit) + GOLD * hit * exp(-lip)) * exp(-lip * .21) * slit;
  paint += RED * hit * .25 * exp(-abs(d) * .045);

  if (abs(p.x) < 42. && p.y > -70. && motion.y > .6 && pulse.w == 0.) {
    vec2 large = vec2(-15.*swell,-28.4+gap) + heavy;
    vec2 small = vec2(12.*swell,-41.+gap) + light;
    paint = bead(paint, p - large, cycle.x, 2.14 + stage * 1.25);
    paint = bead(paint, p - small, cycle.y, 1.77 + stage * .85);
  }

  // Sample undamaged colour on either side to close over both painted drops.
  float intact = (1. - smoothstep(-.04, .025, motion.y - (p.x + 174.) * .00048)) * (1. - step(.5, pulse.x));
  float join = pulse.w - .26*(1.-abs(p.x)/125.);
  float healed = smoothstep(.22,.68,join);
  if (pulse.w + intact > .0) {
    float bottom = 19. + 52. * (1. - smoothstep(25., 54., abs(p.x)));
    float y = -79.5 + .578 * p.x;
    vec3 upper = texture(TEXTURE, vec2(UV.x, max(.002, (y + 144.) / 190.))).rgb;
    vec3 lower = texture(TEXTURE, vec2(UV.x, min(.998, (y + 168. + bottom) / 190.))).rgb;
    vec3 skin = mix(upper, lower, smoothstep(-24., bottom, d));
    float line = d + .7 * sin(p.x * .18) + .26 * sin(p.x * .63);
    skin = mix(skin, vec3(.175, .018, .057), healed * (1. - smoothstep(.3, 1.65, abs(line))) * slit);
    skin += vec3(.21, .07, .043) * healed * exp(-abs(line - 1.6) * 1.7) * slit;
    float area = smoothstep(-24., -14., d) * (1. - smoothstep(bottom - 7., bottom, d));
    vec3 closed = mix(texture(TEXTURE, UV).rgb, skin, area);
    float cleared = smoothstep(.0,.13,retract) * smoothstep(bottom-5.,bottom+9.,reach_back);
    paint = mix(paint,closed,max(cleared,max(healed,intact)));
    // The two last highlights race back from the rails and meet once.
    float fuse = abs(p.x) - 125.*(1.-smoothstep(.31,.81,pulse.w));
    float spark = window_at(pulse.w,.31,.66,.94);
    vec2 spot = vec2(fuse,d);
    float streak = exp(-length(spot / vec2(26.,2.2)));
    float flare = exp(-length(spot / vec2(3.4,9.)));
    paint += spark * ((streak + .43*flare) * HOT + RED * exp(-length(spot)*.081));
  }
  COLOR = vec4(paint + blade(p, d), 1.) * tint;
}
