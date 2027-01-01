shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;

uniform bool painted = true;
uniform float side;
varying float reach;

void vertex() {
  // The asset's wrist points down +Z, with the fingertips towards -Z.
  reach = -VERTEX.z;
  if (painted) VERTEX -= NORMAL * .00165;
}

void fragment() {
  vec3 n = normalize(NORMAL);
  float incidence = dot(n,normalize(vec3(-.29*side,.64,.76)));
  float light = .42*smoothstep(-.13,.03,incidence)+.58*smoothstep(.36,.54,incidence);
  vec3 paint = mix(vec3(.34,.22,.52),vec3(.79,.68,.965),light);
  float highlight = smoothstep(.56,.87,incidence)*smoothstep(.25,.73,1.-n.z);
  paint += vec3(.13,.13,.085)*highlight;
  float hand = smoothstep(.014,.115,reach);
  paint = mix(vec3(.28,.16,.45),paint,hand);
  if (!painted) paint = vec3(.71,.73,.82)*(.63+.37*incidence);
  ALBEDO = pow(max(paint,vec3(0.)),vec3(2.2));
}
