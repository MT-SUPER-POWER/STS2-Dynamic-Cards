shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/wound/cut.gdshaderinc"
#include "res://Sts2DynamicCards/wound/ink.gdshaderinc"

instance uniform bool frame_only;
varying vec2 point;
void vertex() {
  point = VERTEX;
}

// The channel follows the rounded bevel from the middle of the crown,
// around the two sides to the foot. Distance grows downwards on both sides.
vec2 channel(vec2 p) {
  vec2 q = abs(p) - vec2(128.,189.);
  float d = length(max(q,0.)) + min(max(q.x,q.y),0.) - 17.;
  float arc = atan(max(.0,q.y),max(.001,q.x));
  float along = min(189.,abs(p.y)) + 17.*arc + max(.0,-q.x);
  return vec2(d,343.7 + sign(p.y)*along);
}

vec4 pooling(vec2 p, float grade, float heat, float age, float aa) {
  vec2 track = channel(p);
  float d = track.x;
  float path = track.y;
  float side = sign(p.x);
  float t = motion.x + contact.w;
  float from_cut = path - (side < .0 ? 181. : 345.);
  float foot = smoothstep(441.,586.,path) * smoothstep(.49,.97,grade);
  float leak = mix(93.,439.,grade) - 39.*side;
  float rise = 31. + 100.*grade + 34.*pulse.y;
  float stain = smoothstep(-rise-32.,-rise+14.,from_cut)
      * (1. - smoothstep(leak-39.,leak+18.,from_cut));
  float fill = max(foot,stain) * smoothstep(-.1,.24,age+.14 - min(.25,abs(from_cut)*.0008));
  float u = path + side*42.*smoothstep(.0,100.,abs(p.x));
  float drift = sin(u*.064-t*1.16) + .47*cos(u*.157-t*2.41);
  float bank = smoothstep(-.5,.96,drift+.65*sin(u*.093+.4));
  float cut = 1.-smoothstep(9.,47.,abs(from_cut));
  float mass = .48 + .24*grade + fill*(1.61 + 3.7*bank + .82*heat) + 2.7*cut;
  float groove = d+3.8 - (.4+1.9*fill)*drift - .55*sin(u*.38);
  float edge = abs(groove) - mass;
  float shade = 1.-smoothstep(-.4,2.1+aa,edge);
  float haze = exp(-abs(d+3.)*.112) * (.53+.48*fill) * (1.-smoothstep(13.,26.,abs(d)));
  float knell = exp(-abs(abs(from_cut) - contact.y*826.)*.028) * (1.-contact.z);
  vec3 aura = mix(vec3(.31,.0,.068),vec3(.93,.016,.039),fill);
  vec4 ink = vec4(aura, min(1.,haze*(.56 + .27*heat + .54*knell)));
  float lip = 1. - smoothstep(.0,.77+aa,abs(groove+.63*mass));
  float glint = smoothstep(.15,1.16,sin(u*.114-t*3.)+.37*sin(u*.49-t*2.))*lip;
  float sheen = .32+.48*sin(u*.135-t*2.3)+.25*sin(u*.49+t);
  vec3 liquid = lacquer(.39 + .38*groove/mass + .22*sheen + .20*bank, glint, heat+.45*knell);
  liquid *= mix(.31+.18*grade,.84,fill);
  float side_light = stroke(1.,d+10.6,aa) * smoothstep(-.6,.69,drift) * .75;
  ink = over(ink, vec4(mix(WINE,RED,fill),side_light));
  ink = over(ink,vec4(INK,shade*.92));
  ink = over(ink,vec4(liquid,1.-smoothstep(-aa,aa,edge)));
  return ink;
}

// Two tapered, chipped facets point away from each cut. A fork grows into
// the bevel as the same Wound comes around again.
vec2 cleave(vec2 p, float branch, float extent, float width, float aa) {
  float f = p.y / extent;
  float tooth = 5.*f - 10.*max(.0,f-.21) + 9.*max(.0,f-.36)
      - 8.*max(.0,f-.56) + 11.*max(.0,f-.74);
  float offset = p.x + 6.*tooth*branch + 3.*f;
  float reach = smoothstep(-.04,.04,f)*(1.-smoothstep(.81,1.,f));
  float w = width * pow(1.-clamp(f,0.,1.),1.48);
  return vec2(stroke(w,offset,aa),stroke(.75,offset-w-1.,aa))*reach;
}

