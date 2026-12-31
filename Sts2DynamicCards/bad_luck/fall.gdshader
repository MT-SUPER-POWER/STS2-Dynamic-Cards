shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "res://Sts2DynamicCards/bad_luck/discard.gdshaderinc"

uniform sampler2D face : source_color, filter_linear, repeat_disable;
uniform sampler2D room : source_color, filter_linear, repeat_disable;
uniform float age;
varying vec2 flat_position;
varying vec3 direction;
varying flat float kind;
varying flat float key;
varying flat float flight;
varying flat vec2 displacement;

vec3 rotate(vec3 p, vec3 axis, float angle) {
  float c = cos(angle);
  return p*c + cross(axis,p)*sin(angle) + axis*dot(axis,p)*(1.-c);
}

void vertex() {
  kind = floor(UV.x);
  float last_seam = fract(UV.x);
  float digit = floor(UV.y*.5);
  key = UV.y-2.*digit;
  flat_position = VERTEX.xy;
  vec2 centre = UV2;
  bool dust = kind > 2.5;
  bool eye = key > .995;
  float a = fract(key*18.23), b = fract(key*41.32), c = fract(key*27.57);
  // A small offset in the silvering appears only after the cut has run
  // through the piece. No movement of the glass plane before separation.
  displacement = vec2(.38*(c-.5),1.56*(a-.5))*smoothstep(last_seam,last_seam+.039,age);
  vec3 axis = normalize(vec3(a-.49,b-.41,.37*(c-.5)));
  if (eye) axis = normalize(vec3(.14,1.,-.12));
  if (digit > .0) axis = normalize(vec3(.32,.83,.18));
  vec3 pos;
  if (pile_path.z > .0) {
    // The same rigid triangles travel from the original cuts to the pile.
    // Stagger the turns so their silver backs never all face us at once.
    float u = pile_path.w;
    float open = mix(smoothstep(.15*b,1.,split),split,.42);
    vec3 part = carry_glass(centre,vec2(a,c),dust ? .75 : .0);
    float spin = (key>.5 ? 1. : -1.)*(open*(.30+.90*a)+u*(1.5+8.3*b));
    spin *= mix(.55,1.32,smoothstep(.05,.96,c));
    if (dust) spin *= 2.1;
    if (eye) spin *= .61;
    float roll = .64*u + (.5-c)*(.41*open+3.6*u);
    vec3 z = vec3(.0,.0,1.);
    vec3 rim = rotate(rotate(VERTEX-vec3(centre,.0),axis,spin),z,roll);
    direction = rotate(rotate(NORMAL,axis,spin),z,roll);
    float depth = (b-.5)*open*(48.+38.*sin(PI*u))*(1.-u*u);
    pos = vec3(part.xy*(1.-depth/770.),depth) + rim*part.z;
    flight = .18*open+u;
    if (dust && open < .02) pos.z = -1100.;
  } else {
    // Exhaust keeps the original release order and gravity.
    float down = clamp((centre.y+109.)/290.,.0,1.);
    float release = max(.092+.107*down,last_seam+.038)+.044*b;
    if (dust) release = last_seam+.041+.058*a;
    if (eye) release = max(release,.44);
    flight = max(age-release, .0);
    float t = flight;
    float rate = (2.6+5.3*a)*(key>.5 ? 1. : -1.);
    if (eye) rate = -5.4;
    if (dust) rate *= 3.7;
    if (digit > .0) rate = digit < 1.5 ? -4.1 : 4.8;
    // The last contact resists the first few degrees of rotation.
    float free_time = t-.037*(1.-exp(-t/.037));
    float turn = rate*free_time/(1.+.36*free_time);
    pos = vec3(centre,0.)+rotate(VERTEX-vec3(centre,0.),axis,turn);
    direction = rotate(NORMAL,axis,turn);
    // A short sideways slip as the support goes, followed by gravity.
    float fall = 1160.*t*t;
    float spread = (c-.5)*232.+centre.x*.77;
    vec3 velocity = vec3(spread, 17.+a*96., (key-.35)*355.);
    // Let the top pieces fall behind the pane still attached at the eye.
    if (centre.y < -110. && abs(centre.x)<81.) {
      velocity.z = -171.-a*165.;
      velocity.x += sign(centre.x)*61.;
    }
    if (dust) velocity = vec3((b-.5)*697.,(c-.5)*369.,372.*a);
    if (digit > .0) velocity = digit < 1.5 ? vec3(-96.,-14.,212.) : vec3(95.,38.,205.);
    if (eye) {
      velocity = vec3(-56.,-15.,165.);
      pos.y += 4.*smoothstep(.19,.44,age);
    }
    pos += velocity*free_time;
    pos.y += fall;
    if (dust && flight<=.0) pos.z = -1100.;
  }
  VERTEX = pos*vec3(1.,-1.,1.);
}

