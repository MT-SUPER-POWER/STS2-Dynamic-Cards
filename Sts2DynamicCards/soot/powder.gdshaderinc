uniform sampler2D cloud : repeat_enable, filter_linear;
uniform float phase;
uniform float surge;
// Amount of ash lifted, initial updraft, exhaust flash.
uniform vec3 air;
// Time after a true draw, brightness of the landing ember.
uniform vec2 arrival = vec2(1.,0.);

float grain(vec2 p) {
  vec3 v = fract(floor(p).xyx * vec3(.1031,.1030,.0973));
  v += dot(v,v.yzx + 33.33);
  return fract((v.x+v.y) * v.z);
}

float banks(vec2 p) {
  float broad = texture(cloud,p * vec2(.006,.009)).r;
  float folded = texture(cloud, p * .021 + vec2(.21*broad,.41)).r;
  return .68*broad + .32*folded;
}

// Broken bands of cool grey catch the light on the top of the ash.
vec3 charcoal(float value, float grit) {
  float t = value + .085*(grit-.5);
  vec3 c = mix(vec3(.047,.033,.071),vec3(.116,.093,.155),smoothstep(.22,.28,t));
  c = mix(c,vec3(.214,.195,.256),smoothstep(.44,.50,t));
  c = mix(c,vec3(.354,.326,.395),smoothstep(.63,.67,t));
  return mix(c,vec3(.60,.56,.61),smoothstep(.79,.84,t)) + .038*(grit-.5);
}
