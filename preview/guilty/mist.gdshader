shader_type canvas_item;
render_mode unshaded;
uniform sampler2D cloud : repeat_enable,filter_linear_mipmap;
uniform vec4 roots[9];
uniform float cycle;
uniform float nestled = 0.;
uniform vec4 left_card;
uniform vec4 right_card;
uniform sampler2D hands : filter_linear;
uniform bool reaching = false;
uniform bool painted = true;

float plume(vec2 p) {
  return texture(cloud,p).r - .5;
}

vec4 over(vec4 back, vec4 front) {
  float a = front.a + back.a*(1. - front.a);
  return vec4(mix(back.rgb,front.rgb,front.a/max(.0001,a)),a);
}

// Updrafts on both sides. Distort the broad wash before drawing narrow folds
// through it. Each noise field advances by an integer number of tiles per loop.
vec4 vapor(vec2 p,float d,float k) {
  float a = cycle*TAU;
  vec2 wind = vec2(.057*sin(a+k*3.),cycle);
  vec2 u = (p+vec2(62.,-43.)*k)/vec2(235.,312.) + wind;
  vec2 warp = vec2(plume(u),plume(u.yx+.43));
  float curl = plume(u*2.+warp*.64+vec2(.2,.1));
  vec2 q = p+warp*61.+vec2(curl*22.,curl*26.);
  float stroke = plume(q/vec2(137.,184.) + wind*2. + vec2(.26,.72)*k);
  float tooth = plume(q/vec2(49.,83.) + wind*4.);
  float fold = .58*warp.x+.43*curl+.32*stroke+.11*tooth;
  float lift = smoothstep(-160.,158.,p.y);
  float wave = sin(p.y*.036 + p.x*.024+a*2.+warp.y*3.);
  float w = 25.+10.*lift+7.*wave;
  float h = d - 2. - k*16. - 6.*wave - 26.*warp.y;
  float body = 1. - abs(h)/w + fold*1.31;
  float pool = smoothstep(-.27,1.21,body);
  float tongue = smoothstep(.35,.46,body)*(1.-smoothstep(.46,.85,body));
  float silk = 1. - smoothstep(.018,.147,abs(body-.33));
  float luster = smoothstep(-.15,.33,fold-.23*stroke+.15*warp.y);
  vec3 deep = mix(vec3(.079,.043,.153),vec3(.16,.063,.25),lift);
  vec3 violet = mix(vec3(.32,.15,.54),vec3(.48,.21,.59),lift);
  vec3 col = mix(deep,violet,clamp(.22+.79*luster+.38*tongue,0.,1.));
  col += vec3(.23,.16,.32)*silk*luster;
  float volume = .74*pool+.17*tongue+.18*silk;
  float inside = smoothstep(-38.,-2.,d+13.*fold);
  float top = .38+.62*smoothstep(-236.,-75.,p.y);
  return vec4(col,min(.94,volume)*inside*top);
}

// A thin ribbon starts beside the painted crowd, folds across the bevel
// and streams up the outside of the card. Let it break into separate curls.
vec4 wisp(vec2 p, float k) {
  float side = sign(p.x);
  float a = TAU*cycle + side*1.85 + k*2.72;
  float flow = cycle*2.;
  vec2 u = p/vec2(167.,278.) + vec2(k-.3*side,flow);
  float billow = plume(u);
  float curl = plume(u*2.+vec2(billow*.52,-.7));
  float y = p.y + billow*16.;
  float t = .5+.5*sin(.046*y + 1.4*sin(y*.025+a)+a*2.+side);
  float trace = 129.+k*16. + 25.*t + 24.*billow;
  trace -= 53.*exp(-.00081*(y+10.)*(y+10.));
  float h = abs(p.x) - trace + 11.*curl;
  float crest = 1.-smoothstep(.2,3.2+3.8*t,abs(h));
  float skirt = 1.-smoothstep(1.,19.+18.*t,abs(h-4.));
  float broken = smoothstep(-.30,.36,curl*.49+billow+.19*sin(a+.068*p.y));
  float mask = smoothstep(-222.,-131.,p.y)*(1.-smoothstep(50.,175.,p.y));
  mask *= smoothstep(62.,112.,abs(p.x));
  vec3 hue = mix(vec3(.36,.15,.58),vec3(.70,.49,.90),crest);
  return vec4(hue,mask*broken*(.32*skirt+.15*crest));
}

