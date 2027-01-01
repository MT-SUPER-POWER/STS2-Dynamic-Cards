shader_type canvas_item;
render_mode unshaded;

// One draw of the portrait's cutouts, independent of how many cards the
// game generates. span measures the distance to the top right in UI units.
uniform sampler2D painting : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 span;
uniform float time;

varying vec2 coord;
varying flat float kind;
varying flat float heat;
varying flat float opacity;
varying flat float seed;
varying float light;

float hash(vec2 p) {
  vec3 h = fract(p.xyx*vec3(.109,.1031,.0973));
  h += dot(h,h.yzx+33.33);
  return fract((h.x+h.y)*h.z);
}

float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f*f*(3.-2.*f);
  return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
             mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}

void vertex() {
  // Wreckage.mesh() packs a painted face, a wake quad, and a raised lip
  // for each part. Use a distinct trajectory for each copy of that face.
  int part = int(floor(UV.x*.5));
  float id = float(18*INSTANCE_ID+part);
  vec3 h = fract((id+.87)*vec3(.173,.327,.753));
  h += dot(h,h.yzx+23.17);
  h = fract((h.xxy+h.yzz)*h.zyx);
  seed = h.x;
  bool chip = part>=8;
  bool bolt = part==7;
  bool pipe = part==6;
  bool closeup = INSTANCE_ID==7 && pipe;
  float seconds = time-.048*h.z;
  float duration = .34+.15*h.y;
  float t = clamp(seconds/duration,0.,1.);
  float range_x = .035+.96*fract(id*.618034+.017);
  float apex = .14+.49*h.x*h.x+.12*h.y;
  float drag = .31+.59*h.z;
  float x = t*(1.+drag*(1.-t));
  float y = 4.*t*(1.-t);
  vec2 pos = span*vec2(x*range_x,-y*apex);
  vec2 velocity = span*vec2(range_x*(1.+drag-2.*drag*t),-4.*apex*(1.-2.*t));
  pos += vec2(94.*(h.x-.56),-65.*h.z);
  float turn = h.z*17.+t*(7.+h.y*8.)*sign(h.x-.5);
  float pitch = cos(h.y*11.+t*(4.+seed*5.));
  float radius = chip ? 2.+5.*h.y : (15.+25.*h.z)*(bolt || pipe ? 1.43 : .77);
  radius *= (.68+.56*y);
  // A second, nearer screw climbs through the left half and then falls.
  if (INSTANCE_ID==5 && bolt) {
    pos = span*vec2(.38*x,-.76*y);
    velocity = span*vec2(.38*(1.+drag-2.*drag*t),-3.04*(1.-2.*t));
    radius = 26.+53.*y;
    pitch = cos(t*5.-1.5);
  }
  opacity = smoothstep(.0,.021,seconds)*(1.-smoothstep(.84,1.,t));
  heat = 1.-smoothstep(.035,.52,time);

  // A torn length of casing comes towards the viewer and exits over the
  // top edge. It has its own depth and speed, not a landing point in hand.
  if (closeup) {
    float u = clamp((time-.013)/.269,0.,1.26);
    pos = span*vec2(.58*u*(.71+.29*u),-u*(1.24-.17*u));
    velocity = span*vec2(.58*(.71+.58*u),-1.24+.34*u);
    turn = 3.24+(u-.9)*5.65;
    pitch = cos((u-.9)*5.1);
    radius = 32.+154.*u*u;
    opacity = smoothstep(.015,.042,time)*(1.-smoothstep(.302,.35,time));
  }
  vec2 axis = vec2(cos(turn),sin(turn));
  mat2 spin = mat2(axis,vec2(-axis.y,axis.x));
  vec2 lean = vec2(1.,.32+.68*abs(pitch));
  vec2 point = pos+spin*(VERTEX*lean)*radius;
  coord = UV-vec2(2.*float(part),0.);
  light = .5+.5*pitch;
  kind = 0.;
  if (coord.y>7.5) {
    // Soft heat behind the screw head.
    kind = 3.;
    coord = VERTEX*2.-1.;
    point = pos+coord*radius*1.53;
  } else if (coord.y>3.5) {
    kind = 2.;
    float edge = step(6.,coord.y);
    vec2 normal = spin*normalize((coord-vec2(.5,4.5+2.*edge))/lean);
    point += normal*(edge-.39)*clamp(radius*.13,1.6,6.8);
    light = .5+.5*dot(normal,vec2(-.6,.8));
    coord = vec2(edge,0.);
  } else if (coord.y>1.5) {
    kind = 1.;
    coord = VERTEX;
    vec2 dir = normalize(velocity);
    float length_px = min(205.,length(velocity)*.096);
    float width = min(46.,radius)*(.34+coord.y*.88);
    point = pos+vec2(-dir.y,dir.x)*(coord.x-.5)*width*2.-dir*coord.y*length_px;
    if (chip || closeup) opacity = 0.;
  }
  VERTEX = opacity>.001 ? point : vec2(0.);
}

void fragment() {
  vec3 c;
  float a = opacity;
  if (kind<.5) {
    vec3 paint = texture(painting,coord).rgb;
    paint = mix(paint,vec3(.82,.34,.13)*dot(paint,vec3(.44,.43,.13)),.34);
    // Leave the ink shadows dark. Heat picks out the illustrated bevels.
    float bevel = smoothstep(.18,.78,paint.r);
    c = paint*(.69+.48*light);
    c += vec3(.72,.12,.012)*heat*bevel;
    c += vec3(.14,.014,.003)*heat;
  } else if (kind<1.5) {
    vec2 q = vec2((coord.x-.5)*3.6,coord.y*6.7-time*11.+seed*39.);
    float dust = .56*noise(q)+.3*noise(q*2.4)+.14*noise(q*6.);
    float edge = abs(2.*coord.x-1.)+.74*(dust-.5);
    c = mix(vec3(.26,.14,.11),vec3(.93,.68,.42),dust);
    c += vec3(.64,.12,.018)*heat*(1.-coord.y);
    a *= (1.-smoothstep(.16,.89,edge))*(1.-smoothstep(.0,1.,coord.y))*.65;
    a *= smoothstep(.015,.095,time);
  } else if (kind<2.5) {
    c = mix(vec3(.081,.034,.043),vec3(1.,.21+.34*heat,.036),light*light+.26*heat);
    c *= 1.-.83*smoothstep(.62,.87,coord.x);
    a *= 1.-smoothstep(.8,1.,coord.x);
  } else {
    c = vec3(1.,.22,.012);
    a *= heat*.55*exp(-3.9*dot(coord,coord));
  }
  COLOR = vec4(c,a*COLOR.a);
}
