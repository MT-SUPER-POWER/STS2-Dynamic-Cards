shader_type canvas_item;
render_mode unshaded;

#include "res://Sts2DynamicCards/frantic_escape/edge.gdshaderinc"

#include "res://Sts2DynamicCards/frantic_escape/pressure.gdshaderinc"

#include "res://Sts2DynamicCards/frantic_escape/clasp.gdshaderinc"

uniform vec4 bodies[16];
uniform bool back;
uniform vec4 state; // travel, time, danger, pull
uniform vec2 medallion;
uniform float scatter;
uniform float orbit_start;
varying vec4 shade;
varying float plane;
varying vec2 dust;
varying float clasp;

vec3 tumble(vec3 v, vec3 axis, float a) {
  return v*cos(a) + cross(axis,v)*sin(a) + axis*dot(axis,v)*(1.-cos(a));
}

void orbit_vertex(inout vec2 point, vec2 attr, vec4 input_color, out float depth_plane, out vec2 wake, out vec4 ink) {
  bool wisp = attr.y < -.5;
  int code = int(round(attr.y));
  vec4 body = wisp ? vec4(attr.x*151.,attr.x,1.+.45*sin(attr.x*3.4),3.+cos(attr.x)*11.)
                   : bodies[max(0,code)%bodies.length()];
  float t = state.y;
  float clock = mix(t,state.x,.49);
  float seed = body.x*.0793;
  float speed = wisp ? 122.+13.*sin(seed) : body.z;
  float s = body.x+orbit_start+clock*speed;
  if (wisp) s -= point.x*(159.+72.*cos(seed));
  // Heavy fragments lose height when dragged and follow the player's
  // horizontal pull only part way. Sand wisps reach the lower rail first.
  s -= (wisp ? 126. : 82.)*pull.x*sin(s*TAU/1380.);
  // Two of the nine trails ride the leading crests. The head rounds
  // the corner first, and the broad shoulder falls away into a fine tail.
  bool leader = wisp && attr.x < 2.;
  float u = point.x;
  if (leader) s = pulse.w+690.*attr.x+43.-u*(237.-42.*attr.x);
  float a = s * TAU/1380.;
  float impact = pressure_wave(s);
  float surf = passing_crest(s);
  vec2 grip = contact_at(s);
  float lower = foot(s);
  // At the crossings the current arcs well clear of the frame.
  // The closest pass grazes the bottom, leaving the lettering clear.
  float depth = cos(a+.46*sin(3.*a+seed*.6)-.24);
  float curl = sin(t*1.54 + 3.*a + seed);
  float fall = lower*pull.x;
  float radius = 2.+24.*(1.-depth*depth)+8.*curl+body.w;
  radius += state.z*(3.+5.*curl)+7.*surf+impact*(10.+8.*curl);
  radius += 16.*grip.x+19.*grip.y;
  radius *= 1.-.61*lower;
  radius += pull.y*6.*sin(a);
  radius += scatter*(27.+17.*sin(seed));
  if (wisp) radius += 6.*sin(point.x*4.2+seed+t*1.7);
  float loft = 0.;
  if (leader) {
    float top = 1.-smoothstep(113.,308.,arc_distance(s,690.));
    loft = (1.-smoothstep(.26,.92,u))*smoothstep(0.,.26,u);
    float ridge = 5.+4.*sin(5.*a+2.*t)+12.*impact+3.*pull.x;
    ridge += loft*(19.+12.*top+6.*state.z+4.*sin(t*4.1));
    radius = (ridge+10.*grip.y)*(1.-.74*lower);
    depth = 1.;
  }
  vec2 path = edge_point(s,radius);
  vec2 center = path + vec2(-pull.y*(wisp?18.:10.),fall*(6.+4.*curl));
  float fade = smoothstep(31.,48.,length(center-medallion));
  fade *= 1.-smoothstep(196.,215.,abs(center.x));
  fade *= 1.-smoothstep(255.,280.,abs(center.y));
  fade *= 1.-.77*scatter;
  depth_plane = back ? -depth : depth;
  wake = vec2(-1.);
  if (wisp) {
    wake = point;
    float taper = sin(PI*point.x);
    float breadth = (4.6+state.z+2.*surf+5.*impact)*body.z*taper*(1.-lower*.51);
    if (leader) breadth = (2.+10.*loft+4.*impact)*(1.-.76*lower);
    vec2 normal = edge_point(s,radius+1.)-path;
    point = center + normal*point.y*breadth;
    vec3 gold = mix(vec3(.74,.24,.016),vec3(1.,.87,.49),.5+.5*wake.y);
    ink = vec4(gold,fade*input_color.a*taper*(.57+.16*curl+.18*surf+.22*impact));
    if (leader) {
      ink.rgb = mix(vec3(.50,.234,.069),vec3(1.,.921,.606),.5+.5*wake.y);
      ink.a *= (1.47+.67*loft)*(1.-.58*lower);
    }
  } else {
    bool outline = code >= bodies.length();
    vec3 axis = normalize(vec3(cos(seed),.73,sin(seed)));
    float angle = seed + t*(1.54+.81*sin(seed)) + state.w*1.2 + scatter*3.;
    vec3 p = tumble(vec3(point,attr.x),axis,angle);
    vec3 n = tumble(input_color.rgb*2.-1.,axis,angle);
    float size = body.y*(.69+.17*depth+.13*state.z+.12*surf)*(1.-.38*lower);
    float light = dot(n,vec3(-.37,-.76,.53));
    float value = clamp(floor((light+.88)*2.9)*.21,0.,1.);
    vec3 slate = mix(vec3(.067,.046,.11),vec3(.31,.49,.63),value*value);
    vec3 amber = mix(vec3(.23,.052,.04),vec3(1.,.72,.19),value);
    vec3 color = mix(slate,amber,smoothstep(.68,.83,cos(seed)));
    float rim = smoothstep(.39,.82,n.y-.36*n.x-.17*n.z);
    color = mix(color,vec3(.89,.40,.091),rim*.84);
    color += vec3(.27,.19,.06)*step(.81,light);
    color = mix(color,vec3(1.,.70,.25),impact*(.23+.48*value));
    if (outline) color = vec3(.076,.040,.077);
    if (back) color *= .78;
    ink = vec4(color,fade*input_color.a);
    if (depth_plane < 0. || ((n.z <= .0) != outline) || fade < .001) {
      point = vec2(0.);
    } else {
      point = center + p.xy*(size*(1.+p.z*.06)+(outline ? .73 : 0.));
    }
  }
}

