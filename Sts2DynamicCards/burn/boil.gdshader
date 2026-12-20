shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float surge;
uniform float wave;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

// The blister swells slowly then subsides quickly. The outer contour stays put.
vec2 blister(vec2 p, vec2 center, vec2 size, float beat) {
  vec2 d = p - center;
  float r = length(d / size);
  float cycle = fract(beat);
  float rise = smoothstep(0., .78, cycle) - smoothstep(.78, 1., cycle);
  float volume = .32 * (rise - .40) + .20 * surge;
  return d * (1. - smoothstep(.33, 1.36, r)) * volume;
}

void fragment() {
  vec2 size = vec2(250., 190.);
  vec2 p = UV * size;
  vec2 d = p - vec2(93., 93.);
  float radius = length(d);
  vec2 shift = blister(p,vec2(86.,76.),vec2(30.,26.),phase * .51);
  shift += blister(p,vec2(108.,114.),vec2(25.,22.),phase * .56 + .49);
  shift += blister(p,vec2(73.,120.),vec2(17.,14.),phase * .72 + .19);
  shift += blister(p,vec2(145.,94.),vec2(16.,16.),phase * .64 + .32);
  shift += blister(p,vec2(125.,76.),vec2(14.,14.),phase * .79 + .60);
  shift += blister(p,vec2(167.,54.),vec2(19.,13.),phase * .61 + .78);
  float front = radius - wave * 147.;
  float shock = exp(-.007 * front * front) * surge;
  float flow = sin(p.y * .15 + phase * 4.4 + sin(p.x * .11 - phase * 2.));
  shift.x += flow * (1.1 + surge * 1.8);
  shift.y += sin(p.x * .12 + phase * 3.) * .85;
  shift += d * shock * .14;
  vec3 ink = texture(TEXTURE, (p - shift) / size).rgb;
  float hot = smoothstep(.04,.42,ink.r - ink.b);
  float pulse = .5 + .5 * sin(radius * .13 - phase * 4. + flow * .42);
  ink += vec3(.21,.105,.008) * hot * (pulse + surge * 1.48);
  ink += vec3(.23,.045,.004) * exp(-radius * .015) * (1. + surge);
  ink += vec3(.88,.38,.07) * shock;
  ink += vec3(.22,.14,.01) * smoothstep(.54,.89,ink.g) * surge;
  COLOR = vec4(ink,1.) * tint;
}
