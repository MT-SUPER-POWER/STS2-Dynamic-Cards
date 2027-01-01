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
  // Local origin is the contact point. Shear the plume in the direction
  // of the painted slope, with the heavy sand falling below the fine wake.
  vec2 p = (UV-.5)*640.;
  float t = age;
  float expansion = 1. - exp(-12.5*t);
  float radius = 12. + 277.*expansion;
  p.y -= 167.*t*t;
  vec2 q = vec2(dot(p,vec2(.933,.36)),dot(p,vec2(-.36,.933)));
  if (q.x < -48. || q.x > radius*1.23 || abs(q.y) > 210.) discard;
  float u = q.x/radius;
  float spread = 15. + .49*max(0.,q.x) + 36.*t;
  float v = q.y/spread;
  vec2 flow = vec2(u*6. - 2.3*t, v*2.8 + .4*t);
  float n = noise(flow);
  float fine = noise(flow*2.6 + 1.8*n);
  float curls = noise(flow*6.3 + 2.6*fine);
  float dust = n*.46 + fine*.31 + curls*.23;
  float edge = .49 - dust;
  float front = 1. - smoothstep(.48,1.08,u+.66*edge);
  float width = 1. - smoothstep(.17,1.15,abs(v)+edge);
  float gap = smoothstep(-.22,.19,u + edge*.6 - .62*smoothstep(.025,.43,t));
  float tail = smoothstep(-35.,1.,q.x);
  float impact = smoothstep(0.,.033,t) * (1.-smoothstep(.086,.58,t));
  float grain = hash(floor((q - vec2(t*315.,0.))*1.42));
  float opacity = front*width*gap*tail*impact;
  vec3 ochre = mix(vec3(.44,.221,.087),vec3(.919,.715,.432),smoothstep(.18,.67,dust));
  vec3 warm = mix(ochre,vec3(.984,.851,.63),(.80-.61*expansion)*fine + grain*.19);
  float fade = 1. - smoothstep(263.,315.,length((UV-.5)*640.));
  COLOR = vec4(warm,opacity*(.57 + .38*grain)*smoothstep(.11,.61,dust)*fade) * tint;
}
