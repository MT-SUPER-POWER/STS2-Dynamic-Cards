shader_type canvas_item;
render_mode unshaded;

// Sleek pure-2D Guilty card frame overlay:
// 1. Painterly Ascender's Bane-style faceted purple wrap streams (replacing stiff commas!)
// 2. Compact organic hard-edged dark-indigo ink drapery (bottom edge only, never bulky)
// 3. Progressive top dawn light beam + champagne-gold bevel + gold dust motes
//    (STRICTLY ZERO at freedom=0 / 5 combats remaining; smoothly feathered inside FIELD!)
uniform sampler2D cloud : repeat_enable, filter_linear;
uniform float cycle;
uniform float freedom : hint_range(0., 1.) = 0.;
uniform float nestled = 0.;
uniform vec4 left_card;
uniform vec4 right_card;

const vec2 FIELD = vec2(500., 620.);

// Triangular faceted noise from Ascender's Bane cloud.gdshaderinc.
float facets(vec2 p) {
  p.x += p.y * .46;
  vec2 cell = floor(p);
  vec2 f = fract(p);
  vec2 corner = f.x > f.y ? vec2(1., 0.) : vec2(0., 1.);
  float a = textureLod(cloud, cell * .093, 0.).r;
  float b = textureLod(cloud, (cell + corner) * .093, 0.).r;
  float c = textureLod(cloud, (cell + 1.) * .093, 0.).r;
  return (a - .5) + (b - a) * max(f.x, f.y) + (c - b) * min(f.x, f.y);
}

vec4 over(vec4 back, vec4 front) {
  float a = front.a + back.a * (1. - front.a);
  return vec4(mix(back.rgb, front.rgb, front.a / max(.0001, a)), a);
}

float rounded_box(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + r;
  return length(max(q, vec2(0.))) + min(max(q.x, q.y), 0.) - r;
}

float clearance(vec2 p, vec4 xform) {
  if (dot(xform.zw, xform.zw) < .001) return 1.;
  vec2 q = xform.xy + xform.zw*p.x + vec2(-xform.w, xform.z)*p.y;
  vec2 b = abs(q) - vec2(124., 184.);
  float edge = length(max(b, vec2(0.))) + min(max(b.x, b.y), 0.) - 28.;
  float cost = length(q - vec2(-126., -172.)) - 44.;
  return smoothstep(.0, 8., min(edge, cost));
}

