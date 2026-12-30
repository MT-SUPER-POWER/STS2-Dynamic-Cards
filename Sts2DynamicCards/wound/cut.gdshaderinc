// All distances are local to the 300 x 422 card. Copies share materials,
// never clocks, touch locations, draw stages or spring state.
instance uniform vec4 pulse;   // depth, heartbeat, pain, closure
instance uniform vec4 motion;  // time, slash age, inertia (x, y)
instance uniform vec4 contact; // touch x, event age, local touch flag, phase offset
const vec3 INK = vec3(.064,.003,.033);
const vec3 WINE = vec3(.36,.006,.055);
const vec3 RED = vec3(.98,.05,.025);
const vec3 GOLD = vec3(1.,.60,.065);
const vec3 HOT = vec3(1.,.91,.59);

float distance_to_cut(vec2 p) {
  return p.y + 79.5 - .578 * p.x;
}

float window_at(float t, float start, float peak, float end) {
  return smoothstep(start, peak, t) * (1. - smoothstep(peak, end, t));
}

float impact() {
  return pulse.z + .82 * window_at(motion.y, .05, .19, .48);
}

// A poke starts exactly where the cursor crossed the cut. A damage pulse
// travels outwards from the two drops, reaching both torn ends together.
float shock(float x) {
  float r = abs(x - contact.x);
  float age = contact.y - r * .00064;
  return window_at(age, -.03, .045, .285) * mix(1., exp(-r * .014), contact.z);
}

// A narrow leading edge with two bands of afterimage.
vec3 blade(vec2 p, float d) {
  float behind = motion.y * 2520. - 251. - p.x;
  float tail = smoothstep(-12., 6., behind) * (1. - smoothstep(35., 290., behind));
  float core = 1. - smoothstep(.18, 2.95, abs(d) + abs(behind - 20.) * .012);
  return tail * (vec3(1.95,1.78,1.41) * core + vec3(1.6,.32,.046) * exp(-abs(d) * .16));
}
