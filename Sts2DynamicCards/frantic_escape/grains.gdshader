shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/frantic_escape/current.gdshaderinc"

uniform bool join_art;
const float FILTER = .68;
varying vec2 local;
varying vec2 size_px;

void vertex() {
  float seed = INSTANCE_CUSTOM.x;
  float grain = INSTANCE_CUSTOM.w;
  float drift = INSTANCE_CUSTOM.y;
  float speed = INSTANCE_CUSTOM.z;
  float strength = storm.y;
  int lane = INSTANCE_ID%3;
  float u = fract(drift+storm.x*speed);
  vec4 gust = gusts[lane];
  float height = lane_height(lane);
  float x = mix(-252.,252.,u);
  float force = gust_at(gust,x);
  // Suspended fines drift through the gust. Larger grains skip once
  // close to the sand and slow down at the end of their flight.
  float skip = sin(PI*u);
  float y = height + .7*gust.y + (29.+strength*12.)*sin(seed*4.);
  y -= x*.115+skip*(grain*8.+force*13.);
  y += 3.*sin(phase*3.2+seed)+4.*pull.x;
  vec2 p = vec2(x-14.*pull.y,y);
  float fade = (.34+.65*force)*(.70+.39*strength);
  if (lane==2) fade *= .58*(1.-pull.x*.54);
  if (INSTANCE_ID%5==2) {
    float caught = gust_at(gusts[0],-135.);
    p = vec2(-153.+u*176.,21.+10.*sin(seed*7.)-(19.+24.*caught)*skip);
    fade = sin(PI*u)*(.50+.38*caught)*(.55+.55*strength);
  }
  if (join_art && INSTANCE_ID%11==0) {
    float step_down = pulse.w;
    p = vec2(81.+u*130.,-17.-18.*u+sin(seed*6.)*21.*skip);
    fade = step_down*skip;
  }
  fade *= readable(p,join_art)*margin(p);
  fade *= smoothstep(.0,.13,u)*(1.-smoothstep(.8,1.,u));
  COLOR.a *= fade*(.73+.27*sin(seed+phase*3.));
  float scale = max(.1,length((CANVAS_MATRIX*MODEL_MATRIX)[0].xy));
  float radius = (.65+.64*grain+.27*strength)*scale;
  size_px = radius*vec2(1.1+.94*force+.77*strength,.82);
  local = (UV*2.-1.)*(size_px+FILTER);
  vec2 flow = normalize(vec2(1.,-.115-.23*cos(PI*u)*grain));
  VERTEX = p+(flow*local.x+vec2(-flow.y,flow.x)*local.y)/scale;
}

void fragment() {
  vec2 overlap = clamp(size_px+FILTER-abs(local),vec2(0.),2.*min(vec2(FILTER),size_px));
  vec2 coverage = overlap/(2.*FILTER);
  vec2 q = local/max(vec2(.1),size_px);
  float point = 1.-smoothstep(.42,1.68,dot(q,q)*.77);
  COLOR.a *= coverage.x*coverage.y*(.36+.64*point);
}
