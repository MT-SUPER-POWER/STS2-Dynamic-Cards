// The battlefield uses muted umber in shadow and buff sand in sunlight.
const vec3 UMBER = vec3(.363,.255,.157);
const vec3 OCHRE = vec3(.707,.525,.329);
const vec3 SUNLIT = vec3(.921,.773,.555);

uniform float phase;
uniform vec2 medallion;
uniform vec4 pulse; // origin x, event progress, strength, boot step
uniform vec2 pull;
uniform vec2 storm; // integrated time, strength from the visible cost
uniform vec4 gusts[3];
uniform float scatter;

float edge_distance(vec2 p) {
  vec2 q = abs(p)-vec2(120.,181.);
  return length(max(q,vec2(0.)))+min(max(q.x,q.y),0.)-28.;
}

float lane_height(int lane) {
  return lane==0 ? -19. : (lane==1 ? -199. : 182.);
}

float gust_at(vec4 gust, float x) {
  return gust.w*(1.-smoothstep(0.,179.*gust.z,abs(x-gust.x)));
}

float readable(vec2 p, bool art) {
  float side = smoothstep(103.,140.,abs(p.x));
  float text = smoothstep(39.,57.,p.y)*(1.-smoothstep(157.,184.,p.y));
  float banner = smoothstep(112.,137.,-p.y)*(1.-smoothstep(188.,213.,-p.y));
  float tag = (1.-smoothstep(21.,39.,abs(p.x)))*(1.-smoothstep(8.,20.,abs(p.y-28.)));
  float mask = 1.-max(max(text,banner)*(1.-side),tag);
  if (!art) mask *= max(smoothstep(125.,141.,abs(p.x)),smoothstep(113.,129.,abs(p.y+56.)));
  return mask*smoothstep(32.,48.,length(p-medallion));
}

float margin(vec2 p) {
  return (1.-smoothstep(169.,246.,abs(p.x)))*(1.-smoothstep(225.,287.,abs(p.y)));
}

float grit(vec2 q) {
  vec3 cell = fract(floor(q).xyx * vec3(.1031,.1030,.0973));
  cell += dot(cell,cell.yzx+33.33);
  return fract((cell.x+cell.y)*cell.z);
}
