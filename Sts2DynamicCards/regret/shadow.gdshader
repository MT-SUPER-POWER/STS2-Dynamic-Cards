shader_type canvas_item;
render_mode unshaded;

uniform vec3 motion;
uniform bool art_only;
uniform bool frame_only;
varying vec2 position;

void vertex() {
  // VERTEX holds the waist wrap, CUSTOM0 the heel and shoulder poses.
  float wrap = smoothstep(0.,.5,motion.y);
  float close = smoothstep(.5,1.,motion.y);
  VERTEX = mix(mix(CUSTOM0.xy,VERTEX,wrap),CUSTOM0.zw,close);
  // Both edges travel together. The tips move most, the waist hardly moves.
  float still = smoothstep(18.,118.,abs(VERTEX.x));
  float flow = motion.x * 1.67 + UV.x * 5.6 + VERTEX.x * .013;
  float sway = still * (1. - .78 * motion.y);
  VERTEX.y += 5.6 * sin(flow) * sway;
  VERTEX.x += 3.9 * cos(flow * .73) * sway;
  VERTEX.y += (1. - still) * motion.z * .78 * (1. - smoothstep(-38.,8.,VERTEX.y));
  position = VERTEX;
}

void fragment() {
  // A cool reflected edge on one side of an otherwise black silhouette.
  float width = fwidth(UV.y);
  float aa = clamp(width, .008, .9);
  float edge = (1. - smoothstep(1. - aa, 1., abs(UV.y))) * (1. - smoothstep(1.,5.,width));
  float rim = .25 + .1 * sin(UV.x * 7.1);
  float shine = 1. - smoothstep(rim, rim + aa, UV.y + 1.);
  float glint = .78 + .22 * sin(UV.x * 7.1 - motion.x * 1.85);
  vec3 ink = mix(vec3(.016,.024,.042), vec3(.30,.52,.69) * glint, shine);
  vec2 d = abs(position + vec2(0.,73.)) - vec2(119.,88.);
  if (art_only && max(d.x,d.y) > 0.) discard;
  if (frame_only) edge *= smoothstep(0.,9.,max(d.x,d.y));
  COLOR *= vec4(ink,edge);
}
