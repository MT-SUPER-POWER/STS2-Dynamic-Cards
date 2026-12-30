shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/wound/cut.gdshaderinc"
#include "res://Sts2DynamicCards/wound/ink.gdshaderinc"

instance uniform bool frame_only;
instance uniform bool art_only;
instance uniform vec4 tether; // cursor contact and the end of a stretched bead
const vec2 SLOPE = vec2(.8658,.5004);
varying vec2 point;
varying flat float mode;
varying flat float fade;
varying flat float seed;
varying flat float light;
varying flat float aspect;

vec2 turn(vec2 p, float angle) {
  float c = cos(angle), s = sin(angle);
  return vec2(c*p.x - s*p.y,s*p.x + c*p.y);
}

// The long slash, chips, thrown beads and contact filament all share one
// static batch. Dead quads collapse before rasterisation.
void vertex() {
  float id = float(INSTANCE_ID);
  vec2 q = 2.*UV-1.;
  vec2 centre = vec2(.0);
  vec2 scale = vec2(.0);
  float angle = .0;
  fade = 1.;
  mode = .0;
  seed = fract((id+1.)*.618034);
  float j = fract(id*.276393+.34);
  float turn_seed = fract(id*.472783 + seed*.71 + .41*contact.w);
  float k = fract(id*.754878+.71);
  light = 1.;
  aspect = 1.;
  if (id < 4.) {
    // The cutting edge leads three fine, staggered brush strokes.
    float age = motion.y - id*.012;
    float end = min(195.,age*2560.-242.);
    float start = max(-196.,age*1860.-542.);
    float length_x = max(.0,end-start);
    float y = id == 0. ? 0. : (id==1. ? -6. : (id==2. ? 3. : -12.));
    centre = vec2(.5*(start+end),-79.5+.289*(start+end)+y);
    angle = .524 + (id==0. ? .0 : (j-.5)*.136);
    fade = window_at(age,.012,.084,.292);
    scale = vec2(length_x*.578, id==0. ? 15. : 3.);
    light = id==0. ? 1. : .43;
  } else if (id < 8.) {
    // A tight four-point glint as the blade bites and leaves the frame.
    float side = id<6. ? -1. : 1.;
    float age = motion.y - (side<.0 ? .02 : .134);
    centre = vec2(143.*side,-79.5+82.65*side);
    angle = .52 + mod(id,2.)*1.57;
    fade = window_at(age,.0,.036,.17);
    scale = vec2(35.,9.)*(.28+.72*fade);
    mode = 1.;
  } else if (id < 62.) {
    bool hit = id>=39.;
    bool chip = id<18.;
    float side = mod(id,2.)<1. ? -1. : 1.;
    float x = side*(129.+16.*k);
    if (hit && !frame_only) {
      x = contact.x + (j-.5)*mix(99.,18.,contact.z);
    } else if (!chip && k<.39 && !frame_only) {
      x = (j-.5)*164.;
    }
    float delay = hit ? .012 : (x+246.)/2520.;
    float t = (hit ? contact.y : motion.y) - delay - .051*seed;
    float span = (hit ? .39 : .56) * (.71+.49*j);
    float f = clamp(t/span,.0,1.);
    float force = (.7+.36*pulse.x)*(.63+.59*k);
    if (hit) { force *= mix(1.,.55,contact.z); }
    fade = smoothstep(.0,.052,f)*(1.-smoothstep(.54,1.,f));
    vec2 start = vec2(x,-79.5+.578*x);
    vec2 velocity;
    if (abs(x)>116.) {
      velocity = vec2(sign(x)*(70.+j*156.), -209.+376.*seed);
    } else {
      velocity = turn(SLOPE,(j-.5)*1.95+side*1.1) * (113.+k*288.);
      if (hit) {
        velocity = turn(SLOPE,side*(.65+1.84*turn_seed)) * (101.+k*210.);
      }
      velocity.y -= 73.;
    }
    velocity *= force;
    centre = start + velocity*t + vec2(.0,451.*t*t);
    fade *= 1.-smoothstep(197.,229.,abs(centre.x));
    fade *= 1.-smoothstep(219.,260.,abs(centre.y));
    if (chip) {
      // Perspective narrowing and alternating lit faces as a chip tumbles.
      float roll = t*(13.+seed*21.)+id;
      scale = vec2(4.+seed*7.,(2.+4.*j)*(.21+.79*abs(cos(roll))))*force;
      angle = t*(17.+j*17.)*side + k*4.;
      light = .5 + .5*cos(roll);
      mode = 2.;
    } else {
      vec2 travel = velocity + vec2(0.,902.*t);
      float width = (.88 + 3.34*pow(seed,2.1))*force;
      aspect = 1.02 + (1.-smoothstep(.0,.47,f))*(.37+1.17*turn_seed);
      width *= smoothstep(.0,.11,f) * (1.-smoothstep(.52,.99,f));
      scale = width * vec2(aspect,1.);
      angle = atan(travel.y,travel.x);
      mode = 3.;
    }
  } else if (id == 62.) {
    // One convex ripple runs through the wounded area on a real hit.
    centre = vec2(contact.x,-79.5+.578*contact.x);
    float f = smoothstep(.0,.33,contact.y);
    scale = vec2(19.,8.) + vec2(131.,59.)*f;
    angle = .524;
    fade = window_at(contact.y,.0,.069,.33)*(1.-contact.z);
    mode = 4.;
  } else {
    vec2 delta = tether.zw-tether.xy;
    float span = length(delta);
    angle = atan(delta.y,delta.x+.00001);
    centre = (tether.xy+tether.zw)*.5;
    scale = vec2(span*.5+9.,12.);
    aspect = span;
    fade = contact.z * (1.-smoothstep(.24,.425,contact.y));
    mode = 5.;
  }
  point = centre + turn(q * scale,angle);
  VERTEX = fade>.001 ? point : vec2(.0);
}

