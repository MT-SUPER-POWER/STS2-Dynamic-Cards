shader_type canvas_item;
render_mode unshaded;
#include "res://preview/wound/stitches.gdshaderinc"

const vec2 SIZE = vec2(250.,190.);
const vec2 ORIGIN = vec2(125.,168.);
const vec3 RUST = vec3(.88,.057,.023);
const vec3 HOT = vec3(1.,.74,.39);
const vec3 HONEY = vec3(1.,.51,.036);
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

// The sides of the painted cut pucker towards the pinholes. A broken
// stitch releases only its own span. Neighbouring stitches still pull.
float opening(float u, float flash) {
  vec3 dist = abs(SEATS-u);
  vec3 band = 1.-smoothstep(vec3(0.),vec3(54.,49.,55.),dist);
  vec3 grip = 1.-smoothstep(vec3(.0),vec3(24.,30.,25.),dist);
  float held = clamp(dot(pressure.xyz,grip),.0,1.);
  float raw = dot(parted.xyz,band);
  float spread = 7.5 + raw*15. + flash*5.8 + pressure.w*(1.5+raw*.98);
  float tip = 1.-smoothstep(45.,121.,abs(u));
  float taper = clamp(1.23-abs(u)*.008,.0,1.);
  return spread * tip * taper * (1.-.84*held) * (1.-smoothstep(.14,.77,parted.w));
}

vec3 puncture(vec3 colour, vec2 p, int i, float lip, float arm, float aa) {
  vec2 pin = hole(i,lip,arm);
  vec2 delta = pin-vec2(SEATS[i],1.);
  vec2 n = normalize(delta);
  vec2 q = p-pin;
  float u = dot(q,n);
  float v = dot(q,vec2(-n.y,n.x));
  float grip = pressure[i];
  float hole_r = length(vec2(u*.77,v));
  float nip = 1.-smoothstep(.0,7.7+1.7*grip,hole_r);
  float dimple = 1.-smoothstep(.1,3.4+aa-1.4*parted[i],hole_r);
  // The slack ridge at a cut end has a much shorter shadow.
  float crease = abs(v-.31*u*arm+.043*u*abs(u));
  float furrow = (1.-smoothstep(.4,2.+aa,crease)) * hump(u,-2.,2.,14.);
  float rim = (1.-smoothstep(.0,1.4+aa,abs(hole_r-4.1))) * smoothstep(-2.,2.,u);
  colour *= 1.-.62*nip-.36*furrow*grip;
  colour += vec3(.65,.115,.069)*rim*(.41+.27*grip+.22*motion.y)*(1.-.73*parted[i]);
  colour += vec3(.31,.026,.033)*hump(crease,.68,2.1,3.9)*hump(u,-3.,4.,14.)*grip;
  return mix(colour,vec3(.067,.003,.026),dimple*(1.-.36*parted[i]));
}

float fill_at(float phase) {
  return smoothstep(.09,.69,phase)*(1.-smoothstep(.73,.825,phase));
}

// Each bulb holds its shape as a small bead grows under it. The neck
// recoils at release, then the bead falls behind the stock portrait bevel.
vec3 drip(vec3 paint, vec2 p, float phase, float radius, float aa) {
  float wet = smoothstep(.46,.72,phase) * (1.-smoothstep(.91,.99,phase));
  float fall = max(.0,(phase-.738)*4.2);
  float neck = max(.0,1.-fall*6.);
  float width = radius*wet;
  vec2 offset = vec2(.16*motion.z*fall, radius + 36.*fall*fall);
  vec2 q = p-offset;
  q.y *= .84+.14*fall;
  float ball = length(q)-width;
  float stem = max(abs(p.x)-width*.46,max(-p.y,p.y-radius*neck));
  float h = max(1.-abs(stem-ball)/1.85,.0);
  float dist = min(ball,stem)-.46*h*h;
  vec3 ink = mix(vec3(.73,.043,.014),HONEY,smoothstep(.0,.68,-dist/radius));
  ink += vec3(.6,.51,.31)*(1.-smoothstep(.3,.72+aa,length(q+vec2(.26,.28)*radius)));
  float edge = 1.-smoothstep(-aa,aa,dist);
  return mix(paint,ink,wet*edge);
}

