shader_type canvas_item;
render_mode unshaded;

#include "res://Sts2DynamicCards/bad_luck/discard.gdshaderinc"

uniform sampler2D surface : source_color, filter_linear, repeat_disable;
uniform sampler2D room : source_color, filter_linear, repeat_disable;
uniform bool rear;
uniform vec4 motion;
uniform vec2 look;
uniform float sheet_age;
uniform vec2 inertia;

varying vec2 local;
varying vec2 sample_at;
varying vec3 facet;
varying float plane;
varying flat float intensity;
varying float alpha;
varying flat float heat;
varying flat float proximity;
varying flat float lift_image;
varying vec2 rotated;
varying flat float catchlight;
varying flat float hand;

const float ARC = 42.*PI*.5;
const float HALF_LAP = 250.+372.+2.*ARC;

// Arc length along a rounded rectangle. The tangent turns continuously
// through the corners, so the chips need not snap direction or speed.
vec4 track(float s) {
  float u = mod(s, HALF_LAP);
  float sign_side = mod(s,HALF_LAP*2.) >= HALF_LAP ? -1. : 1.;
  vec2 p;
  vec2 n;
  if (u < 250.) {
    p = vec2(u-125.,-186.);
    n = vec2(0.,-1.);
  } else if (u < 250.+ARC) {
    float angle = (u-250.)/42.;
    n = vec2(sin(angle),-cos(angle));
    p = vec2(125.,-186.);
  } else if (u < 622.+ARC) {
    p = vec2(125.,u-436.-ARC);
    n = vec2(1.,.0);
  } else {
    float angle = (u-622.-ARC)/42.;
    n = vec2(cos(angle),sin(angle));
    p = vec2(125.,186.);
  }
  return vec4(p,n)*sign_side;
}

vec3 turn(vec3 p, vec3 axis, float angle) {
  float c = cos(angle);
  return p*c + cross(axis,p)*sin(angle) + axis*dot(axis,p)*(1.-c);
}

void vertex() {
  plane = UV.y;
  bool is_refl = plane > 3.5 && plane <= 4.5;
  float key = COLOR.b;
  float phase = key*TAU;
  float t = motion.x;
  bool carried = pile_path.z > .0;
  float z = sin(.38*t+phase*2.);
  bool skip = (is_refl && rear) || (!is_refl && (((carried ? z*(1.-pile_path.w) : z) < .0) != rear));
  if (skip) {
    VERTEX = vec2(.0);
  } else {
    float lag = fract(key*19.23);
    float mass = .72*COLOR.a+.28*lag;
    float dy = mix(inertia.x,inertia.y,mass);
    // Each sliver hovers near its own nick in the bevel.
    float travel = UV.x + (5.8-1.4*mass)*sin((.72+.21*lag)*t+phase)+1.7*cos(t*1.43+phase*1.2);
    vec4 path = track(travel);
    vec2 n = path.zw;
    vec2 forward = vec2(-n.y,n.x);
    float wave = sin(t*(1.24+.33*lag)+phase);
    // Keep the projected gap small even when the nearest flake tilts forward.
    hand = 1.-smoothstep(.86,1.62,length(MODEL_MATRIX[0].xy));
    float pulse = smoothstep(3.,34.,abs(dy));
    // A moving reflection reaches neighbouring edges in succession. The
    // shorter echo keeps the opposite shoulder readable in a fanned hand.
    float arc_distance = abs(mod(travel+294.*t-123.+HALF_LAP,2.*HALF_LAP)-HALF_LAP);
    float pass = 1.-smoothstep(8.,107.,arc_distance);
    float echo = smoothstep(HALF_LAP-72.,HALF_LAP,arc_distance);
    catchlight = (pass+.32*echo)*(.82+.18*wave)*(1.-smoothstep(.0,.18,sheet_age));
    catchlight += pulse*(.16+.32*lag);
    local = VERTEX;
    if (is_refl) {
      vec4 foot = track(travel + forward.y*dy + local.x*(22.+18.*lag));
      VERTEX = foot.xy+foot.zw*(21.8+local.y*(12.+4.*hand));
      alpha = (1.-smoothstep(-.02,.118,sheet_age))*(1.-.75*pulse);
    } else {
      vec2 rim = COLOR.rg*2.-1.;
      float face = dot(look,n);
      float lift = motion.w*(.53+.47*face);
      float distance = 32.4+4.7*mass+2.7*wave+1.75*sin(phase*4.+t*.9)+lift*2.;
      distance -= 3.1*max(.0,-z);
      distance = mix(36.+3.2*mass,distance,smoothstep(.0,.38,abs(z)));
      vec2 origin = path.xy + n*distance;
      float inward = max(.0,-sign(dy)*n.y);
      origin += vec2(dy*(lag-.5)*.22+n.x*abs(dy)*(.04+.065*mass),dy*(1.-.56*inward));
      float flight = carried ? .0 : max(.0,sheet_age-(.055+.154*lag));
      float free_time = flight-.035*(1.-exp(-flight/.035));
      float swing = phase*2.36 + .42*sin(t*.88+phase) + .15*cos(t*1.34+phase*.82)
                    + face*.46 + free_time*(5.+4.*key) + dy*(.010+.011*lag);
      float roll = .22 + .43*sin(t*.73+phase)+free_time*(key-.5)*8.+dy*(.010*n.x+.004*sin(phase));
      float chip_scale = 1.;
      if (carried) {
        vec3 part = carry_glass(origin,vec2(lag,key),1.);
        origin = part.xy;
        chip_scale = part.z;
        float turn_age = .11*split+pile_path.w;
        swing += turn_age*(4.1+3.*key);
        roll += turn_age*(lag-.5)*6.2;
        z *= 1.-pile_path.w;
      }
      vec3 axis = normalize(vec3(forward+n*(lag-.5),.29*sin(phase)));
      vec2 line = cos(roll)*forward+sin(roll)*n;
      vec2 cross_line = vec2(-line.y,line.x);
      float thickness = .83+.66*lag+.32*hand;
      float depth = plane > 2.5 ? -thickness : (plane > 1.5 ? .0 : .38);
      vec3 model = vec3(line*VERTEX.x+cross_line*VERTEX.y*(1.+.15*hand),depth);
      vec3 tipped = turn(model,axis,swing)*chip_scale;
      vec3 pos = tipped + vec3(origin*(1.-z*32./770.),z*32.);
      pos.xy += (n*(32.+47.*key)+forward*20.)*free_time;
      pos.y += 1120.*flight*flight;
      pos.z += (lag-.37)*124.*free_time;
      alpha = 1.-smoothstep(235.,335.,pos.y)*step(.03,flight);
      if (plane > 4.5) {
        vec2 tip = rim*24.;
        vec3 point = vec3(line*tip.x+cross_line*tip.y*(1.+.15*hand),.0);
        pos += turn(point,axis,swing)*chip_scale-tipped;
        VERTEX = pos.xy*(770./(770.-pos.z))+local*(14.+4.*hand)*chip_scale;
      } else {
        vec3 normal = vec3(line*rim.x+cross_line*rim.y,1.);
        normal.z = plane < .5 ? 1. : (plane < 1.5 ? .6 : .0);
        facet = turn(normalize(normal),axis,swing);
        sample_at = vec2(.5,.319)+vec2(n.x*.19,n.y*.106)+look*.05;
        // Passing the left cheek briefly brings the eye into focus.
        rotated = tipped.xy;
        lift_image = (1.-smoothstep(25.,76.,length(origin-vec2(-163.,-96.))))*(1.-smoothstep(.0,.11,flight));
        proximity = smoothstep(-.95,.42,z);
        intensity = .96+.28*lift+.11*wave;
        float heat_age = sheet_age-.112*lag;
        heat = smoothstep(.0,.043,heat_age)*(1.-smoothstep(.063,.193,heat_age));
        VERTEX = pos.xy * (770./(770.-pos.z));
      }
    }
  }
}

