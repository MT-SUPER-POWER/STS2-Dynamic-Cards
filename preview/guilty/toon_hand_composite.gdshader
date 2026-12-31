shader_type canvas_item;
render_mode unshaded;

// Composites the orthographic 3D toon-hand SubViewport at exact 1:1 alignment
// onto the card, adding:
//   - crisp contact shadow beneath fingers on the card surface
//   - subtle smooth outer-edge wrist dissolve (no hard cylinder stump!)
//   - clean screen-space silhouette polish & neighbor-card clearance
uniform float freedom : hint_range(0., 1.) = 0.;
uniform vec4 left_card;
uniform vec4 right_card;
uniform vec4 hand_alpha; // per-hand optional global tinting (unused: baked via node visibility)

const vec2 FIELD = vec2(500., 620.);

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

void fragment() {
  vec2 p = (UV - .5) * FIELD;
  float dawn = smoothstep(.08, 1., freedom);
  float d = rounded_box(p, vec2(145., 205.), 30.);

  // Sample hand texture & slightly offset shadow (cast onto the card face only).
  vec4 fg = texture(TEXTURE, UV);
  vec2 sh_uv = UV - vec2(4.0, 5.0) / FIELD;
  float sh_a = texture(TEXTURE, sh_uv).a;
  float inside_card = 1.0 - smoothstep(-3., 3., d);
  float sh_mask = sh_a * (1.0 - fg.a) * inside_card * mix(0.46, 0.24, dawn);

  // Dissolve hands cleanly past the outer bezel edge so wrists blend into the mist.
  float side_fade = 1.0 - smoothstep(166., 208., abs(p.x));
  float bot_fade = 1.0 - smoothstep(190., 232., p.y);
  float fade = side_fade * bot_fade;

  // Gentle warm-edged translucency on the final releasing hand at 1 fight.
  float fg_a = fg.a * fade * mix(1.0, 0.88, dawn);

  // Add subtle dark-indigo contact shadow behind the hand silhouette.
  vec3 sh_col = mix(vec3(0.06, 0.025, 0.12), vec3(0.22, 0.14, 0.24), dawn);
  float out_a = fg_a + sh_mask * (1.0 - fg_a);
  vec3 out_rgb = (fg.rgb * fg_a + sh_col * sh_mask * (1.0 - fg_a)) / max(0.0001, out_a);

  // Tight neighbor-card clearance when resting in a 5/10-card hand fan.
  if (d > -2.) {
    float mask = min(clearance(p, left_card), clearance(p, right_card));
    out_a *= mix(1., mask, smoothstep(-2., 6., d));
  }
  if (out_a < 0.005) discard;
  COLOR = vec4(out_rgb, out_a);
}
