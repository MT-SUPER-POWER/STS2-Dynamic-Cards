// Project three tilted rings and a higher, turbulent offshoot. Positive
// depth is in front of the painting. The same coordinates carry pieces
// of shale, the long strokes of sand and the loose grains between them.
vec4 air_path(float turn, float lane, float spread, float burst) {
  float speed = storm.y;
  float t = storm.x;
  float radius = 177.+14.*speed+spread + 38.*burst;
  float lift = -48.;
  float pitch = .294;
  float bank = -.31;
  if (lane == 1.) {
    radius -= 16.;
    lift = -182.;
    pitch = -.037;
    bank = -.168;
  } else if (lane == 2.) {
    radius -= 12.;
    lift = 130.;
    pitch = .123;
    bank = -.17;
  } else if (lane == 3.) {
    radius += 10.;
    lift = -88.;
    pitch = -.042;
    bank = -.33;
  }
  float shift = sin(t*1.6+lane*2.34);
  bank += (.028+.043*speed)*shift + .12*pull.y;
  pitch += .042*sin(t*2.1+lane) + pull.x*.065;
  float theta = turn*TAU;
  float r = radius+(5.+5.*speed)*sin(theta*3.+t*.84+lane);
  vec3 v = vec3(r*sin(theta),0.,r*cos(theta));
  v.yz = vec2(v.z*sin(pitch),v.z*cos(pitch));
  v.xy = mat2(vec2(cos(bank),sin(bank)),vec2(-sin(bank),cos(bank)))*v.xy;
  v.x -= pull.y*(9.+.064*v.z);
  v.y += lift+6.*shift+spread*.36 + (3.+7.*speed)*sin(2.*theta-t*1.4);
  v.y += burst*(v.y*.21+18.);
  float perspective = 940./(940.-v.z);
  return vec4(v.xy*perspective,v.z,perspective);
}

float card_edge(vec2 p) {
  vec2 q = abs(p)-vec2(120.,181.);
  return length(max(q,vec2(0.)))+min(max(q.x,q.y),0.)-28.;
}

// Keep the blue playable outline visible intermittently. Near passes
// skim the boot and the lower illustration, never the cost or rules.
float air_window(vec2 p, vec2 icon, bool art) {
  float side = smoothstep(105.,139.,abs(p.x));
  float rules = smoothstep(38.,62.,p.y)*(1.-smoothstep(161.,185.,p.y));
  float title = smoothstep(113.,143.,-p.y)*(1.-smoothstep(191.,213.,-p.y));
  float type_label = (1.-smoothstep(22.,44.,abs(p.x)))*(1.-smoothstep(8.,22.,abs(p.y-28.)));
  float open = 1.-max(max(rules,title)*(1.-side),type_label);
  // A moving veil can cross the contact, but the gold boot remains
  // legible during the anticipation and the kick.
  float heel = length((p-vec2(77.,-28.))/vec2(48.,44.));
  open *= .42+.58*smoothstep(.20,1.06,heel);
  if (!art) open *= max(smoothstep(122.,137.,abs(p.x)),smoothstep(113.,136.,abs(p.y+56.)));
  return open*smoothstep(33.,49.,distance(p,icon));
}

float lane_weight(float lane) {
  if (lane == 0.) return .68+.47*storm.y;
  if (lane == 1.) return .50+.64*storm.y;
  if (lane == 2.) return (.40+.45*storm.y)*(1.-.57*pull.x);
  return .76*smoothstep(.28,.93,storm.y);
}
