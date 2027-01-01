shader_type canvas_item;
render_mode unshaded;

uniform float time;
uniform float approach;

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

// The nose is a separate rotating mesh shared with the orbiters.
void fragment() {
  // +Y points at the draw pile. Behind the nose the wake splits into
  // tongues at different speeds, with streaks of escaping molten grit.
  vec2 p = UV*vec2(6.,15.)-vec2(3.,12.);
  float back = max(.0,-p.y);
  // The distant tail is a thin thread. Its base opens around the rock on entry.
  p.x *= 1.+.032*back+.47*(1.-smoothstep(.05,.63,approach));
  vec2 n = vec2(p.x*3.1,p.y*1.04+time*19.);
  vec2 curl = vec2(noise(n*.72),noise(n*.81+36.))-.5;
  n += curl*(1.47+.14*back);
  float f = .58*noise(n)+.31*noise(n*2.6)+.11*noise(n*6.7);
  float flick = abs(p.x+.16*sin(p.y*1.8+time*12.)+.53*(f-.5)+.47*curl.x);
  float core = length(vec2(p.x,p.y*.64));
  float taper = .92+.43*f-back*.113;
  float flame = taper-flick + (f-.45)*1.65;
  float side = max(.0,1.-smoothstep(1.,2.8,abs(p.x)));
  float glow = side*exp(-.97*core);
  vec3 c = vec3(1.,.138,.014);
  float a = glow*.92;
  if (p.y<.21) {
    float smoke = (1.-smoothstep(.13,1.25,flick-taper-.79*curl.y))*side*(1.-smoothstep(-.48,.21,p.y));
    c = mix(c,vec3(.36,.079,.067),.6*back/10.);
    a += smoke*(.52+.44*curl.x);
    float tail = smoothstep(-.28,.0,flame)*(1.-smoothstep(-.34,.21,p.y));
    vec3 fire = mix(vec3(.90,.052,.006),vec3(1.,.51,.012),smoothstep(.01,.56,flame));
    fire = mix(fire,vec3(1.,.99,.74),smoothstep(.6,.89,flame));
    c = mix(c,fire,tail);
    a = max(a,tail);
    vec2 g = vec2(p.x*10.,p.y*.65+time*17.);
    float h = hash(floor(g));
    vec2 s = abs(fract(g)-.5);
    if (s.x+.49*s.y<.081 && h>.69 && abs(p.x)<2.35 && p.y<-.37) {
      c = vec3(1.,.91,.44);
      a = 1.;
    }
    a *= 1.-smoothstep(6.,11.9,back);
  }
  float bow = p.y-1.01+.51*p.x*p.x+.071*(f-.5);
  float shell = (.89*exp(-abs(bow)*10.)+.66*exp(-2.9*abs(bow)))*side;
  c = mix(c,vec3(1.,1.,.78),min(1.,shell));
  a = max(a,shell);
  // Unresolved at the top of the screen, then separate the ember and shell.
  float distant = 1.-smoothstep(.015,.24,approach);
  float star = exp(-core*1.62)+.43*exp(-6.*abs(p.x)-.61*abs(p.y));
  c = mix(c,vec3(1.,.92,.52),distant*smoothstep(.01,.54,star));
  c += vec3(.37,.39,.65)*distant*star;
  a = mix(a,max(a*.68,star*2.8),distant);
  // Let the burning wake fold into the blast before the outer smoke cools.
  float cutoff = smoothstep(.025,.235,time+.008*back);
  float cooling = smoothstep(.043,.202,time+.009*back);
  c = mix(c,vec3(.37,.105,.044)*(.52+f),cooling);
  float fade = (1.-smoothstep(1.36,2.92,p.y))*(1.-smoothstep(2.31,2.94,abs(p.x)));
  COLOR = vec4(c,clamp(a,.0,1.)*(1.-cutoff)*fade*COLOR.a);
}
