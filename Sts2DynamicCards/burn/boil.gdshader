shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float surge;
uniform float wave;
uniform vec2 beats;
varying vec4 tint;
varying vec4 blister_v0;
varying vec2 blister_v1;

float blister_vol(float beat) {
  float cycle = fract(beat);
  float rise = smoothstep(0., .78, cycle) - smoothstep(.78, 1., cycle);
  return .32 * (rise - .40) + .20 * surge;
}

void vertex() {
  tint = COLOR;
  blister_v0 = vec4(
    blister_vol(beats.x),
    blister_vol(beats.y),
    blister_vol(phase * .72 + .19),
    blister_vol(phase * .64 + .32)
  );
  blister_v1 = vec2(
    blister_vol(phase * .79 + .60),
    blister_vol(phase * .61 + .78)
  );
}

// The blister swells slowly then subsides quickly. The outer contour stays put.
vec2 blister(vec2 p, vec2 center, vec2 size, float volume) {
  vec2 d = p - center;
  float r = length(d / size);
  return d * (1. - smoothstep(.33, 1.36, r)) * volume;
}

void fragment() {
  vec2 size = vec2(250., 190.);
  vec2 p = UV * size;
  vec2 d = p - vec2(93., 93.);
  float radius = length(d);
  vec2 shift = blister(p,vec2(86.,76.),vec2(30.,26.),blister_v0.x);
  shift += blister(p,vec2(108.,114.),vec2(25.,22.),blister_v0.y);
  shift += blister(p,vec2(73.,120.),vec2(17.,14.),blister_v0.z);
  shift += blister(p,vec2(145.,94.),vec2(16.,16.),blister_v0.w);
  shift += blister(p,vec2(125.,76.),vec2(14.,14.),blister_v1.x);
  shift += blister(p,vec2(167.,54.),vec2(19.,13.),blister_v1.y);
  float front = radius - wave * 147.;
  float shock = exp(-.007 * front * front) * surge;
  float flow = sin(p.y * .15 + phase * 4.4 + sin(p.x * .11 - phase * 2.));
  shift.x += flow * (1.1 + surge * 1.8);
  shift.y += sin(p.x * .12 + phase * 3.) * .85;
  shift += d * shock * .14;
  vec3 ink = texture(TEXTURE, (p - shift) / size).rgb;
  float hot = smoothstep(.04,.42,ink.r - ink.b);
  float pulse = .5 + .5 * sin(radius * .13 - phase * 4. + flow * .42);
  // Preserve the dark seams between blisters even when they flare.
  float skin = smoothstep(.04,.63,ink.r);
  ink += vec3(.21,.105,.008) * hot * (pulse + surge * .88);
  ink += vec3(.23,.045,.004) * exp(-radius * .015) * (.8 + .56 * surge);
  ink += vec3(.79,.31,.045) * shock * (.38 + .62 * skin);
  // Only the green ground catches the light from the fire below.
  float ground = 1. - smoothstep(-.16,.23,ink.r - ink.g);
  float foot = smoothstep(112.,185.,p.y + flow * 5.);
  float glow = ground * (.095 + .13 * surge) * (.5 + .4 * pulse + 1.55 * foot);
  ink += vec3(1.,.19,.006) * glow;
  COLOR = vec4(ink,1.) * tint;
}
