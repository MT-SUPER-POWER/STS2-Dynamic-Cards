shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled, fog_disabled;

// Crisp inverted-hull comic ink outline paired as next_pass on toon_hand.gdshader.
uniform float outline_width = 0.024;
uniform float freedom : hint_range(0., 1.) = 0.;
uniform float wrist_cut = 0.08;

void vertex() {
  float taper = smoothstep(wrist_cut, wrist_cut + 0.16, UV.x);
  VERTEX += normalize(NORMAL) * (outline_width * taper);
}

void fragment() {
  if (UV.x < wrist_cut) discard;
  float dawn = smoothstep(.08, 1., freedom);
  // Crisp deep-indigo comic ink at 5 fights -> warm sunlit plum-gold rim at 1 fight.
  vec3 ink_dark = mix(vec3(0.085, 0.038, 0.165), vec3(0.28, 0.18, 0.28), dawn);
  vec3 ink_warm = mix(ink_dark, vec3(0.84, 0.67, 0.50), smoothstep(0.45, 0.92, UV.x) * dawn * 0.62);
  ALBEDO = pow(max(ink_warm, vec3(0.0)), vec3(2.2));
}
