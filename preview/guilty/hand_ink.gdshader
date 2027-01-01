shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;

uniform bool painted = true;
uniform float side;
varying float reach;

void vertex() {
  reach = -VERTEX.z;
  // Keep the pads on the rig. Taper the silhouette along the fingers.
  if (painted) VERTEX -= NORMAL * mix(.0014,.0024,smoothstep(.06,.16,reach));
}

void fragment() {
  vec3 n = normalize(NORMAL);
  float incidence = dot(n,normalize(vec3(-.29*side,.64,.76)));
  float plate = smoothstep(-.19,-.045,incidence);
  float light = smoothstep(.31,.42,incidence);
  vec3 ink = mix(vec3(.285,.17,.46),vec3(.55,.42,.735),plate);
  ink = mix(ink,vec3(.805,.70,.965),light);
  float catchlight = smoothstep(.58,.82,incidence)*smoothstep(.26,.53,1.-n.z);
  ink += vec3(.13,.125,.092)*catchlight;
  ink = mix(vec3(.285,.16,.45),ink,smoothstep(.01,.105,reach));
  if (!painted) ink = vec3(.71,.73,.82)*(.63+.37*incidence);
  ALBEDO = pow(max(ink,vec3(0.)),vec3(2.2));
}
