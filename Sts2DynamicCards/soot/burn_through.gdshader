shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/soot/ignition.gdshaderinc"

varying vec4 tint;
void vertex() {
  tint = COLOR;
}

// Hot vapour peels off the last pieces of paper. The leading curl rolls
// outwards while the tail detaches and thins. Stay inside the 512px sheet.
float wisp(vec2 p, float age, float side, float reach) {
  float t = clamp(age,0.,1.);
  float head = reach*(1.-(1.-t)*(1.-t));
  float tail = reach*pow(max(t-.19,0.),1.36);
  float h = -p.y;
  float envelope = smoothstep(tail-14.,tail+18.,h)*(1.-smoothstep(head-24.,head+8.,h));
  float u = clamp(h/reach,0.,1.);
  vec2 q = vec2(p.x,h-head);
  float wind = sin(u*7.8-t*2.4+variant+side);
  float x = side*(6.+u*27.)+u*19.*wind+13.*sin(11.*u-5.*t+side*1.7);
  q.x -= x;
  float broad = field(q*vec2(.011,.008)+vec2(side*.33,t*.32));
  q.x += (broad-.5)*(18.+43.*u);
  float drift = field(q*.023+vec2(t*.21,-side*.42));
  float spread = 10.+u*33.+t*20.;
  float ridge = abs(q.x+12.*(drift-.5))/spread;
  float density = (1.-smoothstep(.07,1.3,ridge))*(.32+.53*broad+.26*drift);
  float loose = smoothstep(.17,.61,broad*.67+drift*.33+.13*(1.-u));
  return density*envelope*loose*smoothstep(0.,.14,t)*(1.-smoothstep(.40,.91,t));
}

vec4 aftersmoke(vec2 p, float t) {
  // The upper vents reach above the neighbours even in a crowded hand.
  float a = wisp(p-vec2(-64.,-54.), (t-.40)*1.21,-1.,185.);
  float b = wisp(p-vec2(71.,-14.), (t-.46)*1.08,.68,214.);
  float c = wisp(p-vec2(0.,100.), (t-.50)*1.09,.25,310.);
  float fog = clamp(.83*a+.75*b+.89*c,0.,1.);
  float heat = 1.-smoothstep(.48,.85,t);
  vec3 smoke = mix(vec3(.24,.215,.27),vec3(.81,.77,.76),smoothstep(.05,.74,fog));
  smoke += vec3(.48,.17,.042)*heat;
  return vec4(smoke,fog*.85);
}

vec4 burn_paper(vec2 p, vec4 paper, float t) {
  float fine = field(p*.126);
  float arrival = front(p,fine);
  float left = arrival-t;
  // A shallow band of dark, curled paper immediately outside the fire.
  float curl = smoothstep(.004,.019,left)*(1.-smoothstep(.019,.055,left));
  float chars = 1.-smoothstep(.018,.059,left);
  float tear = smoothstep(-.0015,.0015,left);
  vec3 color = paper.rgb/max(.02,paper.a);
  color *= 1.-.36*curl;
  color = mix(color,vec3(.085,.023,.018)+.074*fine,chars*.95);
  float kindle = smoothstep(.04,.155,t);
  float intensity = exp(-abs(left)*36.) * kindle;
  vec3 red = vec3(1.27,.196,.015)*intensity;
  vec3 gold = vec3(1.,.56,.032)*(1.-smoothstep(.005,.019,left));
  vec3 white = vec3(1.,.94,.56)*(1.-smoothstep(.001,.007,left));
  color += red+gold+white;
  float coverage = paper.a*tear;

  // Heat shimmers upwards into the gap. A detached licking tongue stays
  // translucent, including where two fronts meet across an open hole.
  float air = field(p*vec2(.034,.015)+vec2(0.,t*2.37));
  float flicker = field(p*vec2(.077,.031)+vec2(air*.18,t*3.4));
  float fuel = clamp(air*.62 + flicker*.38,0.,1.);
  float inside = max(0.,-left);
  float tongue = 1.-smoothstep(.002,.009+.05*fuel*fuel,inside);
  tongue *= (1.-tear)*smoothstep(.12,.54,fuel);
  float halo = exp(-abs(left)*40.)*(.39+.45*fuel);
  float valid = smoothstep(.12,.8,paper.a);
  float fire = max(tongue,halo)*valid*kindle;
  vec3 light = mix(vec3(1.,.143,.007),vec3(1.,.79,.099),tongue*tongue);
  vec3 rgb = color*coverage + light*fire*(1.-coverage);
  float alpha = coverage+(1.-coverage)*fire;
  return vec4(rgb,alpha)*(1.-smoothstep(.584,.66,t));
}

void fragment() {
  vec2 p = (UV-.5)*512.;
  vec4 vapour = vec4(0.);
  if (elapsed>.40) vapour = aftersmoke(p,elapsed);
  if (elapsed<.66) {
    vec4 paper = burn_paper(p,texture(TEXTURE,UV),elapsed);
    float behind = vapour.a*(1.-paper.a);
    float opacity = paper.a+behind;
    COLOR = vec4((paper.rgb+vapour.rgb*behind)/max(.001,opacity),opacity)*tint;
  } else {
    COLOR = vapour*tint;
  }
}
