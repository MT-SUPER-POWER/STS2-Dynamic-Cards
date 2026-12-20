shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float surge;
uniform float turn;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

// Taper the streamers to a thread between each pair of broad folds.
vec4 silk(float d, float arc, vec3 tip, float width) {
  float fold = sin(arc);
  float w = (1. + fold * fold * width) * (.8 + .2 * cos(arc * 3.));
  float edge = abs(d) - w;
  float body = 1. - smoothstep(-.65,.65,edge);
  float ridge = 1. - smoothstep(.1,1.6,abs(d + w * .68));
  vec3 color = mix(vec3(.17,.085,.62),tip,.52 + .48 * fold);
  color += tip * ridge * .37;
  float shine = exp(-abs(edge) * .21);
  return vec4(color, body * .90 + shine * .24);
}

void fragment() {
  vec2 p = (UV - .5) * vec2(416.,544.);
  vec2 q = abs(p) - vec2(107.,167.);
  float d = length(max(q,vec2(0.))) + min(max(q.x,q.y),0.) - 37.;
  if (d < -23. || d > 43.) {
    discard;
  }
  float arc = atan(p.y * .71,p.x);
  float drift = phase * 1.4 + turn;
  float axis = arc * 4. - drift;
  float twist = sin(axis) * (10. + 5. * surge) + 3.4 * cos(arc * 7. + phase);
  vec4 blue = silk(d - 5. - twist,axis + 1.1,vec3(.21,1.,1.),5.);
  vec4 violet = silk(d - 6. + twist,arc * 5. + drift,vec3(.54,.45,1.),3.5);
  float gleam = .5 + .5 * cos(arc * 6. - 2. * drift);
  float rim = exp(-abs(d) * .095);
  float haze = exp(-abs(d - 5.) * .061);
  vec3 color = vec3(.049,.031,.29) + vec3(.05,.45,.84) * rim * (.33 + .57 * gleam);
  color = mix(color,violet.rgb,min(1.,violet.a));
  color = mix(color,blue.rgb,min(1.,blue.a));
  color += vec3(.17,.33,.54) * gleam * surge;
  float a = max(max(blue.a,violet.a),haze * .51 + rim * .61);
  a *= smoothstep(-22.,-12.,d) * (1. - smoothstep(28.,42.,d));
  COLOR = vec4(color,min(1.,a)) * tint;
}
