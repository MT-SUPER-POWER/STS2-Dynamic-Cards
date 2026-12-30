shader_type canvas_item;
render_mode unshaded;

uniform sampler2D painting : source_color, filter_linear, repeat_disable;
uniform sampler2D portrait : source_color, filter_linear, repeat_disable;
uniform sampler2D guides : filter_linear, repeat_disable;
uniform sampler2D room : source_color, filter_linear, repeat_disable;
uniform vec4 motion; // clock, reach, seconds since contact, hover
uniform vec2 look;
const vec2 tip = vec2(8.,-108.);
const vec3 white = vec3(.93,1.,1.);
const vec3 green = vec3(.36,.91,.85);
const vec3 ink = vec3(.014,.045,.065);

float glint(float x, float width) {
  return 1.-smoothstep(.0,width,abs(x));
}

float grain(vec2 p) {
  vec3 v = fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
  v += dot(v,v.yzx+19.19);
  return fract((v.x+v.y)*v.z);
}

// The wrist remains at the rim while each joint bends on its own rhythm.
// At reach = 1 the nail ends at (532,240) in the print, exactly on tip.
vec4 hand(vec2 p) {
  float t = motion.x;
  vec2 xy = p*vec2(1000.,760.);
  float reach = motion.y;
  float off = 1.-smoothstep(-.24,-.016,motion.z);
  float pull = smoothstep(.037,.242,motion.z);
  vec2 q = xy+reach*vec2(93.,43.)-pull*vec2(208.,106.);
  q += vec2(10.*sin(1.08*t)-10.,8.*cos(t*1.35)-5.)*off;
  float digit = q.y-283.-.56*(q.x-625.);
  float flex = mix(sin(1.84*t),cos(1.72*t+.51),smoothstep(-27.,-4.,digit));
  flex = mix(flex,sin(2.2*t+2.),smoothstep(33.,58.,digit));
  flex = mix(flex,.8*cos(1.48*t),smoothstep(210.,310.,digit));
  float end = 1.-smoothstep(656.,910.,q.x);
  q += vec2(-7.,12.)*end*flex*off;
  q += end*vec2(12.,-22.)*sin(PI*pull)*smoothstep(12.,86.,digit);
  q -= (q-xy)*smoothstep(765.,995.,xy.x)*(1.-pull);
  q.y -= (q.y-xy.y)*smoothstep(642.,753.,xy.y)*(1.-pull);
  vec2 uv = q/vec2(1000.,760.);
  vec3 c = texture(painting,uv).rgb;
  float a = texture(guides,uv).g;
  float heat = glint(distance(q,vec2(625.,283.))-max(.0,motion.z)*1720.,48.);
  c += vec3(.76,.31,.24)*heat*smoothstep(-.014,.004,motion.z)*(1.-smoothstep(.025,.119,motion.z));
  return vec4(c,a);
}

vec3 image_at(vec2 uv) {
  float t = motion.x;
  vec2 q = uv - look*vec2(.012,.013);
  q += .004*vec2(sin(t*1.36+uv.y*3.),cos(t*1.7+uv.x));
  float hair = 1.-smoothstep(.16,.415,uv.x);
  q.x += hair*.009*sin(t*1.92+uv.y*6.4);
  vec3 paint = texture(portrait,q).rgb;
  float catchlight = length((q-vec2(.416,.376))*vec2(250.,190.));
  paint += white*exp(-catchlight*.72)*(.19+.56*glint(motion.z-.375,.163));
  vec4 fingers = hand(uv);
  vec4 twin = hand(uv+(.029*(1.-motion.y))*vec2(1.,.78));
  paint = mix(paint,twin.rgb*vec3(.53,.84,.84),twin.a*.42);
  return mix(paint,fingers.rgb,fingers.a);
}

vec3 environment(vec2 uv) {
  vec3 c = texture(room,uv).rgb;
  return c*vec3(.79,1.29,1.25)+vec3(.025,.111,.131);
}

