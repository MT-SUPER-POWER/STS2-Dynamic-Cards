#include "res://Sts2DynamicCards/soot/scorch.gdshaderinc"

uniform sampler2D cloud : repeat_enable, filter_linear;
uniform float elapsed;
uniform float variant;

float field(vec2 q) {
  return textureLod(cloud,q+vec2(.072,.11)*variant,0.).r;
}

// Time-of-arrival in seconds. Flame climbs the paper grain faster than
// it spreads across it. Once a hole has opened its centre stays clear.
float front(vec2 p, float fine) {
  float big = field(p*vec2(.009,.007));
  float small = field(p*.038);
  float grain = (big-.5)*.091+(small-.5)*.032+(fine-.5)*.008;
  vec2 wick = p - vec2(-14.5,-86.);
  float core = length(wick*vec2(1.,.84));
  float first = .178+.00205*core;
  float coal = coal_distance(p);
  float pins = .258+.00233*coal + .045*field(p*.0049);
  float edge = min(147.-abs(p.x),207.-abs(p.y));
  float rush = .386+.00165*max(0.,edge);
  // An uneven run of tiny perforations ahead of the advancing rim.
  float holes = min(length(p-vec2(-79.,-39.)),length(p-vec2(70.,-103.))+.9);
  holes = min(holes,min(length(p-vec2(54.,57.)),length(p-vec2(-94.,115.)))+24.);
  pins = min(pins,.285+.00255*holes);
  float when = min(first,min(pins,rush));
  float damage = smoothstep(1.,32.,min(core,coal));
  return when + grain*mix(.12,1.,damage);
}
