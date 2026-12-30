shader_type canvas_item;
render_mode unshaded;

uniform sampler2D painting : source_color, filter_linear, repeat_disable;
uniform sampler2D portrait : source_color, filter_linear, repeat_disable;
uniform sampler2D guides : filter_linear, repeat_disable;
uniform sampler2D paths : filter_linear, repeat_disable;
uniform sampler2D room : source_color, filter_linear, repeat_disable;
uniform float duration;
uniform vec4 motion; // clock, reach, seconds since contact, hover
uniform float sheet_age; // starts after the painted break has settled
uniform vec2 look;
const vec2 tip = vec2(5.,-110.5);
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
// At contact the nail (625,283) meets the original white point (520,230).
vec4 hand(vec2 p) {
  float t = motion.x;
  vec2 xy = p*vec2(1000.,760.);
  float reach = motion.y;
  float off = 1.-smoothstep(-.25,-.008,motion.z);
  float recovery = smoothstep(.115,.41,motion.z);
  float arc = 4.*reach*(1.-reach);
  vec2 q = xy+reach*vec2(105.,53.)+vec2(-4.,9.)*arc;
  q += vec2(10.*sin(1.08*t)-10.,8.*cos(t*1.35)-5.)*(off+.48*recovery);
  float digit = q.y-283.-.56*(q.x-625.);
  float flex = mix(sin(1.84*t),cos(1.72*t+.51),smoothstep(-27.,-4.,digit));
  flex = mix(flex,sin(2.2*t+2.),smoothstep(33.,58.,digit));
  flex = mix(flex,.8*cos(1.48*t),smoothstep(210.,310.,digit));
  float end = 1.-smoothstep(656.,910.,q.x);
  q += vec2(-7.,12.)*end*flex*(off+.45*recovery);
  // The other nails trail the index and curl into the return movement.
  float lag = smoothstep(2.,92.,digit);
  float curl = smoothstep(-.02+.058*lag,.32+.065*lag,motion.z);
  q += end*vec2(13.,-19.)*sin(PI*curl)*lag;
  q -= vec2(.17,.23)*(q-xy)*smoothstep(130.,280.,digit);
  q -= (q-xy)*smoothstep(765.,995.,xy.x);
  q.y -= (q.y-xy.y)*smoothstep(642.,753.,xy.y);
  vec2 uv = q/vec2(1000.,760.);
  vec3 c = texture(painting,uv).rgb;
  float a = texture(guides,uv).g;
  float heat = glint(distance(q,vec2(625.,283.))-max(.0,motion.z)*1070.,65.);
  c += vec3(.50,.21,.16)*heat*smoothstep(-.021,.03,motion.z)*(1.-smoothstep(.09,.26,motion.z));
  return vec4(c,a);
}

float ember(vec2 p, vec2 joint) {
  return 1.-smoothstep(.0,19.,length(p-joint));
}

// Separate from the painted reflection. Only the thin travelling cut
// changes: the dark core widens after the leading glint has gone by.
vec3 etch(vec3 under, vec2 uv, float age) {
  vec4 data = texture(paths,uv);
  if (age <= .0 || data.a < .01) return under;
  vec3 mark = data.rgb / data.a;
  float local = age - mark.r*duration;
  if (local <= .0) return under;
  float d = (mark.g-.5)*4.;
  vec2 p = uv*vec2(1000.,760.);
  float joint = max(ember(p,vec2(392.,163.)),ember(p,vec2(280.,295.)));
  joint = max(joint,max(ember(p,vec2(576.,460.)),ember(p,vec2(520.,542.))));
  joint = max(joint,ember(p,vec2(780.,244.)));
  float width = .13+.87*smoothstep(.0,.078,local)+.32*joint*smoothstep(.012,.084,local);
  float aa = min(.55,.16/max(mark.b,.2));
  float cut = 1.-smoothstep(width-aa,width+aa,abs(d));
  float edge = glint(d+.56*width,.49+aa);
  float glimmer = glint(local-.031,.051);
  float growth = smoothstep(.0,.029,local);
  vec3 seam = mix(vec3(.08,.053,.12),vec3(.41,.04,.129),mark.b);
  seam += vec3(1.4,.13,.025)*joint*(.92+glimmer);
  vec3 lip = mix(vec3(.43,.76,.81),white,mark.b+.53*glimmer);
  float silver = 1.-smoothstep(12.,138.,length(p-vec2(520.,230.)));
  float shine = edge+glint(d-.78*width,.27+aa)*.75+silver*.92;
  seam = mix(seam,lip,clamp(shine,.0,1.));
  vec3 c = mix(under,seam,cut*growth);
  c += white*glimmer*glint(d,1.45)*growth*.38;
  return mix(under,c,data.a);
}

vec3 image_at(vec2 uv, float crack_age) {
  float t = motion.x;
  vec2 q = uv - look*vec2(.012,.013);
  q += .004*vec2(sin(t*1.36+uv.y*3.),cos(t*1.7+uv.x));
  float hair = 1.-smoothstep(.16,.415,uv.x);
  q.x += hair*.009*sin(t*1.92+uv.y*6.4);
  vec3 paint = texture(portrait,q).rgb;
  float catchlight = length((q-vec2(.416,.376))*vec2(250.,190.));
  paint += white*exp(-catchlight*.72)*(.19+.56*glint(sheet_age-.412,.163));
  vec4 fingers = hand(uv);
  float gap = (1.-motion.y)*(1.-smoothstep(-.05,.0,motion.z));
  vec4 twin = hand(uv+.029*gap*vec2(1.,.78));
  paint = mix(paint,twin.rgb*vec3(.53,.84,.84),twin.a*.42*gap);
  paint = etch(paint,uv,crack_age);
  // The contact leaves one small, irregular chip. It remains attached to
  // the moving reflection and fades into the cut as the glass turns.
  vec2 r = uv*vec2(250.,190.)-vec2(125.,168.)-tip;
  float chip = max(abs(r.y+.17*r.x),abs(.92*r.x-.34*r.y)+.36*abs(r.y));
  float tap = smoothstep(.0,.058,crack_age);
  paint = mix(paint,mix(vec3(.28,.69,.73),white,glint(chip-2.4,.95)),tap*glint(max(.0,chip-2.25),.85));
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
  vec3 reflected = image_at(clamp(uv,.001,.999),sheet_age);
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
    vec3 face = image_at(uv,motion.z);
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
  float flash = smoothstep(-.024,.018,motion.z)*(1.-smoothstep(.018,.11,motion.z));
  base += vec3(.72,.89,.81)*flash*exp(-length(p-tip)*.21);
  base += white*flash*glint(p.y-tip.y,.85)*glint(p.x-tip.x,8.)*.54;
  COLOR = vec4(base,smoothstep(-.3,.33,depth));
}