// A single rounded bevel. Its changing slope compresses the reflected
// print at the rim, with a second, displaced highlight from the silver.
vec3 bevel(vec2 p, float depth, vec2 n, vec3 base) {
  float h = clamp(depth/18.,.0,1.);
  float slope = .53+.28*(1.-h)+.24*exp(-h*13.)-.51*smoothstep(.84,1.,h);
  vec2 lens = n*slope;
  vec2 q = p - n*(46.+(19.-depth)*4.65);
  vec2 uv = (q+vec2(125.,168.))/vec2(250.,190.);
  uv += look*.047 + n*sin(h*1.78)*.024;
  uv.y += (uv.y-.43)*.36*abs(n.x)*glint(uv.y-.43,.57);
  // The bottom bevel catches the folds of the cloak.
  uv.y = mix(uv.y,.86-.18*h+look.y*.08,smoothstep(14.,165.,p.y));
  vec3 reflected = image_at(clamp(uv,.001,.999));
  vec2 sky = vec2(.5)+p/vec2(602.,649.)+.34*lens+look*.17;
  vec3 world = environment(sky);
  float phi = dot(n,vec2(-.86,-.52));
  float sweep = dot(p,vec2(.0056,.0042)) + dot(look,vec2(.64,-.37)) + .095*sin(motion.x*1.35);
  float stripe = sweep + dot(lens,vec2(.69,-.98)) + .19;
  float wide = glint(stripe,.56)+.66*glint(stripe-1.38,.25)+.33*glint(stripe+.95,.32);
  float narrow = glint(stripe-.02,.116)+.8*glint(stripe-1.46,.054);
  float thin = glint(stripe+.148,.024)+.39*glint(stripe+.84,.037);
  vec3 silver = mix(vec3(.016,.038,.056),vec3(.15,.21,.25),.5+.5*phi);
  silver += world*.29 + reflected*vec3(.83,.76,.8);
  silver = mix(silver,white,.083+.13*wide);
  float slant = glint(depth-5.,4.)*.22+glint(depth-15.,1.6)*.15;
  silver += vec3(.93,.99,1.)*(.31*wide+.71*narrow+.42*thin+slant);
  // Deep, unlit reflection between two bright room openings.
  silver *= 1.-.73*glint(stripe+.45,.21);
  silver = mix(silver,base,smoothstep(16.9,18.,depth));
  float light = clamp(.47+.28*phi+.46*wide,.0,1.);
  silver = mix(silver,ink,.84*glint(depth-16.95,.85));
  silver += white*glint(depth-15.85,.81)*(.13+.86*light);
  silver += green*glint(depth-17.84,.47)*light;
  silver = mix(silver,ink,.91*(1.-smoothstep(1.,2.4,depth)));
  silver += white*glint(depth-2.56,1.09)*(.4+1.36*light);
  silver += green*glint(depth-.73,.68)*(.24+.52*light);
  silver += white*glint(depth-4.26,.44)*(.26+.29*light);
  float stain = smoothstep(.88,.998,grain(floor(p*1.48))) * glint(depth-15.,3.);
  return mix(silver,ink,stain*.39);
}

void fragment() {
  vec2 p = (UV-.5)*vec2(300.,422.);
  vec2 corner = abs(p)-vec2(125.,186.);
  float depth = 24.-length(max(corner,vec2(0.)))-min(max(corner.x,corner.y),.0);
  vec2 n = sign(p)*normalize(max(corner,vec2(.0001)));
  float t = motion.x;
  vec2 uv = (p+vec2(125.,168.))/vec2(250.,190.);
  vec2 sky = vec2(.5)+p/vec2(440.,513.)+.11*look;
  vec3 room_light = environment(sky);
  float side = smoothstep(47.,151.,abs(p.x));
  float bottom = smoothstep(123.,205.,p.y);
  vec3 base = mix(vec3(.025,.066,.094),vec3(.063,.192,.205),side*.63+bottom*.46);
  base += room_light*(.12+.25*side+.27*bottom);
  vec2 hem = vec2(.5+p.x/305.,.97-.22*(p.y-22.)/190.)+look*.025;
  base += texture(portrait,hem).rgb*(.057+.16*side+.14*bottom);
  float cut = max(abs(p.x)-124.,p.y-19.);
  cut = max(cut,-p.y-168.);
  if (cut < 0.) {
    vec3 face = image_at(uv);
    base = mix(face,room_light,.052);
    base += green*.07*motion.w;
  }
  // A very narrow silver return replaces the opaque portrait surround.
  base = mix(base,ink,glint(cut-1.85,2.4)*.8);
  float edge = glint(p.x+.42*p.y+look.y*132.,133.);
  base += mix(green,white,.85)*glint(cut-.34,.88)*(.35+.64*edge);
  base += green*glint(cut-3.06,.55)*.24*edge;
  float axis = p.x+.48*p.y+look.x*113.+look.y*37.+sin(t*.61)*42.;
  float wash = .142*glint(axis,67.)+.081*glint(axis+59.,15.)+.057*glint(axis-120.,51.);
  wash += .06*glint(axis-22.,5.7)+.026*glint(axis+81.,4.);
  base += vec3(.86,.97,1.)*wash*(.51+.66*side+.27*bottom);
  if (depth < 18.8) base = bevel(p,depth,n,base);
  float flash = smoothstep(-.01,.01,motion.z)*(1.-smoothstep(.01,.056,motion.z));
  base += vec3(1.,.92,.78)*flash*exp(-length(p-tip)*.17);
  base += white*flash*glint(p.y-tip.y,1.)*glint(p.x-tip.x,13.);
  COLOR = vec4(base,smoothstep(-.3,.33,depth));
}
