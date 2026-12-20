shader_type canvas_item;
render_mode unshaded;

uniform sampler2D smoke : repeat_enable, filter_linear;
uniform float phase;
uniform float surge;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

float outline(vec2 p) {
  vec2 q = abs(p) - vec2(120., 181.);
  return length(max(q, vec2(0.))) + min(max(q.x, q.y), 0.) - 25.;
}

// Break the crown into pockets of hot gas. The base stays put while
// short ripples sweep up through each taller, slower fold.
float crown(vec2 p, float t, float dust) {
  float y = -p.y - 204.;
  float h = max(y, 0.);
  float wind = .246*sin(.044*p.x + 4.1*t - .096*h)
    + .113*sin(.107*p.x + 6.7*t - .133*h);
  float x = p.x + h*wind + 2.6*sin(.074*p.x + 1.7*t) + dust*6.;
  float group = .5 + .5*cos(.049*x + 1.2*sin(t*1.96) + .37*sin(x*.126 + t));
  float fold = .5 + .5*cos(.141*x + 1.03*sin(.063*x + t*2.6) - .036*h);
  float tip = .5 + .5*sin(.353*x + t*5.3 - .155*h + .62*cos(.129*x - .09*h + 4.*t));
  float energy = .066 + .28*group + .43*fold + .19*tip;
  energy += .097*sin(.092*x - t*5.83 + .17*h) + 1.27*dust;
  energy -= .235*(1. - smoothstep(0., 56., abs(p.x)));
  float fire = energy + .124*surge - h/(37. + 13.*surge);
  return fire - max(0., -y)*.15 - 1.65*smoothstep(108., 149., abs(p.x));
}

// Flames start at fixed hot spots. Each rising fold lags the movement below
// it, dividing into smaller tips as it loses heat.
float tongue(vec2 p, float root, float height, float span, float t) {
  float h = root - p.y;
  if (h < -46. || h > height*1.66) return -1.;
  float gust = .174*sin(t*1.29) + .14*sin(t*2.75 + 1.64);
  float size = height * (.86 + gust + .29*surge);
  float u = clamp(h / size, 0., 1.);
  float wave = t*3.4 - u*5.3;
  float curl = .42*sin(wave) + .24*sin(.6*t + wave*1.78);
  float width = span * (.99 + .4*surge + .15*cos(wave*1.37));
  float centre = 1.8 + width*(1.06*smoothstep(0., .82, u) + u*curl);
  float head = .84 + .145*surge + .15*sin(.66*wave);
  // Ease the heel back into the rail before the hot spot's lower limit.
  float heel = min(0., h) * (.35 + .65*smoothstep(18., 46., -h));
  float column = head - (head + .14)*u - length(vec2(p.x - centre, heel))/width;
  float wisp = width*(.13 + .71*u + .22*sin(wave*1.24));
  float fork = .42 + .18*sin(.83*t) + .11*surge - .7*u;
  fork -= length(vec2(p.x - centre - wisp, heel))/(.83*width);
  return max(column, fork) - max(0., -p.x - 1.)*.06 - .13*max(0., h - size);
}

float side_fire(vec2 p, float d, float t, float dust) {
  if (abs(p.x) < 121.) return -1.;
  float h = p.y + t*102.;
  float roll = .66*sin(.079*h + .93*sin(.042*h - t*1.18)) + .34*sin(.151*h - t*.91);
  float edge = .27 + .168*roll + .16*surge - abs(d - 2.1*roll - 1.7)/(13. + 5.*surge);
  vec2 flame = vec2(d - 4.1*dust, p.y);
  // The lip and central flame bracket the portrait ledge at y = 14.
  float low = tongue(flame, 187. + 6.*roll, 83., 14.2, t*1.88);
  float base = tongue(flame, 113. + 17.*sin(t*1.7), 48., 8., t*2.36 + 3.7) - .23*(1. + sin(t*2.63));
  float mid = tongue(flame, 11. + 5.*sin(t), 84., 14., t*2.51 + 1.8);
  float lip = tongue(flame, -57. + 15.*sin(t*2.2), 50., 7., t*1.96 + 4.1) - .19*(1. + cos(t*1.81));
  float high = tongue(flame, -120. - 8.*roll, 71., 10.6, t*2.1 + .44);
  float energy = max(max(low, base), max(mid, max(lip, high)));
  float fire = max(edge, energy) + dust - smoothstep(186., 213., abs(p.y));
  return mix(-1., fire, smoothstep(121., 135., abs(p.x)));
}

