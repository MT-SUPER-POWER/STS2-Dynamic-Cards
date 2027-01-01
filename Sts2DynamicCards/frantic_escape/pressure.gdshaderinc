// Distance along the card border starts at bottom centre. Values
// wrap at the top, including when the gust crosses between two corners.
uniform vec4 pulse; // source, distance travelled, strength, ambient crest
uniform vec2 pull; // lift and signed horizontal displacement

uniform vec4 grasp; // left and right grip, then their individual recoil
const float LEFT_CATCH = -328.;
const float RIGHT_CATCH = 432.;

float arc_distance(float s, float origin) {
  return abs(mod(s-origin+690.,1380.)-690.);
}

float pressure_wave(float s) {
  float delta = arc_distance(s,pulse.x)-pulse.y;
  return pulse.z*(1.-smoothstep(0.,delta < 0. ? 199. : 96.,abs(delta)));
}

float passing_crest(float s) {
  float lead = arc_distance(s,pulse.w);
  float echo = arc_distance(s,pulse.w+690.);
  return 1.-smoothstep(0.,194.,lead)+.74*(1.-smoothstep(0.,161.,echo));
}

// Keep the lower passage light enough for the tether and teeth to read.
float foot(float s) {
  return 1.-smoothstep(96.,224.,arc_distance(s,0.));
}

// Sand piles up against the leading side of a finger. The same pocket
// opens outwards on release, taking the local grit and stones with it.
vec2 contact_at(float s) {
  vec2 span = vec2(arc_distance(s,LEFT_CATCH),arc_distance(s,RIGHT_CATCH));
  vec2 weight = 1.-smoothstep(vec2(0.),vec2(78.),span);
  return vec2(dot(weight,grasp.xy),dot(weight,grasp.zw));
}

// The heel tugs the right shoulder while the left catches below the
// picture. Grains streaming off each joint follow its actual motion.
float grip_slide(float side, float t) {
  float brace = passing_crest(side < 0. ? LEFT_CATCH : RIGHT_CATCH);
  float tension = pull.x * (.76 - .24*side*pull.y);
  float hold = side < 0. ? grasp.x : grasp.y;
  return 6.*sin(t*2.57+side*1.3)+22.*tension-8.*brace+28.*(1.-hold);
}

float grip_height(float side, float t) {
  float y = side < 0. ? 3. : -62.;
  return y+grip_slide(side,t)*.55+3.*sin(t*4.+side);
}
