// Depth, heartbeat, pain, closure. Each view supplies its own timing.
instance uniform vec4 pulse;
instance uniform vec4 motion; // clock, slash age, horizontal and vertical inertia
const vec3 RED = vec3(1.0, .072, .008);
const vec3 GOLD = vec3(1.0, .68, .09);

// Portrait is 250 x 190, centred at (0, -73) in card coordinates.
// Both ends and the mouse hit segment follow the painted slash.
float distance_to_cut(vec2 p) {
  return p.y + 79.5 - .578 * p.x;
}

float opening(float x) {
  float arrival = smoothstep(.0, .11, motion.y - (x + 174.) * .00048);
  float previous = max(0., pulse.x - .5);
  return mix(previous, pulse.x, arrival);
}

float impact() {
  return pulse.z + .87 * smoothstep(.04, .17, motion.y) * (1. - smoothstep(.17, .49, motion.y));
}

// A hot, fine leading edge with a much longer copper afterimage.
vec3 blade(vec2 p, float d) {
  float behind = motion.y * 1950. - 202. - p.x;
  float tail = smoothstep(-14., 4., behind) * (1. - smoothstep(0., 225., behind));
  float core = 1. - smoothstep(.3, 2.8, abs(d) + abs(behind - 14.) * .018);
  return tail * (vec3(1.65, 1.34, .93) * core + vec3(1.3, .32, .04) * exp(-abs(d) * .21));
}
