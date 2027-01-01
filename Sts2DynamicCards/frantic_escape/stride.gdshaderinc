// All pivots are in the original 1000x760 portrait. Undo the knee rotation
// first and the ankle rotation second to sample the painted boot rigidly.
vec2 turn_about(vec2 p, vec2 pivot, float a) {
  vec2 d = p - pivot;
  return pivot + vec2(d.x*cos(a) + d.y*sin(a), d.y*cos(a) - d.x*sin(a));
}

vec2 stride(vec2 p) {
  float weight = smoothstep(316.,470.,p.x) * smoothstep(35.,262.,p.y);
  weight *= 1. - smoothstep(365.,420.,p.y) * (1.-smoothstep(402.,484.,p.x));
  vec2 knee = vec2(431.,298.);
  vec2 ankle = vec2(737.,400.);
  vec2 shift = tension * vec2(4.,12.) + push * vec2(13.,-5.) - flight * vec2(36.,23.);
  float entry = stride_cue.y;
  float step_down = stride_cue.x;
  float kick_up = smoothstep(.0,.29,entry)*(1.-smoothstep(.29,.69,entry));
  shift += vec2(13.*stride_cue.z+6.*step_down,11.*step_down-17.*kick_up);
  vec2 q = p - shift * weight;
  float lower = smoothstep(376.,543.,q.x) * smoothstep(216.,293.,q.y);
  q = turn_about(q,knee,lower*(.051*tension + .011*push - .132*flight + .025*step_down - .047*kick_up));
  float toe = smoothstep(624.,744.,q.x + .34*(q.y - 400.));
  return turn_about(q,ankle,toe*(.021*tension - .125*push - .14*flight - .055*step_down + .061*kick_up));
}

// Separate the blue cloth, ink outline and gold heel from red terrain.
// Keep the cast shadow on the slope as the heel leaves it.
float runner(vec2 p, vec3 color) {
  float edge = max(smoothstep(.023,.050,color.g), 1.-smoothstep(.16,.27,color.r));
  float tail = 650. - .22*max(0.,p.x-676.);
  if (p.y > 590.) {
    float black = (1. - smoothstep(.018,.07,color.r)) * (1. - smoothstep(tail-1.,tail,p.y));
    edge = max(black, smoothstep(.002,.028,color.g));
  }
  return edge;
}

// Continue the red strata across the space uncovered by the moving leg.
// Match the notched ridge on the right and the two edges of the lit ledge.
vec3 slope(vec2 p) {
  float x = p.x;
  float horizon = 367. + 23.*smoothstep(480.,794.,x) - .35*clamp(x-832.,0.,25.);
  horizon -= .94*clamp(x-857.,0.,29.) - 18.*smoothstep(886.,890.,x) + .66*max(0.,x-908.);
  float back = 420. + .19*clamp(x-484.,0.,188.) + .071*max(0.,x-672.);
  float front = 535. + .164*min(143.,x-568.) - .325*max(0.,x-792.);
  float light = smoothstep(back-1.,back+1.,p.y) * (1.-smoothstep(front-1.,front+1.,p.y));
  vec2 d = p - vec2(480.,420.);
  float red = 94. + dot(d,vec2(.061,-.073));
  float ledge = 158. + dot(d,vec2(.12,-.17));
  vec3 ground = vec3(mix(red,ledge,light),0.,1.+.016*d.x+light*(9.+.017*d.x)) / 255.;
  float sky_red = 202. + dot(p-vec2(604.,260.),vec2(.096,-.13));
  vec3 sky = vec3(sky_red,0.,11.+.025*(x-604.)) / 255.;
  return mix(sky,ground,smoothstep(horizon-1.,horizon+1.,p.y));
}

float plate_mask(vec2 p) {
  float start = 323. + 103.*smoothstep(337.,400.,p.y) + 123.*smoothstep(421.,558.,p.y);
  float area = smoothstep(start,start+34.,p.x) * smoothstep(36.,86.,p.y);
  area *= 1.-smoothstep(884.,984.,p.x) * (1. - smoothstep(306.,337.,p.y));
  float tail = 651. - .24*max(0.,p.x-676.);
  return area * (1. - smoothstep(tail-1.,tail+4.,p.y));
}

vec3 push_off(vec3 ink, vec2 p, float ground) {
  // A short contact patch, followed by a hot, narrow scrape down the slope.
  vec2 v = p - vec2(823.,609.);
  float along = v.x + .29*v.y;
  float height = abs(v.y - .29*v.x);
  float contact = 1. - smoothstep(.22,1.,length(vec2(along/119.,height/27.)));
  ink *= 1. - .71*contact*ground*min(1.,tension);
  float lengthwise = 1. - smoothstep(.0,1.,abs(along-19.)/140.);
  float scrape = 1. - smoothstep(1.,2.+13.*lengthwise,height);
  float time = max(0.,release_age-.038);
  float shock = smoothstep(0.,.025,time) * (1.-smoothstep(.10,.34,time));
  if (shock == 0.) return ink;
  vec2 origin = vec2(820.,605.);
  vec2 spray = p - origin;
  float extent = 22. + 196.*(1.-exp(-16.*time));
  float t = spray.x / extent;
  float fall = spray.y - .31*spray.x;
  float rake = stratum(vec2(spray.x,fall),692.,14.,time);
  if (t > 0. && t < 1.) {
    float plume = 1. - smoothstep(.04,.84,abs(fall)/(21.+spray.x));
    float grit = noise(spray * vec2(.021,.058) - time * vec2(8.,6.));
    float dust = smoothstep(.22,.87,grit*plume);
    float strength = (1.-smoothstep(.50,1.,t)) * smoothstep(.0,.12,t);
    ink = mix(ink,vec3(1.,.51,.064),shock*strength*clamp(dust + .8*rake*plume,0.,1.));
  }
  return mix(ink,vec3(1.,.62,.095),.65*kick*lengthwise*scrape*ground);
}