float sheen(float p,float size) {
  return 1.-smoothstep(.0,size,abs(p));
}

void fragment() {
  vec4 print_ink = vec4(1.);
  if (kind < 2.5) {
    vec2 uv = flat_position/vec2(336.,428.)+.5;
    print_ink = texture(face,uv+displacement/vec2(336.,428.));
    if (print_ink.a < .48) discard;
  }
  vec3 n = normalize(direction);
  float tilt = 1.-abs(n.z);
  // A broad doorway, two narrow openings and the dark space between.
  // The reflected direction changes independently on each tilted shard.
  vec3 ray = reflect(-VIEW,vec3(n.x,-n.y,n.z));
  float angle = dot(ray.xy,vec2(.61,-.72));
  float band = dot(flat_position,vec2(.0064,.0023))+1.51*angle;
  float bar = sheen(band-.54,.139)+.66*sheen(band+.59,.054)+.28*sheen(band-.32,.026);
  vec3 dark = vec3(.006,.017,.027);
  vec3 silver = vec3(.38,.5,.53);
  vec3 colour;
  if (kind < 1.5) {
    vec2 sky_uv = vec2(.5)+ray.xy*.32+flat_position/vec2(482.,520.);
    vec3 sky = texture(room,sky_uv).rgb;
    float window = smoothstep(-.38,.23,band)*(1.-smoothstep(.22,.27,band));
    float horizon = .5+.5*cos(6.*ray.y+flat_position.y*.038+2.4*key);
    float rim = pow(tilt,5.);
    vec3 specular = vec3(.89,.97,1.)*(bar+.25*window+rim*.55);
    if (kind < .5) {
      vec3 reflection = mix(dark,sky*1.74+silver*tilt,.27+.34*horizon);
      colour = mix(print_ink.rgb,reflection,smoothstep(.009,.53,tilt)*.56);
      colour += specular*smoothstep(.009,.13,flight);
    } else {
      float roll = sheen(band+1.01,.35)+.42*sheen(band+1.18,.09);
      colour = mix(dark,silver,.28*horizon*horizon+.16*roll)+.72*sky+specular*.85;
      colour += vec3(.015,.048,.061)*sheen(ray.x,.25);
    }
  } else if (kind < 2.5) {
    float light = dot(n,normalize(vec3(.38,-.77,.57)));
    colour = mix(vec3(.015,.127,.14), vec3(.82,.99,1.), .23+.77*pow(abs(light),5.));
    float heat = smoothstep(.0,.035,flight)*(1.-smoothstep(.04,.235,flight));
    colour = mix(colour,vec3(.61,.016,.031)+vec3(.4,.13,.04)*bar,heat*.76);
  } else {
    colour = mix(silver,vec3(.99,1.,1.),.21+bar+tilt*.6);
  }
  if (pile_path.z>.0 && kind<2.5) {
    // Colour from the silvered print carries through to the reverse side.
    float sheen_mix = smoothstep(.0,.68,split);
    vec3 tint = vec3(.045,.22,.22)+print_ink.rgb*vec3(.71,.84,.86);
    if (kind>.5 && kind<1.5) colour = mix(colour,colour*vec3(.78,1.,1.1)+tint*.24,sheen_mix);
    if (kind>1.5) colour += vec3(.34,.84,.95)*(.24+.62*bar)*sheen_mix;
  }
  if (OUTPUT_IS_SRGB) colour = pow(colour,vec3(1./2.2));
  ALBEDO = colour;
}
