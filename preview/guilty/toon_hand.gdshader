shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;

// True 2D comic cel-shading on sculpted hand.glb matching guilty.png's style.
// Keeps the fill pass opaque (zero finger/palm sorting bugs) while darkening
// the sleeve into the dark-indigo mist; smooth alpha dissolve & contact shadow
// are applied in toon_hand_composite.gdshader.
uniform float freedom : hint_range(0., 1.) = 0.;
uniform float hand_side = -1.0; // -1 left, +1 right
uniform float wrist_cut = 0.08;

void fragment() {
  if (UV.x < wrist_cut) discard;

  float dawn = smoothstep(.08, 1., freedom);
  vec3 n = normalize(NORMAL);
  vec3 v = normalize(VIEW);

  // Key light angled from upper-center of the card (mirrored cleanly per side).
  vec3 key_dir = normalize(vec3(-0.34 * hand_side, 0.78, 0.56));
  float ndl = dot(n, key_dir);

  // Stylized 3-step comic cel ramp (crisp transitions, never mushy 3D plastic).
  float step_mid = smoothstep(-0.08, -0.01, ndl);
  float step_lit = smoothstep(0.32, 0.40, ndl);
  // Keep forearm slightly longer so it emerges naturally from wrapping mist (no stump!).
  float wrist_fade = smoothstep(wrist_cut, wrist_cut + 0.24, UV.x);
  // Crisp comic Fresnel rim-light catching upper/inner edges of fingers & knuckles.
  float fres = 1.0 - max(dot(n, v), 0.0);
  float rim = smoothstep(0.56, 0.65, fres) * smoothstep(-0.18, 0.38, n.y);

  // Exact guilty.png palette -> unified warm dawn palette as freedom -> 1.
  vec3 shadow_col = mix(vec3(0.20, 0.12, 0.36), vec3(0.50, 0.37, 0.48), dawn);
  vec3 mid_col    = mix(vec3(0.49, 0.38, 0.74), vec3(0.76, 0.64, 0.72), dawn);
  vec3 lit_col    = mix(vec3(0.78, 0.69, 0.96), vec3(0.94, 0.85, 0.86), dawn);
  vec3 rim_col    = mix(vec3(0.92, 0.84, 1.00), vec3(1.00, 0.91, 0.68), dawn);

  vec3 col = mix(shadow_col, mid_col, step_mid);
  col = mix(col, lit_col, step_lit);
  col = mix(col, rim_col, rim * mix(0.45, 0.92, dawn));

  // Blend forearm smoothly into the dark-indigo / dusty-lavender mist behind the wrist.
  float sleeve = 1.0 - wrist_fade;
  vec3 sleeve_col = mix(vec3(0.11, 0.055, 0.21), vec3(0.40, 0.29, 0.40), dawn);
  col = mix(col, sleeve_col, sleeve * mix(0.86, 0.56, dawn));

  // Convert sRGB art colors to linear for Godot's spatial pipeline.
  ALBEDO = pow(max(col, vec3(0.0)), vec3(2.2));
}
