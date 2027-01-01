shader_type canvas_item;
render_mode unshaded;

#include "res://Sts2DynamicCards/frantic_escape/current.gdshaderinc"

varying vec4 tint;

void vertex() {
  tint = COLOR;
}

float hash(vec2 p) {
  vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}

// Both columns wrap on the same cell at the top of the card, even while
// the field is travelling. Interpolate in the moving frame of the sand.
float sand_noise(float distance, float across, float cells) {
  vec2 p = vec2(distance * (cells / 1380.), across);
  vec2 i = floor(p);
  i.x = mod(i.x,cells);
  vec2 next = vec2(mod(i.x+1.,cells),i.y);
  vec2 f = fract(p);
  f = f*f*(3. - 2.*f);
  vec2 up = vec2(0.,1.);
  return mix(mix(hash(i),hash(next),f.x),mix(hash(i+up),hash(next+up),f.x),f.y);
}

// Unroll the rounded bevel into distance along the edge and distance from
// the edge. Zero is bottom centre. Loose stones use the same path in Sand.
float perimeter(vec2 p) {
  vec2 q = abs(p) - vec2(120., 181.);
  float s;
  if (q.x <= 0.) {
    s = abs(p.x);
  } else if (q.y <= 0.) {
    s = 345. - abs(p.y);
  } else {
    s = 120. + (88. / PI) * atan(q.x, q.y);
  }
  if (p.y < 0.) s = 690. - s;
  return p.x < 0. ? -s : s;
}

const vec3 UMBER = vec3(.24, .065, .058);
const vec3 RUST = vec3(.65, .235, .043);
const vec3 AMBER = vec3(1., .65, .105);
const vec3 HONEY = vec3(1., .866, .51);

vec4 over_sand(vec4 base, vec3 color, float coverage) {
  float a = base.a + (1.-base.a)*coverage;
  return vec4(mix(base.rgb,color,coverage/max(a,.0001)),a);
}

// A travelling pocket lifts dust off the bed. Its broken leading edge
// thins into separated wisps while the heavier grains stay near the rim.
vec4 dust_cloud(vec4 bed, vec4 puff, float s, float d, float height, float grain) {
  if (d <= 0. || puff.z < .001) return bed;
  // Lofted dust lags the faster surface rush, leaving room for a gap
  // between the leading edge and the trailing wisps.
  float direction = sign(puff.w);
  float force = gust_at(puff,s + direction*1.92*d);
  if (force < .001) return bed;
  float age = abs(puff.w);
  float reach = 19. + 26.*force;
  float t = (d - height - age*24.)/reach;
  if (t < -.5 || t > 1.35) return bed;
  float u = s + direction*(d*(1.22+age) - 131.*travel);
  float v = d - 36.*age;
  float swirl = sand_noise(u,v*.081,25.);
  float fine = sand_noise(u+24.*swirl,v*.18+swirl,73.);
  float dust = .57*swirl + .43*fine;
  float plume = smoothstep(.20,.71,dust-.13*t);
  float edge = 1.-smoothstep(.26,1.23,t+.60*(.58-dust));
  float gap = smoothstep(-.42,.18,t+.60*(dust-.5));
  // The finest flecks leave the surface and drift with the rising air.
  float airborne = sand_noise(s-direction*23.*travel+.64*v+.53*fine, v*1.36+.32*swirl, 2027.);
  float fleck = clamp(.5 + .79*(grain-.5) + .68*(airborne-.5),0.,1.);
  float alpha = force*edge*gap*plume*(.24+.62*smoothstep(.50,.88,fleck));
  alpha *= smoothstep(-.50,-.24,t) * (1.-smoothstep(1.,1.35,t));
  alpha *= 1.-smoothstep(49.,71.,d);
  vec3 ochre = mix(vec3(.52,.21,.054),HONEY,.56*dust+.35*fleck);
  return over_sand(bed,ochre,alpha);
}

