shader_type canvas_item;
render_mode unshaded;

#include "res://Sts2DynamicCards/frantic_escape/pressure.gdshaderinc"
#include "res://Sts2DynamicCards/frantic_escape/air_path.gdshaderinc"
#include "res://Sts2DynamicCards/frantic_escape/deadwood.gdshaderinc"

uniform vec4 bodies[16];
uniform bool back;
uniform float phase;
uniform vec2 medallion;
uniform bool join_art;
uniform float scatter;
uniform float orbit_start;
varying vec4 shade;
varying float plane;
varying vec2 coord;
varying vec2 place;
varying float kind;

vec3 tumble(vec3 v, vec3 axis, float a) {
  return v*cos(a) + cross(axis,v)*sin(a) + axis*dot(axis,v)*(1.-cos(a));
}

float belt(float id) {
  if (id<6.) return 0.;
  if (id<11.) return 1.;
  if (id<15.) return 2.;
  return 3.;
}

// A wake samples the stone's own path a little further back. Its
// leading end stays joined to the mesh through a change in wind speed.
vec4 stone_at(vec4 body, float turn, float seed, float behind) {
  float radial = 14.*sin(seed)+7.*sin(storm.x+seed-3.2*behind);
  return air_path(turn*body.z+body.x-behind,body.w,radial,scatter*(.65+.35*sin(seed)));
}

void vertex() {
  int code = int(round(UV.y));
  vec2 point = VERTEX;
  float id = UV.x;
  float clock = storm.x;
  float force = storm.y;
  float turn = orbit_start/1380.+clock/3.2+.059;
  plane = 1.;
  coord = point;
  kind = float(code);
  if (code == -2) {
    int branch = int(round(id));
    bool rear = branch==1 || branch==2 || branch==3;
    if (!trees || back!=rear) {
      VERTEX = vec2(0.);
      shade = vec4(0.);
    } else {
      vec4 wood;
      VERTEX = wood_point(point,branch,clock,scatter,wood);
      shade = wood;
      shade.a *= COLOR.a;
    }
  } else if (code == -4) {
    // Flat veils of sand lift off the embedded roots towards the right.
    float seed = id*2.39996;
    float f = fract(clock*(.64+.11*cos(seed)) + id*.491);
    float pulse_air = sin(PI*f);
    float u = point.x;
    vec2 root = vec2(-162.,38.);
    if (id==1. || id==4.) root=vec2(133.,4.);
    if (id==2.) root=vec2(117.,-196.);
    if (id==3.) root=vec2(137.,155.);
    if (id==5.) root=vec2(-119.,-206.);
    if (id==6.) root=vec2(-137.,177.);
    float size = (53.+37.*force+23.*sin(seed)+39.*scatter);
    float dx = (-.48+.74*f+u)*size;
    float height = (8.+10.*force)*sin(PI*u)*pulse_air;
    float blow = u*13.*sin(f*PI+seed);
    VERTEX = root+vec2(dx,-.29*dx-6.*sin(4.*u+f*3.+seed)+point.y*height+blow);
    plane = back ? -1. : 1.;
    shade = vec4(seed,0.,0.,COLOR.a*pulse_air*sin(PI*u)*(.56+.66*force+.69*scatter));
  } else if (code == -3) {
    vec4 pebble = bodies[int(round(id))];
    float seed = pebble.x*39.+pebble.w;
    float u = point.x;
    float length_behind = (.038+.062*force)*(.51+.057*pebble.y);
    vec4 at = stone_at(pebble,turn,seed,length_behind*u);
    vec2 along = stone_at(pebble,turn,seed,length_behind*u-.002).xy-at.xy;
    vec2 normal = vec2(-along.y,along.x)/max(.01,length(along));
    float breadth = pebble.y*at.w*(.65+u)*(.69+.47*force);
    plane = back ? -at.z : at.z;
    VERTEX = at.xy + normal*breadth*(point.y+.23*u*sin(seed+u*6.+clock*7.));
    float fade = lane_weight(pebble.w)*(1.-smoothstep(0.,1.,u));
    shade = vec4(seed,0.,0.,COLOR.a*fade*(.41+.73*force));
  } else if (code == -1) {
    float lane = belt(id);
    float seed = id*2.39996;
    float speed = 1.+.093*sin(seed)+.081*lane;
    float lead = turn*speed+floor(id*.51)*.382+.04*sin(seed+clock*.7);
    float u = point.x;
    float span = (.26+.115*sin(seed*1.71)+.14*force);
    float a = lead-span*u;
    float spread = sin(seed)*9.+sin(clock*1.8+seed+u*5.)*8.;
    vec4 at = air_path(a,lane,spread,scatter);
    vec2 next = air_path(a+.002,lane,spread,scatter).xy;
    vec2 tangent = next-at.xy;
    vec2 normal = vec2(-tangent.y,tangent.x)/max(.01,length(tangent));
    float taper = smoothstep(0.,.12,u)*(1.-smoothstep(.17,1.,u));
    float width = (6.+force*13.+4.*cos(seed))*taper*at.w;
    plane = back ? -at.z : at.z;
    VERTEX = at.xy+normal*point.y*width;
    float energy = lane_weight(lane)*(.8+.20*sin(clock*2.22+seed));
    float echo = .42+.55*smoothstep(-120.,140.,at.z);
    shade = vec4(seed,0.,0.,COLOR.a*taper*energy*echo*(1.-.54*scatter));
  } else {
    bool outline = code >= bodies.length();
    vec4 body = bodies[code%bodies.length()];
    float seed = body.x*39.+body.w;
    float impact = scatter*(.65+.35*sin(seed));
    vec4 at = stone_at(body,turn,seed,0.);
    plane = back ? -at.z : at.z;
    vec3 axis = normalize(vec3(cos(seed),.73,sin(seed)));
    float angle = seed+clock*(1.54+.81*sin(seed))+pull.x*1.2+scatter*3.;
    vec3 p = tumble(vec3(point,UV.x),axis,angle);
    vec3 n = tumble(COLOR.rgb*2.-1.,axis,angle);
    float size = body.y*at.w*(.69+.51*force)*(.77+.22*smoothstep(-150.,80.,at.z));
    float light = dot(n,vec3(-.37,-.76,.53));
    float value = clamp(floor((light+.88)*2.9)*.21,0.,1.);
    vec3 slate = mix(vec3(.067,.046,.11),vec3(.31,.49,.63),value*value);
    vec3 amber = mix(vec3(.164,.08,.066),vec3(.864,.56,.203),value);
    vec3 color = mix(slate,amber,smoothstep(.77,.94,cos(seed)));
    float rim = smoothstep(.39,.82,n.y-.36*n.x-.17*n.z);
    color = mix(color,vec3(.955,.61,.226),rim*.65);
    color += vec3(.27,.19,.06)*step(.81,light);
    color = mix(color,vec3(1.,.70,.25),impact*(.23+.48*value));
    if (outline) color = vec3(.076,.040,.077);
    if (back) color *= .78;
    float opacity = lane_weight(body.w)*(1.-.41*scatter);
    shade = vec4(color,COLOR.a*min(1.,opacity*1.44));
    if (plane<0. || ((n.z<=0.)!=outline) || opacity<.002) {
      VERTEX=vec2(0.);
    } else {
      VERTEX = at.xy+p.xy*(size*(1.+p.z*.06)+(outline ? .76 : 0.));
    }
  }
  place = VERTEX;
}

