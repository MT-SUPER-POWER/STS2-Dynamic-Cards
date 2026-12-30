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

float reach_at(float t, float cycle, float stage, float beat) {
  float refill = smoothstep(.03, .54, cycle) * (1. - smoothstep(.75, .86, cycle));
  float length_scale = .67 + .32 * stage + .07 * sin(t * 2.9) + .16 * refill;
  return mix(.32, length_scale + .05 * beat, smoothstep(.075, .56, motion.y));
}

void fragment() {
  vec2 p = UV * SIZE - ORIGIN;
  float d = distance_to_cut(p);
  float stage = opening(p.x);
  float hit = impact();
  float beat = pulse.y * (.46 + stage * .54);
  float slit = 1. - smoothstep(78., 111., abs(p.x));
  // The painted black centre sits just above the two gold necks.
  float axis = d + 4.8 * (1. - smoothstep(28., 79., abs(p.x)));
  float gap = (stage * 7.6 + beat * 1.45 + hit * 4.6) * slit * (1. - pulse.w);
  float travel = clamp(axis, -gap, gap) * (1. - smoothstep(60., 91., abs(d)));
  vec2 q = p - vec2(0., travel);

  float t = motion.x;
  vec2 cycle = fract(t * vec2(.238, .187) + vec2(.31, 0.));
  vec2 lengths = vec2(reach_at(t + .69, cycle.x, stage, beat), reach_at(t, cycle.y, stage, beat));
  float left = 1. - smoothstep(-9., 5., p.x - motion.z * .73);
  float reach = mix(lengths.y, lengths.x, left);
  float neck = mix(-69., -87., left);
  float below = max(0., q.y - neck);
  float drops = 1. - smoothstep(23., 43., abs(p.x));
  float tip = smoothstep(0., mix(26., 49., left) * reach, below);
  float height = mix(28., 59., left);
  float remaining = 22. - neck - travel;
  // Anchor the background at the lower border as the bead falls.
  float stretch = min(below / reach, height) + max(0., below - height * reach)
    * (remaining - height) / max(1., remaining - height * reach);
  q.y += drops * (stretch - below - motion.w * tip);
  q.x -= drops * tip * (motion.z * mix(.53, 1., left) + 1.2 * sin(t * 2.4 + left));
  vec3 paint = texture(TEXTURE, clamp((q + ORIGIN) / SIZE, .001, .999)).rgb;
  float split = 1. - smoothstep(-.44, .44, abs(axis) - gap);
  paint = mix(paint, vec3(.016, .001, .005), split * smoothstep(.0, .6, gap));
  float red = smoothstep(.55, .96, paint.r);
  float gleam = 1. - smoothstep(.0, .12, abs(fract(q.y * .022 - t * .46 + .23 * left) - .5));
  paint += red * (.17 + .7 * paint.g) * gleam * vec3(.66, .46, .14);
  paint *= 1. + (.1 * beat + .025 * sin(t * 2.)) * (1. - red);
  float lip = abs(d - gap - 1.);
  paint += (RED * (.28 * beat + .9 * hit) + GOLD * hit * exp(-lip)) * exp(-lip * .21) * slit;
  paint += RED * hit * .25 * exp(-abs(d) * .045);

  if (abs(p.x) < 42. && p.y > -70. && motion.y > .6 && pulse.w == 0.) {
    vec2 large = vec2(-15. + motion.z + 1.2 * sin(t * 2.4 + 1.), -87. + (59. + motion.w) * lengths.x + gap);
    vec2 small = vec2(11. + motion.z * .53 + 1.2 * sin(t * 2.4), -69. + (28. + motion.w) * lengths.y + gap);
    paint = bead(paint, p - large, cycle.x, 1.75 + stage * .94);
    paint = bead(paint, p - small, cycle.y, 1.35 + stage * .73);
  }

  // Sample undamaged colour on either side to close over both painted drops.
  float intact = (1. - smoothstep(-.04, .025, motion.y - (p.x + 174.) * .00048)) * (1. - step(.5, pulse.x));
  float healed = smoothstep(.0, .72, pulse.w * 1.28 - .5 * (p.x + 125.) / 250.);
  if (healed + intact > .0) {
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
    paint = mix(paint, closed, max(healed, intact));
  }
  COLOR = vec4(paint + blade(p, d), 1.) * tint;
}
