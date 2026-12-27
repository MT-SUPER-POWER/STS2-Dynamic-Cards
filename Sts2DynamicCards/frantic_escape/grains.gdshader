shader_type canvas_item;
render_mode unshaded;

#include "res://Sts2DynamicCards/frantic_escape/current.gdshaderinc"

// Same rounded path as Sand.edge_point for the larger stones.
vec2 edge_point(float distance, float offset) {
  float s = mod(distance + 690.,1380.) - 690.;
  float u = min(abs(s),690. - abs(s));
  vec2 side = vec2(s < 0. ? -1. : 1., abs(s) > 345. ? -1. : 1.);
  if (u <= 120.) return side * vec2(u,209.+offset);
  if (u >= 164.) return side * vec2(148.+offset,345.-u);
  float a = (u-120.) * PI/88.;
  return side * (vec2(120.,181.) + (28.+offset)*vec2(sin(a),cos(a)));
}

const float FILTER = .68;
varying vec2 local;
varying float size_px;

void vertex() {
  float seed = INSTANCE_CUSTOM.x;
  float s = INSTANCE_CUSTOM.y + travel * INSTANCE_CUSTOM.z;
  float grain = INSTANCE_CUSTOM.w;
  float arc = s * TAU / 1380.;
  // Fine grains are carried higher and stay airborne behind the front.
  float lag = 53.*(1.-grain);
  float gust = gust_at(front,s+lag) + gust_at(eddy,s+lag);
  float spray = smoothstep(.25,1.,grain) * (.53 + .47*sin(travel*1.8 + 4.*arc + seed));
  float lift = gust * (9.+34.*(1.-grain)) * (.78+.22*cos(3.*seed+phase*6.));
  vec2 p = edge_point(s,-4. + 5.*bend_at(arc) + 8.*grain + spray*(16.+13.*danger) + lift);
  float fade = clear_of_title(p) * smoothstep(30.,39.,length(p-medallion));
  fade *= 1.-smoothstep(205.,224.,abs(p.x));
  COLOR.a *= fade * (.68 + .32*cos(seed + phase*2.2));

  // Rotate the diamond into a square. Its half-width and the filter
  // margin are in screen pixels, including the card's zoom in the hand.
  float scale = max(.1,length((CANVAS_MATRIX * MODEL_MATRIX)[0].xy));
  size_px = (.52 + .83*grain) * .707107 * scale;
  local = (UV*2.-1.) * (size_px + FILTER);
  vec2 q = vec2(local.x-local.y,local.x+local.y) * vec2(1.,1.16) * (.707107 / scale);
  float a = seed + travel;
  VERTEX = p + q.x * vec2(cos(a),sin(a)) + q.y * vec2(-sin(a),cos(a));
}

void fragment() {
  // Integrate coverage on each axis. Even a grain narrower than one
  // pixel shares its light between neighbours while crossing the grid.
  vec2 overlap = clamp(vec2(size_px+FILTER)-abs(local),0.,2.*min(FILTER,size_px));
  vec2 coverage = overlap / (2.*FILTER);
  float shade = .86 - .14*clamp(local.y/size_px,-1.,1.);
  COLOR *= vec4(vec3(shade),coverage.x*coverage.y);
}
