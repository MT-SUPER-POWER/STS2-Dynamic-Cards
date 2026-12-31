shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform float weight_in_mist;
uniform bool painted = true;
varying float across;

void vertex() {
  across = abs((MODEL_MATRIX * vec4(VERTEX,1.)).x);
  // In this orthographic mask a hidden wrist must not punch holes in the
  // next hand's silhouette when it passes in front of the fingertips.
  vec4 eye = MODELVIEW_MATRIX * vec4(VERTEX,1.);
  eye.z -= 3.0*(1.-smoothstep(.05,.92,UV.x)) + 1.3*(1.-weight_in_mist);
  POSITION = PROJECTION_MATRIX * eye;
}

void fragment() {
  // GLTF stores the inverted V coordinate. The thumb and wrist pass behind
  // the card. Never cut off the fingertips as they curl over its edge.
  if (UV.x < .12 || weight_in_mist < .02) discard;
  if (across < 1.47 && UV.y>.65) discard;
  float plane = .0;
  if (painted) {
    // The far thumb would otherwise fuse with the little finger in silhouette.
    if (UV.y > .12 && UV.x > .49) discard;
  } else {
    float l = dot(NORMAL,normalize(vec3(-.24,.82,.56)));
    plane = .17+.43*smoothstep(-.06,.025,l)+.4*smoothstep(.62,.70,l);
  }
  // Encode the light plane, distance from wrist and visibility in RGB.
  ALBEDO = pow(max(vec3(plane,UV.x,weight_in_mist),vec3(.0)),vec3(2.2));
}