float hash21(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

// Painterly Ascender's Bane-style faceted purple wrap ribbon flowing along the card rim.
// Crisp angular leading edge + wispy drifting tail — organic and stylish, zero stiff commas!
vec4 wrap_stream(
  vec2 p, float d, float side, float seed, float speed,
  float thickness, float presence, float dawn, float a
) {
  if (presence <= .01) return vec4(0.);
  // Sample along card perimeter flow coordinates so the ribbon wraps smoothly up both sides.
  float drift = p.y - cycle * 310. * speed;
  float s_wave = sin(p.y * .022 + seed + a) * 10. + sin(p.y * .048 - seed * 1.7 + a * 2.) * 5.5;
  vec2 uv = vec2((p.x + s_wave) / 36. + seed, drift / 64.);
  float f1 = facets(uv);
  float f2 = facets(uv * 2.1 + vec2(f1 * 1.2, -.4));
  float n = .64 * f1 + .38 * f2;

  // Center distance wraps along the outer bevel (d ~ 4..26) with gentle side swing.
  float target_d = 6. + 13. * (.5 + .5 * sin(p.y * .018 + seed * 2. + a)) + 14. * n;
  float band = 1. - smoothstep(0., thickness * (0.7 + 0.65 * (0.5 + n)), abs(d - target_d));
  // Soft inner wisp + crisp bright leading edge matching guilty.png's angular violet hue.
  float crest = 1. - smoothstep(0., 3.2 + 2.5 * max(0., n), abs(d - target_d - 3. * f1));
  float breakup = smoothstep(-.16, .28, n + .22 * sin(p.y * .031 + seed + a * 2.));

  // Focus stream on its side + gentle wrap around lower corners.
  float side_mask = smoothstep(-25., 55., p.x * side);
  float v_mask = smoothstep(-212., -125., p.y) * (1. - smoothstep(195., 235., p.y));
  // Keep top-center clear for the banner & dawn beam.
  float top_clear = 1. - (1. - smoothstep(55., 118., abs(p.x))) * smoothstep(-145., -205., p.y);

  float alpha = (band * .86 + crest * .46) * breakup * side_mask * v_mask * top_clear * presence;
  // Slightly soften on upper side as dawn breaks.
  alpha *= mix(1.0, .62, dawn);
  if (alpha < .01) return vec4(0.);

  float light = clamp(.28 + .64 * n + .36 * crest + .20 * f2, 0., 1.);
  vec3 deep = mix(vec3(.18, .06, .34), vec3(.44, .30, .44), dawn);
  vec3 mid  = mix(vec3(.48, .16, .66), vec3(.68, .48, .62), dawn);
  vec3 hi   = mix(vec3(.82, .40, .95), vec3(.95, .78, .68), dawn);
  vec3 col = mix(deep, mid, smoothstep(.18, .55, light));
  col = mix(col, hi, smoothstep(.58, .88, light));
  return vec4(col, min(.92, alpha));
}

// Organic hard-edged dark-indigo drapery along the bottom rim (sleek, never bulky).
vec4 bottom_ink(vec2 p, float d, float remaining_norm, float dawn, float a) {
  if (p.y < 120. || remaining_norm <= .02) return vec4(0.);
  float edge_x = abs(p.x) / 145.;
  float corner_lift = smoothstep(.62, 1.06, edge_x) * 58.;
  float fold = 6.5 * sin(p.x * .031 + .4 + a * .4) + 5.0 * sin(p.x * .057 - 1.3 - a * .6);
  float spike = 10.0 * pow(max(0., sin(p.x * .048 + .7) * cos(p.x * .027 - .4)), 2.0);
  float depth_limit = mix(4., 18., remaining_norm) + (spike + max(0., fold) * .6) * remaining_norm;
  float bottom_mask = smoothstep(190. - corner_lift * remaining_norm - fold, 206. - corner_lift * .35, p.y);
  float outer_cut = 1. - smoothstep(depth_limit - 1.5, depth_limit + 1.0, d);
  float center_dip = smoothstep(184., 200., p.y + corner_lift * .82 - fold * .55);
  float side_hug = smoothstep(128., 146., abs(p.x)) * (1. - smoothstep(18., 42., d));
  float ink_a = max(bottom_mask * center_dip, side_hug) * outer_cut;
  ink_a *= smoothstep(122., 154., p.y) * smoothstep(.0, .28, remaining_norm);
  if (ink_a < .01) return vec4(0.);

  float crest = (1. - smoothstep(1.5, 5.5, abs(d - depth_limit * .42))) * smoothstep(-.2, .3, sin(p.x * .037 + 1.1));
  float bevel_shadow = smoothstep(0., 8., d);
  vec3 base = mix(vec3(.11, .055, .205), vec3(.28, .20, .30), dawn);
  vec3 ridge = mix(vec3(.28, .14, .44), vec3(.48, .35, .44), dawn);
  vec3 col = mix(base, ridge, crest * (1. - .35 * bevel_shadow));
  return vec4(col, ink_a * mix(.92, .45, dawn));
}

// Broad soft secondary faceted veil behind the wrap streams (very thin, Ascender's Bane feel).
vec4 back_veil(vec2 p, float d, float hold, float dawn, float a) {
  float band = 1. - smoothstep(-6., 48., abs(d - 16.));
  if (band < .01) return vec4(0.);
  vec2 flow = vec2(p.x / 66. + sin(a + p.y * .018) * .3, p.y / 54. + cycle * 1.0);
  float f1 = facets(flow);
  float f2 = facets(flow * 2.0 + vec2(f1, -.3));
  float n = .65 * f1 + .35 * f2;
  float outer = 1. - smoothstep(14., 52., d - 20. * n);
  float inner = smoothstep(-8., 4., d);
  float side_bias = clamp(smoothstep(48., 118., abs(p.x)) + smoothstep(125., 190., p.y), 0., 1.);
  float alpha = smoothstep(-.05, .36, n) * outer * inner * band * side_bias * mix(.44, .16, dawn) * (.45 + .55 * hold);
  vec3 deep = mix(vec3(.18, .08, .34), vec3(.48, .36, .46), dawn);
  vec3 hi = mix(vec3(.56, .26, .78), vec3(.84, .68, .62), dawn);
  return vec4(mix(deep, hi, smoothstep(-.08, .38, n)), alpha);
}

// Progressive warm dawn light beam descending from top-center + top bevel glint + motes.
// Strictly ZERO when dawn == 0 (5 combats remaining). Feathers cleanly inside FIELD.
vec3 dawn_overlay(vec2 p, float d, float dawn, float a) {
  if (dawn <= .005) return vec3(0.);
  vec3 add = vec3(0.);

  float rx = p.x - (-10. + p.y * -.17 + 4. * sin(a));
  float spread = 44. + (p.y + 240.) * .21 + dawn * 48.;
  float shaft_main = 1. - smoothstep(spread - 12., spread + 22., abs(rx));
  float shaft_l = 1. - smoothstep(9., 17., abs(rx + spread * .68));
  float shaft_r = 1. - smoothstep(10., 18., abs(rx - spread * .62));
  float top_fade = smoothstep(-302., -220., p.y);
  float bot_fade = 1. - smoothstep(-125., 145., p.y);
  float side_fade = 1. - smoothstep(110., 225., abs(p.x));
  float ray = (shaft_main * .22 + shaft_l * .32 + shaft_r * .24) * top_fade * bot_fade * side_fade;
  float halo = exp(-dot((p - vec2(0., -188.)) / vec2(128., 92.), (p - vec2(0., -188.)) / vec2(128., 92.))) * .22 * top_fade;
  vec3 ray_col = mix(vec3(.88, .71, .72), vec3(1.0, .86, .58), smoothstep(.1, 1., dawn));
  add += ray_col * (ray + halo) * dawn * dawn;

  // Crisp champagne-gold rim glint along the top rounded bezel.
  float rim = exp(-abs(d) * .56);
  float top_arc = smoothstep(-124., -196., p.y);
  float top_center = 1. - smoothstep(45., 155., abs(p.x));
  add += vec3(1.0, .84, .54) * rim * top_arc * (.35 + .65 * top_center) * dawn * .96;

  // 14 crisp golden diamond dust motes rising gently inside the beam.
  if (dawn > .15 && p.y < 10. && p.y > -285. && abs(p.x) < 120.) {
    float mote_vis = smoothstep(.15, .85, dawn);
    for (int i = 0; i < 14; i++) {
      float fi = float(i);
      float s1 = hash21(vec2(fi, 1.7));
      float s2 = hash21(vec2(fi, 9.3));
      float life = fract(cycle * (1. + floor(s2 * 2.)) + s1);
      float mx = (s1 - .5) * 150. + sin(a * 2. + fi * 1.9) * 8.;
      float my = mix(-20., -265., life);
      float dist = abs(p.x - mx) + abs(p.y - my);
      float sz = mix(1.8, 3.2, hash21(vec2(fi, 4.1)));
      float twinkle = .45 + .55 * sin(PI * life);
      float dot_a = (1. - smoothstep(sz * .4, sz * 1.3, dist)) * twinkle * mote_vis;
      add += vec3(1.0, .92, .68) * dot_a * .85;
    }
  }
  return add;
}

void fragment() {
  vec2 p = (UV - .5) * FIELD;
  float a = cycle * TAU;
  float hold = 1. - freedom;
  float dawn = smoothstep(.08, 1., freedom);
  float remaining = 5. - 4. * freedom;
  float d = rounded_box(p, vec2(145., 205.), 30.);

  vec4 result = vec4(0.);

  // 1. Soft faceted background veil hugging the bevels.
  result = over(result, back_veil(p, d, hold, dawn, a));

  // 2. Compact hard-edged dark-indigo ink drapery (sleek bottom edge only).
  result = over(result, bottom_ink(p, d, hold, dawn, a));

  // 3. Five flowing painterly faceted purple wrap streams (peel off 5 -> 1 combats).
  float s0 = smoothstep(.1, .9, remaining) * mix(.45, 1., hold); // Lower-left remnant at 1 fight
  float s1 = smoothstep(1.15, 1.95, remaining);                  // Right sweep
  float s2 = smoothstep(2.15, 2.95, remaining);                  // Left upper wrap
  float s3 = smoothstep(3.15, 3.95, remaining);                  // Right secondary wisp
  float s4 = smoothstep(4.15, 4.95, remaining);                  // Left heavy coil

  result = over(result, wrap_stream(p, d, -1., 0.7, 1., 18.0, s0, dawn, a));
  result = over(result, wrap_stream(p, d,  1., 2.1, 1., 18.0, s1, dawn, a));
  result = over(result, wrap_stream(p, d, -1., 3.5, 2., 16.0, s2, dawn, a));
  result = over(result, wrap_stream(p, d,  1., 4.8, 2., 15.0, s3, dawn, a));
  result = over(result, wrap_stream(p, d, -1., 6.2, 1., 20.0, s4, dawn, a));

  // Protect the inner Chinese description box from stray ink/mist.
  float text_box = rounded_box(p - vec2(0., 115.), vec2(118., 54.), 8.);
  result.a *= smoothstep(-4., 10., text_box);

  // Tight neighbor clearance for 5-card / 10-card fans.
  if (d > -2.) {
    float mask = min(clearance(p, left_card), clearance(p, right_card));
    result.a *= mix(1., mask, smoothstep(-2., 6., d));
  }

  // 4. Composite progressive top dawn light beam & gold dust motes cleanly on top.
  vec3 beam = dawn_overlay(p, d, dawn, a);
  float beam_peak = max(beam.r, max(beam.g, beam.b));
  if (beam_peak > .001) {
    float beam_a = clamp(beam_peak, 0., .72);
    vec3 out_rgb = result.rgb * result.a + beam;
    float out_a = clamp(result.a + beam_a * (1. - result.a), 0., 1.);
    COLOR = vec4(out_rgb / max(.0001, out_a), out_a);
  } else {
    COLOR = result;
  }
}
