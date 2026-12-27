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

#include "res://Sts2DynamicCards/frantic_escape/gravel.gdshaderinc"

// A travelling pocket lifts dust off the bed. Its broken leading edge
// thins into separated wisps while the heavier grains stay near the rim.
vec4 dust_cloud(vec4 bed, float s, float d, float height, float grain) {
  if (d <= 0. || front.z + eddy.z < .001) return bed;
  // Lofted dust lags the faster surface rush, leaving room for a gap
  // between the leading edge and the trailing wisps.
  float upstream = s + 1.92*d;
  float lead = gust_at(front,upstream);
  float back = gust_at(eddy,upstream);
  float force = lead+back;
  if (force < .001) return bed;
  float age = (lead*front.w + back*eddy.w)/force;
  float reach = 19. + 26.*force;
  float t = (d - height - age*24.)/reach;
  if (t < -.5 || t > 1.35) return bed;
  float u = s - 131.*travel + d*(1.22+age);
  float v = d - 36.*age;
  float swirl = sand_noise(u,v*.081,25.);
  float fine = sand_noise(u+24.*swirl,v*.18+swirl,73.);
  float dust = .57*swirl + .43*fine;
  float plume = smoothstep(.20,.71,dust-.13*t);
  float edge = 1.-smoothstep(.26,1.23,t+.60*(.58-dust));
  float gap = smoothstep(-.42,.18,t+.60*(dust-.5));
  // The finest flecks leave the surface and drift with the rising air.
  float airborne = sand_noise(s-23.*travel+.64*v+.53*fine, v*1.36+.32*swirl, 2027.);
  float fleck = clamp(.5 + .79*(grain-.5) + .68*(airborne-.5),0.,1.);
  float alpha = force*edge*gap*plume*(.24+.62*smoothstep(.50,.88,fleck));
  alpha *= smoothstep(-.50,-.24,t) * (1.-smoothstep(1.,1.35,t));
  alpha *= 1.-smoothstep(49.,71.,d);
  vec3 ochre = mix(vec3(.52,.21,.054),HONEY,.56*dust+.35*fleck);
  return over_sand(bed,ochre,alpha);
}

vec4 wind(vec2 p, float d, float s, float pixel) {
  float arc = s * (TAU / 1380.);
  float bend = bend_at(arc);
  float lead = gust_at(front,s);
  float back = gust_at(eddy,s);
  float gust = lead+back;
  float crest = .5 + .5 * sin(arc * 3. - travel * .97 + bend * .62);
  float corner = smoothstep(99.,142.,abs(p.x)) * smoothstep(116.,182.,abs(p.y));
  float foot = smoothstep(122.,201.,p.y);
  float depth = .42 + .58 * danger;
  float surge = crest * crest * (.6 + corner) + .40 * foot;
  float radius = 1. + 2.8*bend + 7.5*depth*surge + 7.*gust;
  float x = d;
  float t = s - travel * 91.;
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
  float width = 3. + depth * (6. + 10. * surge) + 5.*gust;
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
  float line = x - radius * 1.6 - 4.*sin(arc * 8. - travel * 2.5) - 4.;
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
  vec4 bed = dust_cloud(vec4(sand,a),s,d,radius,grain);
  // Let sand pass behind the title and the energy medallion.
  bed.a *= clear_of_title(p) * smoothstep(28.,35.,length(p-medallion));
  return gravel(bed,p,d,ripple,grit,grain,pixel);
}

void fragment() {
  vec2 p = (UV - .5) * vec2(448.,608.);
  float pixel = length(dFdx(p));
  vec2 q = abs(p) - vec2(120.,181.);
  float d = length(max(q,vec2(0.))) + min(max(q.x,q.y),0.) - 28.;
  if (d < -19. || d > 91.) discard;
  COLOR = wind(p,d,perimeter(p),pixel) * tint;
}
