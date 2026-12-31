shader_type canvas_item;
render_mode unshaded;

uniform float time;

float hash(vec2 p) {
  vec3 h = fract(p.xyx * vec3(.109, .1031, .0973));
  h += dot(h, h.yzx + 33.33);
  return fract((h.x + h.y) * h.z);
}

float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f*f*(3.-2.*f);
  return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}

mat2 turn(float angle) {
  vec2 x = vec2(cos(angle),sin(angle));
  return mat2(x,vec2(-x.y,x.x));
}

// Two nearest faces of the spinning rock. Hot fissures follow boundaries
// between facets all the way round, rather than sliding along the trail.
vec3 stone(vec2 p,float r) {
  vec3 n = normalize(vec3(p,sqrt(max(.0,1.-r*r))));
  n.xz = turn(time*2.9)*n.xz;
  n.xy = turn(time*4.2)*n.xy;
  vec2 v = (n.xy+n.z*vec2(.41,.77))*3.3;
  v += .44*vec2(noise(v*1.3),noise(v*1.85+.71));
  vec2 cell = floor(v), f = fract(v);
  float closest = 10., second = 11.;
  float facet = .0;
  for (int y=-1;y<=1;y++) {
    for (int x=-1;x<=1;x++) {
      vec2 o = vec2(float(x),float(y));
      vec2 d = o+.1+.8*vec2(hash(cell+o),hash(cell+o+51.))-f;
      float cost = dot(d,d);
      if (cost<closest) {
        second = closest;
        closest = cost;
        facet = hash(cell+o+8.);
      } else {
        second = min(second,cost);
      }
    }
  }
  float d = second-closest;
  float hot = smoothstep(-1.05,1.,p.y+.36*p.x+facet*.38);
  vec3 ash = mix(vec3(.073,.044,.08),vec3(.33,.19,.17),facet);
  ash += vec3(.39,.069,.002)*hot;
  float split = (.01+.16*hot*hot)*(.51+.49*sin(v.x+time*6.));
  ash += vec3(.44,.069,.0)*exp(-9.*d);
  ash = mix(ash,vec3(1.,.19,.016),1.-smoothstep(split,split+.026,d));
  ash = mix(ash,vec3(1.,.87,.16),1.-smoothstep(.0,split,d));
  return mix(ash,vec3(1.,.27,.014),smoothstep(.67,1.06,r)*(.48+.52*hot));
}

void fragment() {
  // +Y points at the draw pile. Behind the nose the wake splits into
  // tongues at different speeds, with streaks of escaping molten grit.
  vec2 p = UV*vec2(6.,15.)-vec2(3.,12.);
  float back = max(.0,-p.y);
  vec2 n = vec2(p.x*4.,p.y*.77+time*19.);
  float f = .58*noise(n)+.31*noise(n*2.6)+.11*noise(n*6.7);
  float flick = abs(p.x+.12*sin(p.y*1.8+time*12.)+.36*(f-.5));
  float core = length(vec2(p.x,p.y*.64));
  float taper = .88+.38*f-back*.097;
  float flame = taper-flick + (f-.45)*1.65;
  float side = max(.0,1.-smoothstep(1.,2.8,abs(p.x)));
  float glow = side*exp(-.97*core);
  vec3 c = vec3(1.,.138,.014);
  float a = glow*.92;
  if (p.y<.21) {
    float smoke = (1.-smoothstep(.13,1.25,flick-taper))*side*(1.-smoothstep(-.48,.21,p.y));
    c = mix(c,vec3(.36,.079,.067),.6*back/10.);
    a += smoke*.44;
    float tail = smoothstep(-.28,.0,flame)*(1.-smoothstep(-.34,.21,p.y));
    vec3 fire = mix(vec3(.90,.052,.006),vec3(1.,.51,.012),smoothstep(.01,.56,flame));
    fire = mix(fire,vec3(1.,.99,.74),smoothstep(.6,.89,flame));
    c = mix(c,fire,tail);
    a = max(a,tail);
    vec2 g = vec2(p.x*10.,p.y*.65+time*17.);
    float h = hash(floor(g));
    vec2 s = abs(fract(g)-.5);
    if (s.x+.16*s.y<.077 && h>.68 && abs(p.x)<2.35 && p.y<-.37) {
      c = vec3(1.,.91,.44);
      a = 1.;
    }
    a *= 1.-smoothstep(7.,11.9,back);
  }
  float bow = p.y-1.14+.47*p.x*p.x;
  float shell = (.92*exp(-abs(bow)*14.)+.52*exp(-4.*abs(bow)))*side;
  c = mix(c,vec3(1.,1.,.78),min(1.,shell));
  a = max(a,shell);
  if (length(p)<1.62) {
    vec2 u = turn(time*3.2)*p;
    float flat_edge = max(abs(u.x)*1.13,abs(u.x*.56+u.y)*1.01);
    float r = max(length(p)*.95,flat_edge)*(.87+.29*noise(3.*u)+.088*noise(u*13.));
    if (r < 1.24) {
      vec3 rock = stone(p,r);
      float skin = smoothstep(.88,1.06,r);
      rock = mix(rock,vec3(1.,.99,.61),skin);
      c = mix(c,rock,1.-smoothstep(1.08,1.24,r));
      a = max(a,1.-smoothstep(1.18,1.24,r));
    }
  }
  float cutoff = smoothstep(-.02,.17,time);
  float fade = (1.-smoothstep(1.36,2.92,p.y))*(1.-smoothstep(2.31,2.94,abs(p.x)));
  COLOR = vec4(c,clamp(a,.0,1.)*(1.-cutoff)*fade*COLOR.a);
}