void fragment() {
  vec2 q = UV*2.-1.;
  vec2 a = max(fwidth(q),vec2(.001))*.6;
  vec3 colour = RED;
  float alpha = fade;
  if (mode < .5) {
    float width = max(.0,1.-q.x*q.x);
    float line = abs(q.y-(1.-light)*.37*width);
    float streak = 1.-smoothstep(.0,.23*width+a.y,line);
    float spread = exp(-line*4.)*width;
    colour = mix(RED,GOLD,min(1.,spread*1.3)) + vec3(.57,.64,1.24)*streak;
    alpha *= min(1.,spread+streak)*light*smoothstep(.0,.22,width);
  } else if (mode < 1.5) {
    float tail = pow(max(0.,1.-abs(q.x)),3.);
    float core = stroke(.26*tail,q.y,a.y);
    alpha *= max(tail*exp(-abs(q.y)*3.),core*smoothstep(.0,.18,tail));
    colour = mix(GOLD,vec3(1.),core);
  } else if (mode < 2.5) {
    float edge = max(abs(q.y+.21*q.x)+.4*q.x-.49,-q.x-.81+q.y*.32);
    alpha *= 1.-smoothstep(-a.y,a.y,edge);
    vec3 metal = mix(vec3(.41,.33,.31),vec3(.92,.78,.53),seed);
    colour = mix(INK,metal,.25+.75*light);
    colour += vec3(.41,.36,.22)*step(.13,q.y+.26*q.x);
    colour = mix(colour,HOT,.47*smoothstep(-.51,.0,edge));
  } else if (mode < 3.5) {
    float d = length(vec2(q.x,q.y/(.79+.19*q.x))) - .88;
    float aa = min(.48,max(a.x,a.y));
    float spot = 1.-smoothstep(.06,.22+aa,length(q-vec2(.47,-.23)));
    colour = lacquer(.52-.29*q.y+.31*q.x,spot,.4);
    colour = mix(colour,INK,.56*smoothstep(-.14-aa,.13,d));
    alpha *= 1.-smoothstep(-aa,aa,d);
  } else if (mode < 4.5) {
    float r = length(q);
    float rim = stroke(.062,r-.77,length(a)) * smoothstep(.21,.68,abs(q.x));
    alpha *= (1.-smoothstep(.08,.98,r))*.56 + rim*.31;
    colour = mix(RED,HOT,rim);
  } else {
    float span = aspect;
    float s = q.x*(span*.5+9.) + span*.5;
    float u = clamp(s/max(.1,span),.0,1.);
    float bow = 4.*u*(1.-u);
    float y = 12.*q.y - .082*span*bow;
    float neck = max(abs(y)-mix(3.8,.58,bow),max(-s,s-span));
    vec2 bead = vec2(s-span,y);
    float d = fuse(neck,length(bead)-4.2,2.);
    colour = lacquer(.53-.13*y,stroke(.93,length(bead+vec2(-.8,1.8)),.59),.6);
    alpha *= 1.-smoothstep(-.65,.65,d);
  }
  // A single enabled layer cannot mark the other one or the rule text.
  if (frame_only) { alpha *= smoothstep(119.,130.,abs(point.x)); }
  if (art_only) {
    vec2 r = abs(point+vec2(0.,73.));
    alpha *= (1.-smoothstep(115.,124.,r.x))*(1.-smoothstep(87.,94.,r.y));
  }
  if (abs(point.x)<115.) { alpha *= (1.-smoothstep(29.,63.,point.y))*smoothstep(-164.,-138.,point.y); }
  COLOR *= vec4(colour,clamp(alpha,.0,1.));
}
