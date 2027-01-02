shader_type canvas_item;
render_mode unshaded;

// One group of 64 quads per real addition. xy = rim relative to the blast,
// z = flight duration, w = seconds since contact. Zero duration disables it.
uniform vec4 arrivals[10];
varying flat float kind;
varying flat float seed;
varying flat float heat;
varying flat float opacity;

float hash(vec2 p) {
  vec3 h = fract(p.xyx * vec3(.1031,.103,.0973));
  h += dot(h,h.yzx+33.33);
  return fract((h.x+h.y)*h.z);
}

float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f*f*(3.-2.*f);
  return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}

void vertex() {
  int slot = INSTANCE_ID / 64;
  vec4 hit = arrivals[slot];
  float i = float(INSTANCE_ID % 64);
  vec3 h = fract((float(INSTANCE_ID)+.37)*vec3(.173,.317,.719));
  h += dot(h,h.yzx+19.23);
  h = fract((h.xxy+h.yzz)*h.zyx);
  seed = h.y;
  float side = mod(i,2.)<1. ? -1. : 1.;
  float angle = 0.;
  vec2 p;
  vec2 size;
  if (i<8.) {
    // The native hand may arrive all at once. A shallow bank rolls over
    // each new rim just ahead of its metal and lifts as the frame ignites.
    float t = smoothstep(-.21,.045,hit.w);
    kind = 0.;
    float x = (i-3.5)*22.;
    p = hit.xy + vec2(x-18.+46.*t,108.+h.z*49.-t*(95.+53.*h.x));
    size = vec2(1.05,1.21)*(31.+29.*h.y);
    angle = side*(t-.7);
    heat = .05+.66*t*t;
    opacity = smoothstep(-.2,-.11,hit.w)*(1.-smoothstep(-.05,.047,hit.w))*.52;
  } else if (i<32.) {
    // Lofted metal, smaller stones and a ragged wake of fine ash. Sample
    // earlier points on the same parabola for the cooling trails.
    bool smoke = i<16.;
    bool metal = i>=16. && i<18.;
    float lag = smoke ? .009+.092*h.z : .029*h.z;
    float u = (hit.w-lag)/max(.001,hit.z)+1.;
    float t = clamp(u,0.,1.);
    float arch = 4.*t*(1.-t);
    float height = 81.+.29*max(0.,-hit.y)+201.*h.x;
    // Air drag checks the horizontal throw before the pieces fall.
    float drift = t + arch*(.045+.18*h.z);
    p = vec2(hit.x*drift,hit.y*t) + vec2((h.y-.5)*254.,-height)*arch;
    p += vec2((h.x-.5)*107.,(h.z-.5)*49.)*(1.-.39*t);
    heat = .86-.44*t;
    opacity = smoothstep(0.,.07,u)*(1.-smoothstep(.91,1.02,u));
    if (smoke) {
      kind = 0.;
      heat *= 1.-h.z;
      size = vec2(1.32,.83)*(23.+39.*h.z);
      angle = atan(hit.y-4.*height*(1.-2.*t),hit.x+.001);
      opacity *= .25*(1.-.78*h.z);
    } else {
      kind = metal ? 1. : 2.;
      angle = seed*31.+side*t*(4.+7.*h.x);
      float depth = .67+.33*sin(angle*1.7);
      float radius = metal ? (11.+24.*h.y)*(1.+.35*arch) : 3.+8.*h.y;
      size = radius*vec2(1.,metal ? .59*depth : .76);
    }
  } else {
    // Dust rolls sideways across the rim. A faster, smaller secondary
    // spray clears the cost pip, turns over in gravity and cools in flight.
    float t = hit.w-h.z*.036;
    float life = clamp(t/(.21+.27*h.y),0.,1.);
    float spread = 1.-pow(1.-life,3.);
    heat = 1.-smoothstep(0.,.25,t);
    opacity = smoothstep(-.012,.021,t)*(1.-smoothstep(.27,1.,life));
    if (i<44.) {
      kind = 0.;
      p = hit.xy + vec2(side*(16.+spread*(44.+97.*h.x)),12.-spread*(23.+88.*h.z));
      size = vec2(1.3,.87)*(20.+50.*h.y)*(.45+.82*spread);
      angle = side*(.47-life);
      opacity *= .58;
    } else {
      kind = i==44. ? 4. : (i<47. ? 1. : (i<53. ? 2. : 3.));
      vec2 v = vec2(side*(132.+538.*h.x),-220.-(i<47. ? 405. : 683.)*h.z);
      p = hit.xy+vec2((h.y-.5)*84.,0.) + t*(v+vec2(0.,1800.*t));
      if (kind!=3.) {
        size = vec2(1.,.71)*(i<47. ? 17.+13.*h.y : 4.+9.*h.y);
        angle = seed*13.+side*15.*t;
      } else {
        size = vec2(5.+17.*(1.-life),1.9);
        angle = atan(v.y+3600.*t,v.x);
      }
    }
  }
  vec2 axis = vec2(cos(angle),sin(angle));
  VERTEX = hit.z>0. && opacity>.001 ? p+mat2(axis,vec2(-axis.y,axis.x))*(size*VERTEX) : vec2(0.);
}

