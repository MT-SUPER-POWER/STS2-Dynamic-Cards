shader_type canvas_item;
render_mode unshaded;
uniform float phase;
uniform float strength;
uniform float collapse;
uniform vec2 radius;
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
  vec2 p = (UV - .5)*vec2(500.,170.);
  vec2 q = p / radius;
  float a = atan(q.y,q.x);
  float t = phase * 1.36 + collapse*1.1;
  float grain = hash(floor(p*1.57));
  float r = length(q);
  float spiral = a + 3.7*r + t*.44;
  float shift = .052*sin(spiral*3.) + .024*sin(spiral*8.-t);
  float strata = r * 29. + t*5. + .77*sin(spiral*5.);
  float h = noise(vec2(p.x*.092, strata * .31));
  float surface = r + shift + .066*(h-.5);
  float bands = .5 + .5*cos(strata + h*2.);
  float body = 1. - smoothstep(.99,1.65,surface + .16*grain);
  float dust = (1.-smoothstep(1.25,1.87,surface)) * smoothstep(.64,.99,grain);
  float rim = smoothstep(.82,.98,surface);
  vec3 color = mix(vec3(.075,.022,.043), vec3(.48,.155,.056), smoothstep(.60,1.,surface));
  color = mix(color,vec3(.91,.51,.117), rim*(.29+.47*bands+.12*h));
  color = mix(color,vec3(1.,.82,.37), smoothstep(.78,1.,bands)*rim*grain);
  color += .16*(grain-.5) * rim;
  float alpha = max(body, dust) * (1. - smoothstep(212.,248.,abs(p.x)));
  COLOR = vec4(color,alpha*strength) * tint;
}
