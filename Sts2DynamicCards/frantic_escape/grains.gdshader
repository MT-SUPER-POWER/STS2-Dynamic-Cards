shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/frantic_escape/current.gdshaderinc"
#include "res://Sts2DynamicCards/frantic_escape/air_path.gdshaderinc"

uniform bool join_art;
uniform float scatter;
const float FILTER = .68;
varying vec2 local;
varying vec2 size_px;

void vertex() {
  float seed = INSTANCE_CUSTOM.x;
  float grain = INSTANCE_CUSTOM.w;
  float offset = INSTANCE_CUSTOM.y/1380.;
  float turn = storm.x/3.2+offset;
  float speed = INSTANCE_CUSTOM.z/79.;
  float strength = storm.y;
  float fine = sin(seed*11.+phase*3.8);
  vec2 p;
  vec2 flow = vec2(.964,-.266);
  float fade = 1.;
  float perspective = 1.;
  if (INSTANCE_ID%4!=0) {
    float lane = float((INSTANCE_ID/4)%4);
    float spread = (grain-.5)*(32.+28.*strength)+7.*fine;
    vec4 pos = air_path(turn*speed,lane,spread,scatter);
    p = pos.xy;
    vec2 tangent = air_path(turn*speed+.001,lane,spread,scatter).xy-p;
    flow = tangent/max(.001,length(tangent));
    p.y += 12.*sin(seed*4.+storm.x*3.1) + (grain-.5)*(11.+16.*strength);
    fade = lane_weight(lane);
    if (pos.z < 0.) fade *= smoothstep(0.,7.,card_edge(p))*.63;
    perspective = pos.w;
  } else {
    // Flatter crosswind threads the roots. Each grain has its own
    // start time and arc, so the stream carries on as the cost changes.
    float u = fract(turn*1.89*speed);
    float location = INSTANCE_CUSTOM.y+bed_shift+travel*75.;
    vec2 layer = layer_at(location);
    float gust = gust_at(front,location)+gust_at(eddy,location);
    float height = float((INSTANCE_ID/4)%3);
    float h = height==0. ? -185. : (height==1. ? 20. : 188.);
    p = vec2(mix(-236.,236.,u),h+sin(seed)*27.);
    p.y -= 65.*u+pull.x*17.+12.*sin(PI*u)+grain*13.;
    p.y += 7.*fine + 6.*layer.y - 11.*gust;
    fade = sin(u*PI)*(.29+.72*strength)*(.76+.45*layer.x+.28*gust);
  }
  p.x -= pull.y*8.;
  if (join_art && INSTANCE_ID%11==0) {
    float beat = (1.-smoothstep(0.,144.,arc_distance(pulse.w,362.)))*(1.-pull.x);
    float follow = max(beat,pressure_wave(362.));
    float u = fract(seed+phase*1.86);
    if (follow>.16) {
      p = mix(vec2(81.,-17.),vec2(175.,-52.+21.*grain),u);
      flow = normalize(vec2(1.,-.32+.33*cos(PI*u)));
      p.y += 19.*sin(PI*u)*sin(seed*11.);
      fade = smoothstep(.16,.59,follow)*sin(PI*u);
    } else fade *= 1.-smoothstep(.0,.16,follow);
  }
  fade *= air_window(p,medallion,join_art);
  fade *= 1.-smoothstep(213.,239.,abs(p.x));
  fade *= 1.-smoothstep(258.,290.,abs(p.y));
  COLOR.rgb = mix(COLOR.rgb,vec3(1.,.908,.63),.49*strength+.49*scatter);
  COLOR.a *= fade*(.78+.22*fine);
  float scale = max(.1,length((CANVAS_MATRIX * MODEL_MATRIX)[0].xy));
  // Streaks follow the projected tangent, especially on the near pass.
  float streak = smoothstep(.30,.95,grain)*(.45+strength+.64*scatter);
  float radius = (.50+.58*grain+.33*strength+.46*scatter)*scale*perspective;
  size_px = radius*vec2(1.+2.45*streak,1.-.31*streak);
  local = (UV*2.-1.)*(size_px+FILTER);
  VERTEX = p+(flow*local.x+vec2(-flow.y,flow.x)*local.y)/scale;
}

void fragment() {
  vec2 overlap = clamp(size_px+FILTER-abs(local),vec2(0.),2.*min(vec2(FILTER),size_px));
  vec2 coverage = overlap/(2.*FILTER);
  vec2 q = local/max(vec2(.1),size_px);
  float point = 1.-smoothstep(.42,1.68,dot(q,q)*.77);
  float shade = .88+.12*clamp(q.x,-1.,1.);
  COLOR *= vec4(vec3(shade),coverage.x*coverage.y*(.36+.64*point));
}