vec4 rim_fire(vec2 p, float d, float sway, float dust) {
  float x = abs(p.x);
  float t = phase;
  // Offset the two updrafts so the sides never move in lockstep.
  float side_t = mix(t*.92, t + 1.33, step(0., p.x));
  float flame = side_fire(p, d, side_t, dust);
  if (p.y < -174.) flame = max(flame, crown(p, t, dust));

  float elbow = smoothstep(112., 148., x) * smoothstep(142., 190., abs(p.y));
  float heat = .5 + .5*sin(.047*p.x + .031*p.y + 1.8*t + 1.24*sin(.079*p.y - t*2.37));
  float flicker = .5 + .5*sin(p.x*.105 - p.y*.085 + t*3.16 + 2.7*heat);
  // Leave a bed of embers along the lower edge, hottest at the corners.
  float coal = .12 + .25*heat + .15*flicker + .21*elbow + .08*surge + dust*.9;
  coal -= abs(d - 1.1 + .52*sin(p.x*.068 + p.y*.08 + t*2.) + 1.7*sway) / (9. + 4.*elbow + 3.*surge);
  if (p.y > 176.) {
    float y = 206. - p.y;
    float bed = .12 + .16*sin(.057*p.x + t*1.3) + .19*sin(.156*p.x - t*1.7 + .16*y);
    bed += .077*cos(.328*p.x + t*3.7) + .105*surge + dust;
    bed -= max(0., y)/(13. + 9.*surge) + max(0., -y)*.22;
    flame = max(flame, bed - 1.36*smoothstep(109., 136., x));
  }

  float ridge = max(coal, flame);
  float glow = exp(-.082*abs(d - 1.))*(.35 + .24*heat + .22*surge);
  glow += .135*exp(-abs(d - 2.)*.053)*elbow;
  glow += .24*smoothstep(-.32, .09, flame)*(1. - smoothstep(.1, .35, ridge));

  float body = smoothstep(.046, .115, ridge);
  float gold = smoothstep(.455, .505, ridge);
  float core = smoothstep(.75, .84, ridge);
  vec3 fire = mix(vec3(.72, .058, .017), vec3(.97, .155, .014), smoothstep(.005, .195, ridge));
  fire = mix(fire, vec3(1., .34, .018), smoothstep(.225, .32, ridge));
  fire = mix(fire, vec3(1., .64, .105), gold);
  fire = mix(fire, vec3(1., .94, .54), core);
  float opacity = max(glow, body*(.49 + .51*smoothstep(.025, .38, ridge)));
  fire += vec3(.075, .048, .022)*flicker + vec3(.088, .122, .05)*surge*body;
  opacity *= smoothstep(-20., -12., d)*(1. - smoothstep(49., 62., d));
  return vec4(fire, opacity);
}

// The small flames on the lower bevel keep their own palette and movement.
// They share the rising smoke with the rim, but do not inherit its height.
vec4 bevel_fire(vec2 p, float d, float bevel, float noise, float sway) {
  float lip = max(abs(p.x) - 139., p.y - 14. + 3.*surge);
  float pool = noise*1.26 - .26 + .13*surge - abs(lip + 11.*sway)/(30. + 17.*surge);
  float embers = pool - (1. - bevel)*.73;
  float line = exp(-abs(d + 2. + 5.*sway)*.38);
  float body = smoothstep(.17, .29, embers);
  vec3 fire = mix(vec3(.76, .043, .012), vec3(1., .29, .015), smoothstep(.27, .47, embers));
  fire = mix(fire, vec3(1., .56, .047), smoothstep(.52, .59, embers));
  fire = mix(fire, vec3(1., .88, .39), smoothstep(.81, .89, embers + .08*line));
  fire += vec3(.2, .21, .24)*line + vec3(.1, .17, .10)*surge;
  fire += vec3(.23, .29, .06)*bevel*(1. - body);
  float light = bevel*(.12 + .43*noise + .16*surge);
  return vec4(fire, max(smoothstep(.12, .51, embers)*bevel, light));
}

void fragment() {
  vec2 p = (UV - .5) * vec2(416., 544.);
  float d = outline(p);
  float x = abs(p.x);
  // Firelight reaches the bevel and the two lower portrait corners.
  // Leave the title, type plaque and rules outside its reach.
  float side = smoothstep(85., 136., x) * smoothstep(-147., -96., p.y);
  float foot = smoothstep(31., 108., x) * smoothstep(-53., 10., p.y);
  float bevel = max(side, foot) * (1. - smoothstep(15., 32., p.y)) * (1. - smoothstep(140., 157., x));
  if ((d < -22. && bevel <= 0.) || d > 64.) {
    discard;
  }
  // Two scales of rising smoke carry fine details across both layers.
  vec2 drift = vec2(p.x, p.y + phase * 89.);
  float sway = textureLod(smoke, drift / vec2(146., 217.), 2.).r - .5;
  drift.x += sway * 30. + sin(p.y * .08 + phase * 6.) * 3.;
  float broad = textureLod(smoke, drift / vec2(103., 232.) + vec2(0., phase * .19), 2.).r;
  float fine = textureLod(smoke, drift / vec2(56., 125.) - vec2(.12, phase * .11), 2.).r;
  float noise = broad * .73 + fine * .27;

  vec4 fire = vec4(0.);
  if (d > -20.) {
    float billow = textureLod(smoke, (drift + vec2(phase*7., phase*50.))/vec2(307., 542.), 0.).r - .46;
    float dust = (noise - .48)*.33 + .42*billow;
    fire = rim_fire(p, d, sway, dust);
  }
  if (bevel > 0.) {
    vec4 inner = bevel_fire(p, d, bevel, noise, sway);
    // Keep overlapping roots from adding up to a white seam.
    fire.rgb = mix(fire.rgb, inner.rgb, clamp(inner.a/max(fire.a, .001), 0., 1.));
    fire.a = max(fire.a, inner.a);
  }
  COLOR = fire * tint;
}