void fragment() {
  vec2 p = UV*SIZE-ORIGIN;
  vec2 st = seam(p);
  float t = motion.x;
  float aa = clamp(length(fwidth(p))*.39,.29,1.);
  float healed = smoothstep(.41,1.,parted.w);
  float glow = motion.y;
  float pulse = pressure.w;
  float u = st.x;
  float y = st.y;
  int i = u < -34. ? 0 : (u < 30. ? 1 : 2);
  float jag = 1.43*fold((u+24.)*.087) - 1.52*fold((u-11.)*.173)
            + .84*fold((u-45.)*.25) + .41*sin(.13*u);
  float line = y + jag;
  float width = opening(u,glow);
  float rough = .59*sin(u*.38)+.42*sin(u*.57+1.4)+.14*sin(u*1.69);
  float height = width + rough*smoothstep(1.,11.,width);
  float edge = abs(line)-height;
  float envelope = 1.-smoothstep(85.,121.,abs(u));
  float spread = clamp(width*.062,.0,1.);
  float snap = hump(timing[i],.0,.067,.29)*(1.-smoothstep(12.,42.,abs(u-SEATS[i])));
  float lamp = .18 + pulse*.31 + glow*.52 + snap*.5;
  float scar = 1.-smoothstep(.21,1.53+aa,abs(line));

  // Preserve the original red brush shapes outside the moving seam.
  vec3 pigment = texture(TEXTURE,UV).rgb;
  vec3 red = mix(vec3(.255,.006,.167),vec3(.643,.004,.076),smoothstep(.01,.99,UV.y));
  red += vec3(.057,.002,.018)*sin(.044*u+.062*y + .23*sin(t*1.3));
  float clean = smoothstep(-31.,-13.,y)*(1.-smoothstep(17.,30.,y));
  float old = (1.-smoothstep(26.,54.,abs(p.x)))*smoothstep(-108.,-86.,p.y)*(1.-smoothstep(-22.,-11.,p.y));
  vec3 skin = mix(pigment,red,max(clean,old));
  float buckle = 1.-smoothstep(.0,37.,abs(u-SEATS[i]));
  float sag = (1.-smoothstep(-3.,27.,edge))*envelope;
  float pleat = abs(abs(u-SEATS[i])-8.-abs(line)*.54);
  float fold_shadow = (1.-smoothstep(.4,6.,pleat))*sag*pressure[i];
  skin *= 1.-(.46*fold_shadow+.27*buckle*sag)*(1.-healed);
  skin += vec3(.27,.016,.012)*hump(pleat,3.,6.,11.)*sag*pressure[i]*(1.-healed);
  skin += vec3(.16,.006,.01)*pulse*envelope*exp(-abs(y)*.032);
  skin *= 1.-.32*smoothstep(.65,1.12,length((UV-.5)*vec2(1.85,1.67)));

  float upper = smoothstep(-1.,1.,line);
  float ridge = exp(-abs(edge-1.7)*.54)*envelope;
  float lit = .36 + .31*upper + .12*rough + .22*spread;
  vec3 wound = skin * (1.-.28*exp(-abs(edge-6.)*.28)*envelope);
  wound += RUST * (lamp*.39+.15)*sag;
  wound += vec3(.54,.081,.046)*ridge*lit;
  wound += vec3(1.,.35,.115)*hump(edge,.46,1.08,2.35)*max(.0,.38+.29*rough)*envelope;
  float inside = (1.-smoothstep(-aa,aa,edge))*smoothstep(.0,.91,width);
  vec3 hollow = vec3(.024,.001,.021) + vec3(.27,.012,.024)*exp(min(0.,edge)*.39);
  hollow += RUST*exp(-abs(line)*.16) * (.05+.18*pulse+.35*glow);
  hollow += HONEY*lamp*.63*hump(edge,-4.3,-1.8,-.1)*upper;
  wound = mix(wound,hollow,inside);
  wound += vec3(.66,.19,.045)*exp(-.087*abs(line))*snap;

  // Keep the two original molten drops. Most of the extension happens
  // in the neck, while each bulb retains its shape and moves on its own.
  if (abs(p.x)<60. && p.y > -116.) {
    float left = 1.-smoothstep(-9.,4.,p.x-.53*motion.z);
    float neck = mix(-70.,-88.,left);
    float distance_down = max(.0,p.y-neck);
    float weight = smoothstep(.0,mix(23.,42.,left),distance_down);
    float seep = smoothstep(.0,.8,parted.y);
    vec2 cycle = fract(t*vec2(.291,.226)+vec2(.31,.82));
    float rise = mix(fill_at(cycle.y),fill_at(cycle.x),left);
    float drape = -9.+seep*10.+pulse*1.93+1.64*sin(2.4*t+left*2.) + 4.45*rise;
    float tip = (1.-smoothstep(27.,53.,abs(p.x))) * weight;
    float pull = 1.-smoothstep(.0,.69,parted.w);
    vec2 source = p;
    source.y += min(81.,distance_down*(1./max(.03,pull)-1.));
    source.y -= 9.5*seep + tip * (drape + 3.8*glow) * mix(.54,1.,left);
    source.x -= tip*(motion.z * mix(.56,1.,left) + 1.74*sin(t*2.8+left*2.));
    source.x /= 1.+.12*tip;
    vec3 drop = texture(TEXTURE,clamp((source+ORIGIN)/SIZE,.001,.999)).rgb;
    float amber = max(smoothstep(.013,.084,drop.g),smoothstep(.65,.79,drop.r));
    float shadow = (1.-smoothstep(.032,.16,drop.r))*smoothstep(6.,17.,seam(source).y);
    float mask = max(amber,shadow)*(1.-smoothstep(34.,57.,abs(source.x)));
    float shine = 1.-smoothstep(.0,.14,abs(fract(source.y*.022-t*.38+left*.53)-.5));
    drop += vec3(.59,.26,.083)*shine*amber*(.24+drop.g);
    drop += RUST * (.25*glow+.11*pulse) * amber;
    wound += vec3(.41,.04,.0)*exp(-length((source-vec2(-8.,-50.))*.066)) * pull;
    wound = mix(wound,drop,mask*smoothstep(-6.,4.,line)*smoothstep(.0,.23,pull));
    if (parted.w == .0 && p.y > -65.) {
      float lag = drape+3.8*glow;
      vec2 big = vec2(-16.6 + motion.z + 1.74*sin(t*2.8+1.),-29.4+9.5*seep+lag);
      vec2 small = vec2(13.35 + motion.z*.56 + 1.74*sin(t*2.8),-42.+9.5*seep+.54*lag);
      wound = drip(wound,p-big,cycle.x,2.37+.83*seep,aa);
      wound = drip(wound,p-small,cycle.y,1.87+.57*seep,aa);
    }
  }
  for (int a=0; a<2; a++) {
    float arm = float(a)*2.-1.;
    wound = puncture(wound,st,i,-1.,arm,aa);
    wound = puncture(wound,st,i,1.,arm,aa);
  }
  // Once all six ends have drawn in, only a thin, uneven pale scar remains.
  float stitch = hump(abs(u-SEATS[i]),7.,10.,12.)*exp(-abs(y)*.15);
  vec3 pale = mix(skin,vec3(.98,.66,.49),scar*.79*envelope);
  pale += vec3(.24,.081,.049)*exp(-abs(line)*.18)*envelope;
  pale += vec3(.44,.22,.16)*stitch;
  pale *= 1.-.29*hump(abs(line),1.2,2.4,4.1)*envelope;
  float join = hump(parted.w,.41,.68,.98);
  vec3 resolved = mix(wound,pale,healed) + HOT * join * exp(-.25*abs(line)-.018*abs(u));
  COLOR = vec4(resolved,1.) * tint;
}
