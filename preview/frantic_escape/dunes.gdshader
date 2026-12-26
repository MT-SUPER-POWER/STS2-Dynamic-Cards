shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float danger;
uniform vec2 medallion;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

float hash(vec2 p) {
  vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f*f*(3. - 2.*f);
  return mix(mix(hash(i),hash(i + vec2(1.,0.)),f.x),
    mix(hash(i + vec2(0.,1.)),hash(i + vec2(1.)),f.x),f.y);
}

// Unroll the rounded bevel into distance along the edge and distance from
// the edge. Zero is bottom centre. Loose stones use the same path in Sand.
float perimeter(vec2 p) {
  vec2 q = abs(p) - vec2(120., 181.);
  float s;
  if (q.x <= 0.) {
    s = abs(p.x);
  } else if (q.y <= 0.) {
    s = 345. - abs(p.y);
  } else {
    s = 120. + 28. * atan(q.x, q.y);
  }
  if (p.y < 0.) s = 690. - s;
  return p.x < 0. ? -s : s;
}

const vec3 UMBER = vec3(.24, .065, .058);
const vec3 RUST = vec3(.65, .235, .043);
const vec3 AMBER = vec3(1., .65, .105);
const vec3 HONEY = vec3(1., .866, .51);

vec4 wind(vec2 p, float d, float s) {
  float arc = s * (TAU / 1380.);
  float bend = sin(arc * 5. - phase * 1.8) + .56 * cos(arc * 12. - phase * 3.4);
  float crest = .5 + .5 * sin(arc * 3. - phase * .97 + bend * .62);
  float corner = smoothstep(99.,142.,abs(p.x)) * smoothstep(116.,182.,abs(p.y));
  float foot = smoothstep(122.,201.,p.y);
  float depth = .42 + .58 * danger;
  float surge = crest * crest * (.6 + corner) + .40 * foot;
  float radius = 1. + 3.6*bend + 10.*depth*surge;
  float x = d;
  // Blend across the wrap point directly over the title.
  float t = s - phase * 91.;
  float grain = hash(floor(vec2(t, x)*1.52));
  float ripple = noise(vec2(t*.019, x*.21));
  float grit = noise(vec2(t*.063, x*.67 + ripple));
  if (s < -610.) {
    float wrap = 1.-smoothstep(-690.,-610.,s);
    ripple = mix(ripple,noise(vec2((t+1380.)*.019,x*.21)),wrap);
    grit = mix(grit,noise(vec2((t+1380.)*.063,x*.67+ripple)),wrap);
  }
  float z = x - radius - 4. * (ripple - .5);
  float width = 3. + depth * (6. + 12. * surge);
  float streak = 1. - abs(z) / width + .46*(grit - .67) + .29*(ripple - .55);
  float powder = smoothstep(-.68,.6,streak) * (.14 + .8*smoothstep(.7,1.,grain));
  float body = smoothstep(.11,.98,streak) * (.27 + .42*grain + .3*grit);
  // Inner lip grazes the silver edge. Its crest is lit only in broken
  // slivers, and the wider wake can peel away from it at the corners.
  float lip = x + 3. + 1.9*bend + 2.6*(ripple-.5);
  float shell = (1. - smoothstep(.45,4.7 + 3.*depth,abs(lip))) * (.3 + .7*crest) * (.65 + .43*grit);
  float glint = (1. - smoothstep(.05,1.22,abs(lip+1.6))) * smoothstep(.28,.72,ripple + .32*crest);
  float line = x - radius * 1.6 - 4.*sin(arc * 8. - phase * 2.5) - 4.;
  float silk = (1. - smoothstep(.1,1.5 + depth,abs(line))) * smoothstep(.41,.86,crest) * (.3+.7*grain);
  vec3 sand = mix(RUST, AMBER, smoothstep(-.43,.61,z/width + .66*grit));
  sand = mix(sand, HONEY, .7 * smoothstep(.56,.9,grit + .16*grain));
  vec3 patina = mix(UMBER,AMBER,smoothstep(-4.,1.,lip+2.*grain));
  sand = mix(sand,patina,shell);
  sand = mix(sand,HONEY,max(glint,silk));
  float a = max(max(powder,body) * (.66 + .34*danger), max(shell, max(silk,glint)));
  a *= smoothstep(-19.,-8.,d) * (1. - smoothstep(48.,73.,d));
  // Let sand pass behind the title and the energy medallion.
  a *= 1. - smoothstep(115.,137.,-p.y) * (1. - smoothstep(190.,207.,-p.y)) * (1. - smoothstep(159.,173.,abs(p.x)));
  a *= smoothstep(28.,35.,length(p-medallion));
  return vec4(sand,a);
}

void fragment() {
  vec2 p = (UV - .5) * vec2(448.,608.);
  vec2 q = abs(p) - vec2(120.,181.);
  float d = length(max(q,vec2(0.))) + min(max(q.x,q.y),0.) - 28.;
  if (d < -19. || d > 91.) discard;
  COLOR = wind(p,d,perimeter(p)) * tint;
}
