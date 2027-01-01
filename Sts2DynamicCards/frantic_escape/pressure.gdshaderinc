// Distance along the card border starts at bottom centre. Values
// wrap at the top, including when the gust crosses between two corners.
uniform vec4 pulse; // source, distance travelled, strength, ambient crest
uniform vec2 pull; // lift and signed horizontal displacement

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
