// Relative to the moving centre of the original quadratic pile flight.
// xy = end minus start, z = arc height coefficient, w = progress.
uniform vec4 pile_path;
uniform float split;

// A pane keeps its own place in the mirror as the cuts open. The forward
// corner takes the bend first. Trailing pieces follow the very same curve.
// The outer chips, flecks and solid glass share this coordinate system.
vec3 carry_glass(vec2 seat, vec2 seed, float loose) {
  float u = pile_path.w;
  vec2 delta = pile_path.xy;
  float bend = pile_path.z;
  vec2 start = normalize(delta - vec2(0.,bend));
  vec2 across = vec2(-start.y,start.x);
  vec2 noise = seed*2.-1.;
  float lead = dot(seat,start)/235.;
  float lane = dot(seat,across);
  float open = mix(smoothstep(.12*seed.x,1.,split),split,.44);
  float pull = (23.+19.*lead+5.*noise.x)*split*split*split;
  vec2 offset = seat + open*(seat*.117 + noise*(15.+loose*9.)) + start*pull;

  float turn = smoothstep(.0,.32,u);
  float order = clamp(.81*lead + .36*noise.x - .22*loose,-1.03,1.);
  float speed = length(delta+vec2(.0,bend*(2.*u-1.)));
  float span = mix(137.,231.,smoothstep(.0,.28,u));
  float shift = order*min(.195,span/speed);
  if (shift < .0) shift *= 1.-smoothstep(.84,1.,u);
  float v = clamp(u+shift,.0,1.);
  // Exact difference between the two arc samples, in local card units.
  vec2 along = (v-u)*(delta + vec2(.0,bend*(v+u-1.)));
  vec2 tangent = normalize(delta + vec2(.0,bend*(2.*v-1.)));
  vec2 side = vec2(-tangent.y,tangent.x);
  float width = (1.-.54*smoothstep(.19,.83,v))*(1.-smoothstep(.74,1.,v));
  float curve = sin(PI*v);
  float lateral = lane*.45 + 26.*noise.y - curve*(10.+31.*loose);
  vec2 position = mix(offset,along+side*lateral*width,turn);
  float size = 1.-.43*turn-.24*smoothstep(.31,.89,v);
  size *= 1.-smoothstep(.943,1.,v);
  return vec3(position,size);
}