vec4 fracture(vec2 p, float grade, float heat, float aa) {
  float side = sign(p.x);
  vec2 q = vec2(abs(p.x)-139.,p.y + 79.5 - side * 80.);
  float height = mix(38.,121.,grade) * (1.+side*.11);
  vec2 chip = cleave(q,1.24,height,3.3+grade*1.85,aa);
  chip = max(chip,cleave(vec2(q.x+3.,-q.y),-1.,height*.57,3.*grade+1.,aa));
  if (grade>.18) {
    vec2 branch = q - vec2(-8.,height*.21);
    branch.x += .26*branch.y;
    chip = max(chip,cleave(branch,-.63,height*.47,1.+grade,aa)*smoothstep(.18,.55,grade));
    vec2 fork = q - vec2(2.,-height*.082);
    fork.x -= fork.y*.64;
    chip = max(chip,cleave(vec2(fork.x,-fork.y),.93,height*.33,2.1,aa)*grade);
  }
  vec3 colour = mix(RED*(.63+heat*.32)+GOLD*.23, INK, chip.x);
  return vec4(colour, max(chip.x,.9*chip.y));
}

void fragment() {
  vec2 p = point;
  float x = abs(p.x);
  float d = distance_to_cut(p);
  float aa = clamp(.45 * length(fwidth(p)),.35,1.45);
  float grade = pulse.x;
  float heat = impact()*.82 + .41*pulse.y + shock(p.x)*.72;
  float stage_age = motion.y - (p.x+174.)*.00038;
  float seal = smoothstep(.0,.84,pulse.w);
  vec4 ink = vec4(0.);
  if (seal < 1. && (x > 116. || abs(p.y)>173.)) {
    ink = pooling(p,grade,heat,stage_age,aa);
    if (x > 114. && abs(d) < 147.) {
      ink = over(ink,fracture(p,grade,heat,aa));
    }
    float retreat = smoothstep(.03,.53,pulse.w + clamp(p.y,0.,205.)*.0014);
    ink.a *= 1. - retreat * smoothstep(.0,.16,pulse.w);
  }

  if (x > 90. && abs(d) < 43.) {
    float strength = smoothstep(91.,125.,x);
    float tip = 1. - smoothstep(143., mix(157. + grade * 4.,148.,seal), x);
    float cut = .92 + strength*(2.2 + grade*3.2 + heat*2.4);
    float spur = max(.0,1.-abs(x-132.)*.12) + .57*max(.0,1.-abs(x-146.)*.18);
    float width = mix((cut + spur * (3.1+grade*3.4)) * tip,.88,seal);
    float edge = abs(d) - width;
    float heatline = stroke(.74,edge-1.55,aa);
    float film = .42 + .41*sin(.31*x+.15*motion.x) + .16*sin(.72*d);
    float lower = step(.0,d);
    float opening_time = smoothstep(-.035,.028,stage_age);
    float alpha = smoothstep(90.,106.,x) * tip * max(opening_time,step(.5,pulse.x));
    float halo = exp(-abs(edge)*.2) * (.52 + .19*heat + .17*film);
    vec4 notch = vec4(RED,halo*(1.-seal));
    float plate = 1.-smoothstep(2.1+spur*4.,3.4+spur*4.+aa,edge);
    vec3 shade = mix(INK,vec3(.53,.17,.13),.19+.58*lower);
    notch = over(notch,vec4(shade,plate*(1.-seal)));
    vec3 bevel = lacquer(.39+.35*lower+.19*film,heatline*film,heat);
    notch = over(notch,vec4(bevel,(1.-smoothstep(1.7,2.4+aa,edge))*(1.-seal)));
    notch = over(notch,vec4(mix(vec3(.025,.002,.018),vec3(.21,.03,.058),seal),1.-smoothstep(-aa,aa,edge)));
    notch.a *= alpha;
    ink = over(ink,notch);
    vec3 flash = blade(p,d) * strength * tip;
    ink.rgb += flash;
    ink.a = max(ink.a,min(1.,flash.r));
  }
  // Frame-only mode also accommodates a replacement painting.
  if (frame_only && p.y < 20. && p.y > -153.) {
    ink.a *= smoothstep(115.,123.,x);
  }
  COLOR *= ink;
}