vec4 wind(vec2 p, float d, float s, float pixel) {
  vec2 layer = layer_at(s);
  float bend = layer.y;
  float gust = min(1.35, gust_at(front,s) + gust_at(eddy,s));
  float crest = smoothstep(.08,.92,layer.x);
  float depth = .42 + .58 * danger;
  float radius = 1. + 2.8*bend + 11.*depth*crest*crest + 6.*gust;
  float base = foot(s);
  float crest_light = passing_crest(s);
  float impact = pressure_wave(s);
  float crosswind = sin(s*TAU/1380.)*pull.y;
  float stretch = pull.x * (1.-base);
  float width_scale = mix(.90,.46,base);
  float x = (d-3.*crosswind)/width_scale;
  if (x < -22. || x > 74.) return vec4(0.);
  float t = s - travel*91. - bed_shift;
  float ripple = sand_noise(t,x*.21,26.);
  float grit = sand_noise(t,x*.67+ripple,87.);
  // The ridge travels faster than the individual grains it passes over.
  // Keep the fine layer on a slower current and filter it at hand scale.
  float small = smoothstep(.52,1.36,pixel);
  float drift = mix(phase,travel,.45);
  float sweep = sand_noise(s-drift*19.,x*.92+.22*ripple,1348.);
  float fine = sand_noise(s-drift*9.,x*1.63+.22*grit,2368.);
  float grain = .52 + mix(.60,1.15,small)*(sweep-.5) + mix(1.14,.46,small)*(fine-.5);
  grain = clamp(grain,0.,1.);
  float z = x - radius - 4. * (ripple - .5);
  float width = 2.8 + depth*(2.5 + 9.5*crest + 7.5*crest*crest) + 6.*gust;
  float streak = 1. - abs(z) / width + .46*(grit - .67) + .29*(ripple - .55);
  float powder = smoothstep(-.68,.6,streak) * (.15 + .81*smoothstep(.65-.038*small,1.,grain));
  float body = smoothstep(.11,.98,streak) * (.27 + .42*grain + .3*grit);
  // Inner lip grazes the silver edge. Its crest is lit only in broken
  // slivers, and the wider wake can peel away from it at the corners.
  float lip = x + 3. + 1.9*bend + 2.6*(ripple-.5);
  float shell = (1. - smoothstep(.45,4.7 + 3.*depth,abs(lip))) * (.3 + .7*crest) * (.65 + .43*grit);
  float blur = .32*small;
  float glint = (1. - smoothstep(.05,1.22+blur,abs(lip+1.6))) * (1.27/(1.27+blur));
  glint *= smoothstep(.28,.72,ripple + .32*crest);
  float line = x - radius * 1.6 - 6.*(ripple-.5) - 4.;
  float silk = (1. - smoothstep(.1,1.5 + depth,abs(line))) * smoothstep(.41,.86,crest) * grain;
  silk *= smoothstep(.18,.75,grit+.25*gust);
  glint *= .48+.52*smoothstep(.16,.78,grit);
  vec3 sand = mix(RUST, AMBER, smoothstep(-.43,.61,z/width + .66*grit));
  sand = mix(sand, HONEY, .7 * smoothstep(.56,.9,grit + .16*grain));
  vec3 patina = mix(UMBER,AMBER,smoothstep(-4.,1.,lip+2.*grain));
  sand = mix(sand,patina,shell);
  sand = mix(sand,HONEY,max(glint,silk));
  float a = max(max(powder,body) * (.66 + .34*danger), max(shell, max(silk,glint)));
  a *= smoothstep(-19.,-8.,d) * (1. - smoothstep(48.,73.,d));
  vec4 bed = dust_cloud(vec4(sand,a),front,s,d,radius,grain);
  bed = dust_cloud(bed,eddy,s,d,radius,grain);
  bed.a *= mix(.78,.47,base);
  bed.rgb = mix(bed.rgb,vec3(.70,.47,.26),.21);

  // The long windward slope narrows to a bright edge. A shorter,
  // darker slip face lets the wave read over the arena's gold sandfall.
  float arc = s * TAU/1380.;
  vec2 grip = contact_at(s);
  float billow = sin(5.*arc-3.1*phase)+.38*sin(12.*arc-4.9*phase);
  float trail = cos(3.*arc-2.3*phase+.52*billow);
  float swirl = sin(2.*arc-pulse.w*(2.*TAU/1380.)+.50*trail);
  float breakaway = min(1.,impact+grip.y);
  float rush = max(crest_light,breakaway);
  float cut = 1.-.51*base;
  float shoulder = .5+.5*cos(4.*arc-2.08*phase+.35*billow);
  float caught = grip.x*(1.-smoothstep(8.,42.,d));
  float top = 1.-smoothstep(109.,218.,arc_distance(s,690.));
  float ridge = (4.+2.*danger+4.9*billow+7.*swirl+7.5*rush+3.*stretch-6.*grip.x);
  ridge += 11.*breakaway+3.*ripple+4.*top;
  // Staggered strokes cross the bevel. Their ends fray into grains;
  // the thin foot passes beneath the card without obscuring the maw.
  float crown = (1.6+3.*shoulder+6.*rush+1.5*danger)*cut*(1.-.48*grip.x);
  float ray = x-ridge + (ripple-.5)*4.6 + 2.*(grit-.5);
  float f = ray/crown;
  float strand = sin(f*7.1+grit*1.3+billow*.7);
  float space = smoothstep(.11,.82,.03+.43*shoulder+.85*rush+.26*bend+.19*crest);
  float cover = min(1.,mix(.18,1.,space)*(.74+.21*danger)*(.82+.28*grain)+.16*top);
  float outline = 1.-smoothstep(.93,1.37+pixel*.08,abs(f+.09));
  float dune = 1.-smoothstep(.59,1.02,abs(f)+.44*(grit-.5)+.37*(grain-.5));
  float shelf = smoothstep(-.53,-.16,f+.26*grit);
  float sun = smoothstep(.28,.57,f+.27*grain);
  vec3 paint = mix(vec3(.52,.241,.083),vec3(.92,.565,.197),shelf);
  paint = mix(paint,vec3(1.,.833,.45),sun);
  paint += (.071*strand+.15*(grain-.5)+.068*trail)*vec3(1.,1.,.59);
  float line_light = 1.-smoothstep(.2,1.25+.59*pixel,abs(ray-.44*crown));
  paint = mix(paint,vec3(1.,.96,.69),line_light*(.32+.58*rush));
  bed = over_sand(bed,vec3(.209,.106,.073),.68*outline*cover);
  bed = over_sand(bed,paint,dune*cover);

  // A second current folds across the first and slips under the two
  // catches. It is broken into small illuminated streaks by the ripples.
  float trace = x-2.4+3.9*billow+4.6*trail+3.5*swirl-3.*rush+2.*(ripple-.5);
  float thread = 1.-smoothstep(.16,1.42+1.6*depth+.39*pixel,abs(trace));
  float thread_gold = smoothstep(-1.3,1.1,trace+1.8*grain);
  vec3 silk_ink = mix(vec3(.53,.205,.052),vec3(1.,.9,.53),thread_gold);
  bed = over_sand(bed,silk_ink,thread*(.36+.47*smoothstep(.2,.7,grit+.27*rush)));
  float tongue = x-ridge-7.-crown+5.8*trail+6.*billow;
  float tuft = (1.-smoothstep(.2,1.24+2.11*rush,abs(tongue+1.7*(grit-.5))))*rush;
  bed = over_sand(bed,HONEY,tuft*(.27+.58*grain));
  float flash = breakaway*(1.-smoothstep(.0,22.,abs(d-6.)))*(.47+.5*grain);
  bed = over_sand(bed,vec3(1.,.81,.35),flash);
  // The front of the sand moves just outside the playable outline.
  float label = max(clear_of_title(p),smoothstep(148.,163.,abs(p.x)));
  bed.a *= label*smoothstep(28.,35.,length(p-medallion));
  bed.a *= 1.-.78*(grip.x-caught);
  return bed;
}

void fragment() {
  vec2 p = (UV - .5) * vec2(448.,608.);
  float pixel = length(dFdx(p));
  vec2 q = abs(p) - vec2(120.,181.);
  float d = length(max(q,vec2(0.))) + min(max(q.x,q.y),0.) - 28.;
  if (d < -19. || d > 73.) discard;
  COLOR = wind(p,d,perimeter(p),pixel) * tint;
}