// Narrow the mist into wispy tails below each wrist. Even a distant hand
// should still have a connection to the fog when the main bank flows past.
vec4 wake(vec2 p,float air) {
  float density = 0.;
  vec2 high = p + vec2(14.,18.)*air;
  for(int i=0;i<9;i++) {
    vec4 root = roots[i];
    if (root.w<.01) continue;
    vec2 h = high-root.xy;
    h.x += sign(root.x)*max(0.,h.y)*.44;
    h.x += 10.*sin(.067*h.y + cycle*TAU*2.+float(i));
    h.y *= .60;
    float depth = length(h)/root.z;
    float trail = 1. - smoothstep(.12,1.55,depth+.5*air);
    density = max(density,trail*root.w);
  }
  vec3 color = mix(vec3(.15,.082,.29),vec3(.38,.22,.59),.44+air);
  return vec4(color,.79*density);
}

// Keep the plume outside Guilty from washing over a neighbour. The
// inverse relative transform follows the fan as the cursor changes focus.
float clearance(vec2 p,vec4 xform) {
  if (dot(xform.zw,xform.zw)<.001) return 1.;
  vec2 q=xform.xy+xform.zw*p.x+vec2(-xform.w,xform.z)*p.y;
  vec2 b=abs(q)-vec2(121.,182.);
  float edge=length(max(b,vec2(0.)))+min(max(b.x,b.y),0.)-29.;
  float cost=length(q-vec2(-126.,-172.))-45.;
  return smoothstep(.5,9.,min(edge,cost));
}

void fragment() {
  vec2 p=(UV-.5)*vec2(600.,640.);
  vec2 q=abs(p)-vec2(112.,171.);
  float d=length(max(q,vec2(0.)))+min(max(q.x,q.y),0.)-35.;
  float radius=mix(63.,38.,nestled);
  if(d>radius) discard;
  float distance_to_rim=d+max(0.,d)*(.14+.55*nestled);
  vec4 far=vapor(p,distance_to_rim,1.);
  vec4 near=vapor(p,distance_to_rim,0.);
  float outside=smoothstep(-27.,5.,d);
  far.a*=.91*outside;
  vec4 first = wisp(p,1.);
  vec4 last = wisp(p,0.);
  vec4 result=over(far,first);
  if (reaching) {
    vec4 data=texture(hands,UV);
    float exposure=data.b;
    float tip=data.g;
    float air=plume(p/vec2(101.,174.)+vec2(.45,cycle*2.));
    vec4 tail=wake(p,air);
    tail.a*=smoothstep(-30.,1.,d);
    result=over(result,tail);
    float pass = .5+.5*sin(.057*p.y+.021*p.x+TAU*3.*cycle+air*3.8);
    float veil = smoothstep(.45,1.,pass)*smoothstep(.05,.80,near.a+.32+air);
    float lift=exposure+.27*tip-.26+.42*air-.34*near.a-.33*veil;
    float emerge=smoothstep(-.13,.68,lift)*smoothstep(.10,.83,tip);
    float clear=smoothstep(.12,.95,lift);
    vec3 tones;
    if (painted) {
      // Use only the outer silhouette. Keep one fine, flat brush edge on
      // the tips without drawing highlights along the joints of the mesh.
      float paint = 1. - texture(hands,UV-vec2(.28,1.1)/vec2(600.,640.)).a;
      tones = mix(vec3(.716,.545,.935),vec3(.877,.753,1.),paint*tip);
    } else {
      tones = mix(vec3(.46,.38,.62),vec3(.99,.97,1.),data.r);
    }
    vec3 hand=mix(vec3(.34,.18,.52),tones,.17+.83*clear);
    float opacity = data.a*emerge*smoothstep(.02,.28,exposure);
    result=over(result,vec4(hand,opacity));
    near.a*=1.-.57*clear*tip*opacity;
    near.a=max(near.a,tail.a*(.59+.46*veil));
    last.a+=.25*veil*max(near.a,tail.a)*(1.-last.a);
  }
  near.a*=.73;
  result=over(over(result,near),last);
  result.a*=1.-smoothstep(.61*radius,radius,d);
  // The lower rail is narrow. Reserve the entire text box, including
  // strings that wrap differently from the short Chinese preview.
  float text_band=smoothstep(29.,51.,p.y)*(1.-smoothstep(151.,169.,p.y));
  result.a*=1.-text_band*(1.-smoothstep(122.,129.,abs(p.x)));
  if (d> -5.) {
    float mask=min(clearance(p,left_card),clearance(p,right_card));
    result.a*=mix(1.,mask,smoothstep(-5.,-1.,d));
  }
  COLOR*=result;
}
