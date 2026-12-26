uniform sampler2D smoke : repeat_enable, filter_linear;

// Keep the angular planes of the painted clouds, with softer smoke between them.
float facets(vec2 p) {
  p.x += p.y * .46;
  vec2 cell = floor(p);
  vec2 f = fract(p);
  vec2 corner = f.x > f.y ? vec2(1.,0.) : vec2(0.,1.);
  float a = textureLod(smoke, cell * .093, 0.).r;
  float b = textureLod(smoke, (cell + corner) * .093, 0.).r;
  float c = textureLod(smoke, (cell + 1.) * .093, 0.).r;
  return (a - .5) + (b - a) * max(f.x, f.y) + (c - b) * min(f.x, f.y);
}

vec3 mist(float f) {
  vec3 col = mix(vec3(.27,.08,.23),vec3(.57,.17,.22),smoothstep(.05,.2,f));
  col = mix(col,vec3(.83,.32,.195),smoothstep(.29,.4,f));
  col = mix(col,vec3(.97,.52,.3),smoothstep(.49,.6,f));
  return mix(col,vec3(1.,.78,.48),smoothstep(.68,.78,f));
}