void vertex() {
  int part = -int(round(UV.y))-2;
  clasp = float(part);
  if (part < 0) {
    vec2 point = VERTEX;
    vec2 wake;
    float depth_plane;
    vec4 ink;
    orbit_vertex(point, UV, COLOR, depth_plane, wake, ink);
    VERTEX = point;
    dust = wake;
    plane = depth_plane;
    shade = ink;
  } else {
    plane = 1.;
    dust = VERTEX;
    float amount = UV.x < 0. ? grasp.x : grasp.y;
    if (back != (part == 0) || amount < .001) {
      VERTEX = vec2(0.);
      shade = vec4(0.);
    } else {
      vec4 ink;
      VERTEX = clasp_vertex(VERTEX,UV.x,part,state.y,ink);
      shade = ink*COLOR;
    }
  }
}

void fragment() {
  if (plane < 0.) discard;
  vec4 tint = shade;
  if (clasp >= 0.) {
    tint = clasp_ink(dust,clasp,shade);
  } else if (dust.x >= 0.) {
    // Cross-section of a wind-blown wake. Leave gaps between the
    // bright threads and scatter grit into their soft penumbra.
    vec2 cell = floor(FRAGCOORD.xy);
    float grit = fract(52.982*fract(dot(cell,vec2(.06711,.00584))));
    float v = dust.y + .12*sin(dust.x*32.+state.y*4.);
    float core = 1.-smoothstep(.05,.38,abs(v-.29));
    float body = 1.-smoothstep(.18,.94,abs(v));
    tint.a *= .57*core+.49*body*grit+smoothstep(.88,.99,grit)*body;
  }
  COLOR = tint;
}