void fragment() {
  vec2 p = (UV-.5)*2.;
  float a = opacity;
  vec3 c;
  if (kind<.5) {
    vec2 q = p*2.8+vec2(seed*19.,heat*1.6);
    float f = noise(q)*.61+noise(q*2.42)*.27+noise(q*5.91)*.12;
    float d = length(p)+.61*(f-.5);
    c = mix(vec3(.13,.074,.092),vec3(.76,.54,.35),.38*seed+.92*f-.23*p.y);
    c += vec3(1.,.32,.035)*heat*(.4+.7*f);
    a *= 1.-smoothstep(.25,.96,d);
  } else if (kind<1.5) {
    // Sheared strips and split pipe sections with a charred silhouette,
    // a bright cut face, bands and a glint along the rolled lip.
    float x = p.x;
    float y = p.y + (.15+.53*seed)*abs(x-.24) - .25;
    float band = abs(abs(x+.05)-.56);
    float width = .23+.28*seed+.17*(1.-smoothstep(.048,.078,band));
    float d = max(abs(y)-width,1.9*(abs(x+.08*y)-.84)+.12*sin(13.*y+seed*9.));
    if (d>.12) discard;
    float light = .37+.28*sin(7.*x+seed*24.)+.4*cos(y*8.);
    c = vec3(.19,.072,.061)+vec3(.95,.29,.026)*light*heat;
    if (band<.067) c *= 1.46;
    c += vec3(.39,.045,.005)*heat;
    if (d>-.14) c = vec3(1.,.23+.39*heat,.024)*(.68+.55*heat);
    if (y<-.12 && d<-.066 && light>.57) c += vec3(.86,.58,.21);
    c = mix(c,vec3(.099,.034,.041),smoothstep(-.035,.064,d));
    a *= 1.-smoothstep(.045,.12,d);
  } else if (kind<2.5) {
    float d = max(abs(p.x+.21*p.y),max(abs(p.y)-.16*p.x,dot(abs(p),vec2(.57,.87))));
    if (d>.86) discard;
    c = vec3(.14,.067,.062)+vec3(.32,.21,.15)*step(p.x+.86*p.y,seed-.48);
    if (d>.54 && p.y<.36) c += vec3(1.36,.47,.032)*heat;
    if (d>.76) c *= .31;
  } else if (kind>3.5) {
    // A hex head and a threaded shank, echoing the screw on Debris.
    vec2 q = abs((p-vec2(-.47,0.))*vec2(1.86,1.));
    float head = max(q.x,dot(q,vec2(.5,.866)))-.59;
    float thread = sin(32.*p.x+4.*p.y);
    float shaft = max(abs(p.x-.26)-.58,abs(p.y)-.23-.041*thread);
    float d = min(head,shaft);
    if (d>.099) discard;
    c = vec3(.35,.113,.041)+vec3(.49,.234,.06)*(.55+.45*thread-p.y);
    if (head<.0) c = vec3(.48,.167,.08)*(.74-p.y+step(.34,q.x)*.64);
    if (head<-.2) c *= .31;
    if (d>-.116) c = vec3(1.,.17+.49*heat,.031);
    c *= 1.-smoothstep(.0,.099,d);
  } else {
    c = mix(vec3(1.,.18,.016),vec3(1.,.9,.42),heat);
    a *= 1.-smoothstep(.24,1.,abs(p.x)+abs(p.y));
  }
  COLOR = vec4(c,COLOR.a*a);
}