void fragment() {
  if (plane<0.) discard;
  vec4 tint = shade;
  float edge = card_edge(place);
  float exposed = back ? smoothstep(-1.,1.,edge) : air_window(place,medallion,join_art);
  if (abs(kind+2.)<.5) {
    tint = bark(coord,shade);
  } else if (kind<-.5) {
    // Broken brush strokes with a lit upper edge and a cloud of
    // entrained dust. Restrain their opacity as they cross the boot.
    float grit = fract(52.982*fract(dot(floor(place*1.2),vec2(.06711,.00584))));
    float wave = sin(coord.x*16.+shade.x+storm.x*2.+phase);
    float line = coord.y+.15*wave+.14*(grit-.5);
    float body = 1.-smoothstep(.12,1.,abs(line));
    float rim = 1.-smoothstep(.045,.23,abs(line+.32));
    float rake = smoothstep(-.48,.9,sin(line*13.+7.*coord.x+shade.x));
    vec3 gold = mix(vec3(.64,.30,.094),vec3(1.,.807,.406),.35+.44*grit+.2*rake);
    tint.rgb = mix(gold,vec3(1.,.939,.675),rim*.86);
    if (kind < -2.5) {
      float fleck = smoothstep(.52,.93,grit+.24*rake);
      tint.a *= body*(.14+.47*fleck+.21*rake);
      if (kind< -3.5) tint.a *= (1.-smoothstep(12.,100.,-edge))*.86;
    } else {
      tint.a *= body*(.14+.22*rake+.41*grit)+rim*(.56+.41*rake);
      tint.a *= mix(.69,1.28,smoothstep(-39.,4.,edge));
    }
  }
  float clear = smoothstep(28.,38.,length(place-medallion));
  float limit = 1.-smoothstep(226.,254.,abs(place.x));
  limit *= 1.-smoothstep(265.,304.,abs(place.y));
  tint.a *= clear*limit*exposed;
  COLOR = tint;
}
