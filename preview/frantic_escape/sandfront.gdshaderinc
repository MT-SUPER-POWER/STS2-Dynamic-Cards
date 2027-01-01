// Units are card pixels. The same piecewise erosion time drives
// the intact sheet and each grain lifted from it.
uniform float age;
uniform vec2 bounds;
uniform vec2 kick_axis; // local direction of the painted slope
const float STRIKE = .044;
const vec2 IMPACT = vec2(80.,-17.);

// The kick accelerates the whole print along the slope. Only the tilt
// springs back. Grains inherit the pose at their own release time.
vec2 card_at(vec2 point, float time) {
  float windup = smoothstep(0.,STRIKE,time);
  float flight = max(0.,time-STRIKE);
  float shove = 1.-exp(-31.*flight);
  float turn = smoothstep(.111,.23,time);
  float angle = -.014*windup + .108*shove - .112*turn + .038*smoothstep(.23,.39,time);
  vec2 x = vec2(cos(angle),sin(angle));
  float distance_px = -7.*windup + 40.*shove + 238.*flight;
  return mat2(x,vec2(-x.y,x.x))*point + kick_axis*distance_px;
}

float hash21(vec2 p) {
  vec3 a = fract(p.xyx * vec3(.1071,.11369,.13787));
  a += dot(a, a.yzx+19.19);
  return fract((a.x+a.y)*a.z);
}

float noise(vec2 p) {
  vec2 i=floor(p), f=fract(p);
  f=f*f*(3.-2.*f);
  return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),f.x),
             mix(hash21(i+vec2(0.,1.)),hash21(i+vec2(1.)),f.x),f.y);
}

float tread(vec2 p,vec3 color) {
  // Pick just the painted gold of the boot, ignoring the cost, name,
  // gleam of the border and the separate dust behind the heel.
  vec2 d=p-vec2(68.,-65.);
  float leather=smoothstep(.040,.09,color.g)+1.-smoothstep(.075,.18,color.r);
  float shape=1.-smoothstep(.91,1.,length(d/vec2(54.,51.)));
  // The red scuff below the sole belongs to the slope, not the boot.
  float sole = 1.-smoothstep(-1.,1.,p.y+.57*(p.x-65.)+20.);
  return min(1.,leather)*shape*sole*smoothstep(16.,28.,p.x);
}

float loose_at(vec2 p,float metal) {
  // Start just beyond the toe. The erosion front cuts back across the
  // whole print, reaching the opposite (upper left) corner last.
  vec2 d = p-IMPACT;
  float along = dot(d,-kick_axis);
  float across = abs(dot(d,vec2(-kick_axis.y,kick_axis.x)));
  float ripple = noise(p*.034) + .52*noise(p*.103) + .25*noise(p*.31);
  float front = .148 + .00097*max(0.,along) + .00034*across + .072*(ripple-.84);
  return mix(clamp(front,.135,.474),.532+.00059*(p.x-p.y-120.)+.043*(ripple-.8),metal);
}

vec3 mineral(float v) {
  vec3 earth=mix(vec3(.25,.108,.047),vec3(.75,.408,.123),smoothstep(.0,.58,v));
  return mix(earth,vec3(1.,.867,.491),smoothstep(.46,.96,v));
}
