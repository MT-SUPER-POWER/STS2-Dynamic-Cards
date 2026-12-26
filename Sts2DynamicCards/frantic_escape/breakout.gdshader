shader_type canvas_item;
render_mode unshaded;

// Expanding dust, sampled in the moving cloud's coordinates. Its core
// clears before the wisps outside the card dissolve.
uniform float age = 1.;
varying vec4 tint;
void vertex() {
  tint = COLOR;
}

float hash(vec2 p) {
  vec3 v = fract(p.xyx * vec3(.1031,.1030,.0973));
  v += dot(v, v.yzx + 33.33);
  return fract((v.x+v.y)*v.z);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f*f*(3.-2.*f);
  return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
    mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}

void fragment() {
  vec2 p = (UV-.5)*640.;
  float t = clamp(age,0.,1.);
  float expansion = 1. - exp(-7.6*t);
  p.y += 13.*expansion - 97.*t*t;
  p.y *= 1.1;
  float r = length(p);
  float outer = 12. + 273.*expansion;
  if (r > outer*1.28) discard;
  vec2 q = p/outer;
  vec2 flow = q * 5. + vec2(t, t*.7);
  float n = noise(flow);
  float fine = noise(flow*3.3 + 2.*n);
  float curls = noise(flow*7.5 + 2.6*fine);
  float dust = n*.51 + fine*.30 + curls*.19;
  float d = r / outer + (dust - .5)*.42;
  float outflow = 1. - smoothstep(.41,1.09,d);
  float hole = smoothstep(-.39,.36,d - .76*smoothstep(.035,.52,t));
  float impact = smoothstep(0.,.045,t) * (1. - smoothstep(.04,.62,t));
  float scatter = hash(floor(p * 1.36 - t*43.));
  float opacity = outflow*hole*impact*smoothstep(.19,.68,dust);
  vec3 ochre = mix(vec3(.38,.17,.07),vec3(.95,.61,.22),smoothstep(.23,.66,dust));
  vec3 warm = mix(ochre,vec3(1.,.87,.57),(.86-.54*expansion)*fine + scatter*.15);
  float edge = 1. - smoothstep(255.,315.,length((UV-.5)*640.));
  COLOR = vec4(warm,opacity*(.54 + .34*scatter)*edge) * tint;
}
