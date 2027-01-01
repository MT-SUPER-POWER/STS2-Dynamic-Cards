shader_type canvas_item;
render_mode unshaded;
uniform float phase;
uniform float strength;
uniform float collapse;
uniform vec2 radius;
uniform vec2 centre;
uniform vec2 face_size;
uniform sampler2D body_art : source_color, filter_linear_mipmap, repeat_disable;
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
  vec2 p = UV*vec2(500.,220.) - vec2(250.,135.);
  vec2 ground = vec2(radius.x*.88, max(radius.y, radius.x*.276));
  vec2 q = p / ground;
  if (length(q) > 2.1 && abs(p.x) > radius.x) discard;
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
  color = mix(color,vec3(.74,.52,.32), rim*(.54+.34*bands+.10*h));
  color = mix(color,vec3(.96,.79,.56), smoothstep(.73,1.,bands)*rim*grain*.64);
  color += .16*(grain-.5) * rim;
  float alpha = max(body*.91, dust*.55) * (1. - smoothstep(212.,248.,abs(p.x)));
  // A glimpse of the original blue mantle and its soft underside
  // between the lip and the sand. It sinks back under the near bank.
  vec2 neck = (p-centre)/max(face_size,vec2(1.));
  if (abs(neck.x)<1. && neck.y > .0 && p.y < ground.y) {
    vec2 uv = vec2(.48+neck.x*.46,.29+neck.y*.23);
    vec4 hide = texture(body_art,uv);
    float chin = sqrt(max(.0,1.-neck.x*neck.x));
    float cover = smoothstep(.09,.32,neck.y)*(1.-smoothstep(.58,1.,p.y/ground.y+.28*(1.-chin)));
    cover *= 1.-smoothstep(.78,.94,abs(neck.x)+.04*neck.y);
    color = mix(color,hide.rgb*(.66+.13*chin),cover*hide.a);
    alpha = max(alpha,cover*hide.a);
  }
  float haze = (1.-smoothstep(.81,1.65,surface)) * smoothstep(.46,1.1,surface);
  color = mix(color,vec3(.84,.65,.43),haze*(.27+.36*h));
  COLOR = vec4(color,alpha*strength) * tint;
}
