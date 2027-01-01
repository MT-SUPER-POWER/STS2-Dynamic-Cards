shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/frantic_escape/bank.gdshaderinc"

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
  float spill = smoothstep(.0,.77,collapse);
  float dune = noise(vec2(p.x*.032 - 1.3*spill,p.y*.094 + .48*spill));
  float surface = r + shift + .066*(h-.5) + spill*.42*(dune-.5);
  float bands = .5 + .5*cos(strata + h*2.);
  bands = mix(bands, .28+.41*dune+.23*h, spill);
  float body = 1. - smoothstep(.99,1.65,surface + .16*grain);
  float dust = (1.-smoothstep(1.25,1.87,surface)) * smoothstep(.64,.99,grain);
  float rim = smoothstep(.82,.98,surface);
  vec3 color = mix(vec3(.075,.022,.043), vec3(.48,.155,.056), smoothstep(.60,1.,surface));
  color = mix(color,vec3(.74,.52,.32), rim*(.54+.34*bands+.10*h));
  color = mix(color,vec3(.96,.79,.56), smoothstep(.73,1.,bands)*rim*grain*.64);
  color += .16*(grain-.5) * rim;
  float alpha = max(body*.91, dust*.55) * (1. - smoothstep(212.,248.,abs(p.x)));
  // Sand slides down the far bank as the head dips, moving over the
  // near rim. The spiral breaks into a soft, wind-streaked wake.
  float shore = near_bank(p);
  float edge = 1.-smoothstep(.0,5.,abs(shore+1.3*(grain-.5)));
  float fill = smoothstep(.51,1.03,surface+1.46*sqrt(collapse));
  vec3 silt = mix(vec3(.47,.266,.126),vec3(.85,.627,.361),.37*h+.41*bands+.22*grain);
  float haze = (1.-smoothstep(.82,1.64,surface))*smoothstep(.41,1.02,surface);
  color = mix(color,vec3(.84,.65,.43),haze*(.27+.36*h));
  float hollow = 1.-smoothstep(.06,.48,surface);
  silt *= 1.-.37*hollow*(1.-collapse);
  color = mix(color,silt,fill*(1.-smoothstep(.82,1.18,surface)));
  color += vec3(.19,.114,.054)*edge*(1.-smoothstep(.84,1.07,r))*(1.-collapse);
  float ripple = 1.-smoothstep(.0,.26,abs(surface-(.79+.86*spill)));
  color += vec3(.135,.086,.043)*ripple*sin(PI*spill);
  float gap = smoothstep(.27,.95,collapse);
  alpha *= mix(1., .18+.68*dune+.25*grain,gap);
  alpha *= 1.-smoothstep(.96,1.42,surface+gap*(.46+.32*h))*gap;
  // The last sand falls into the opening. Lighter dust drifts up
  // beyond it and thins from the inside, leaving no hard perimeter.
  if (collapse > .0) {
    vec2 v = vec2(p.x*.010-1.03*gap,p.y*.037+1.38*gap);
    float wind = noise(v*3.2+.8*dune);
    float wisp = 1.-smoothstep(.15,1.12,length((v+vec2(.73,-.59))*vec2(.68,1.04)));
    float plume = wisp*smoothstep(.17,.72,wind)*gap;
    color = mix(color,vec3(.90,.73,.54),plume*.88);
    alpha = max(alpha,plume*.48);
  }
  COLOR = vec4(color,alpha*strength) * tint;
}