float streak(float value, float width) {
  return 1.-smoothstep(.0,width,abs(value));
}

vec4 tip_light() {
  float r = length(local);
  float gleam = pow(catchlight,2.25)*(1.+.47*hand);
  vec2 p = mat2(vec2(.981,.193),vec2(-.193,.981))*local;
  float weight = .046+.026*hand;
  float line = streak(p.y,weight)*streak(p.x,1.);
  line += streak(p.x,weight)*streak(p.y,.71)*.82;
  float light = gleam*(line*1.6+streak(r,.25)+.55*streak(r,.99));
  vec3 tint = mix(vec3(.18,.92,.96),vec3(1.),clamp(1.26-r*2.4,.0,1.));
  return vec4(tint,alpha*min(1.,light));
}

vec4 reflected_light() {
  float s = local.x;
  float v = local.y+.084*sin(s*3.);
  float strip = streak(s,.99);
  float line = streak(v,.14+.045*hand)*strip;
  float glint = streak(s,.41)*streak(v,.56);
  float scatter = exp(-abs(v-.09)*3.1)*strip*strip;
  float a = (.084+.38*catchlight)*line + (.14+.58*catchlight)*glint;
  a += scatter*(.17+.58*catchlight);
  vec3 tint = mix(vec3(.28,.87,.90),vec3(.99,1.,1.),min(1.,line+.58*catchlight));
  return vec4(tint,alpha*min(.91,a*(.89+.30*hand)));
}

vec4 flake() {
  vec3 n = normalize(facet);
  float band = dot(local,vec2(.048,-.093))+dot(n.xy,vec2(1.1,-.82));
  float shine = streak(band-.21,.22)+.63*streak(band+.28,.046);
  vec3 ice = vec3(.84,.99,1.);
  vec3 c;
  if (plane <= .5) {
    vec2 uv = sample_at + vec2(-local.x,local.y)*.007 + n.xy*.10;
    uv = mix(uv,vec2(.4375,.2745)+vec2(-rotated.x,rotated.y)*.003+look*.006,lift_image);
    vec3 image = texture(surface,clamp(uv,vec2(.153,.18),vec2(.845,.523))).rgb;
    vec3 sky = texture(room,vec2(.5)+n.xy*.36+local*.012).rgb;
    float graze = pow(1.-abs(n.z),3.);
    c = mix(vec3(.041,.255,.293),image,.71);
    c += sky*.4+ice*(.92*shine+.29*graze+.06);
  } else {
    float cut = abs(dot(n,vec3(-.55,.58,.60)));
    c = mix(vec3(.064,.291,.34),ice,.27+.77*pow(cut,2.3))+.52*shine;
    if (plane>1.5) c = mix(c,vec3(.79,.132,.121),heat*.74);
  }
  float opacity = plane<.5 ? .83+.14*shine : .99;
  c *= .79+.21*proximity;
  opacity *= .86+.14*proximity;
  c += ice*(.07*hand+catchlight*(plane>.5 ? .74 : .27+.43*shine));
  return vec4(c*intensity,opacity*alpha);
}

void fragment() {
  if (plane>4.5) COLOR = tip_light();
  else if (plane>3.5) COLOR = reflected_light();
  else COLOR = flake();
}
