shader_type canvas_item;
render_mode unshaded;

uniform float time;
varying flat float kind;
varying flat float age;
varying flat float seed;
varying flat float opacity;

float hash(vec2 p) {
  vec3 h = fract(p.xyx*vec3(.1031,.103,.0973));
  h += dot(h,h.yzx+33.33);
  return fract((h.x+h.y)*h.z);
}

float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f*f*(3.-2.*f);
  return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}

void vertex() {
  float i = float(INSTANCE_ID);
  vec3 h = fract(vec3(i+.21)*vec3(.186,.344,.731));
  h += dot(h,h.yzx+23.);
  h = fract((h.xxy+h.yzz)*h.zyx);
  float side = mod(i,2.)<1. ? -1. : 1.;
  seed = h.y;
  vec2 p;
  vec2 axis;
  vec2 extent;
  float t = time;
  if (i<24.) {
    // Lobes of incandescent gas billow up through the initial flash.
    // Their scalloped edges break into the lower, slower cloud of dirt.
    kind = 3.;
    t -= h.z*.031;
    age = clamp(t/(.28+.27*h.x),.0,1.);
    float rise = 1.-pow(1.-age,2.);
    float spread = (i-11.5)/13.;
    p = vec2(spread*(91.+215.*rise),-11.-(1.-abs(spread)*.77)*rise*(138.+194.*h.z));
    p.x += 96.*rise*(1.-abs(spread));
    float radius = (68.+69.*h.y)*smoothstep(.0,.17,age)*(1.-.22*age);
    extent = vec2(radius,radius*1.1);
    axis = vec2(cos(side*age),sin(side*age));
    opacity = 1.-smoothstep(.42,1.,age);
  } else if (i<76.) {
    // Two banks of turbulent dust, flattened at their feet. The outward
    // roll slows much faster than the lofted fine ash.
    kind = 0.;
    t -= h.z*.2;
    age = clamp(t/(.53+h.y*.39),.0,1.);
    float roll = 1.-pow(1.-age,3.);
    float a = side*(h.z+.62*age);
    float distance = (68.+roll*(86.+h.x*283.));
    p = vec2(side*distance,(h.y-.56)*51.-roll*(26.+h.z*72.));
    if (i>=40.) p += vec2(roll*218.,21.*roll);
    if (i<40.) p *= vec2(.46,1.25);
    float w = (.47+.78*roll)*mix(36.,94.,h.x);
    extent = vec2(w*(1.+.34*age),w*(.56+.4*h.z));
    axis = vec2(cos(a),sin(a));
    opacity = smoothstep(.0,.083,t)*(1.-smoothstep(.11,.94,age))*.59;
  } else if (i<119.) {
    // Angular slabs under ballistic gravity. Broad pieces climb less far.
    kind = 1.;
    t -= .12*h.x;
    float width = 4.3+21.*h.y*h.y;
    vec2 v = vec2(177.+side*(85.+803.*h.x),-(416.+753.*h.z)+width*7.);
    age = clamp(t/(.74+.59*h.z),.0,1.);
    p = vec2(side*h.z*124.,-18.)+v*t+vec2(.0,970.*t*t);
    float spin = i+side*t*(4.+11.*h.y);
    axis = vec2(cos(spin),sin(spin));
    extent = vec2(width,width*(.48+.45*h.x));
    opacity = 1.-smoothstep(.63,1.,age);
  } else {
    kind = 2.;
    t -= .15*h.z;
    age = clamp(t/(.4+h.z*.54),.0,1.);
    float a = h.y*3.40-.22;
    float push = 1.-pow(1.-age,2.);
    vec2 normal = vec2(cos(a),-sin(a));
    float v = 140.+512.*h.x;
    p = normal*(push*v+16.)+vec2(32.*age,182.*age*age);
    axis = normalize(normal*v*(1.-age)+vec2(15.,182.*age));
    extent = vec2((5.+38.*h.y)*(1.-age),1.+1.63*h.z);
    if (i>203.) extent *= vec2(.18,1.25);
    opacity = 1.-smoothstep(.3,.96,age);
  }
  if (t<.0) opacity = .0;
  VERTEX = opacity>.001 ? p + mat2(axis,vec2(-axis.y,axis.x))*(VERTEX*extent) : vec2(.0);
}

void fragment() {
  vec2 p = (UV-.5)*2.;
  vec3 c;
  float a = opacity;
  if (kind>2.5) {
    vec2 q = p*2.6+vec2(10.*seed,age*2.9);
    float cloud = .68*noise(q)+.32*noise(q*3.7);
    float d = length(p)+.46*(cloud-.5);
    float temp = .91-age+.43*p.y-.5*d+.71*(cloud-.5);
    c = mix(vec3(.27,.094,.095),vec3(.95,.19,.016),smoothstep(-.19,.1,temp));
    c = mix(c,vec3(1.,.64,.045),smoothstep(.04,.27,temp));
    c = mix(c,vec3(1.,1.,.71),smoothstep(.36,.59,temp));
    if (d>.69) c += vec3(.71,.23,.0)*(1.-age);
    a *= 1.-smoothstep(.63,.84,d);
  } else if (kind<.5) {
    vec2 q = p*3.1 + vec2(18.*seed,age*1.8);
    float cloud = noise(q)*.61+noise(q*2.2)*.27+noise(q*5.4)*.12;
    float d = length(p)+.43*(cloud-.48);
    a *= 1.-smoothstep(.38,1.,d);
    float warmth = 1.-smoothstep(.0,.58,time);
    c = mix(vec3(.17,.12,.16),vec3(.66,.45,.32),.45*seed+.59*cloud);
    c += vec3(1.,.31,.028)*warmth*(.71+cloud*.49);
    c += vec3(.43,.26,.17)*smoothstep(.62,.92,d);
  } else if (kind<1.5) {
    float d = max(abs(p.x)-p.y*.18,max(abs(p.y)+.22*p.x,.68*abs(p.x)+.76*abs(p.y)));
    if (d>.83) discard;
    c = mix(vec3(.082,.053,.082),vec3(.32,.206,.169),seed);
    if (p.x+p.y*1.29<.0) c += vec3(.14,.097,.055);
    if (d>.65 && p.y<.29) c += vec3(1.,.37,.033)*(1.-age);
    if (d>.76 && p.y>.0) c *= .49;
  } else {
    a *= 1.-smoothstep(.4,1.,abs(p.x)+abs(p.y));
    c = mix(vec3(1.,1.,.63),vec3(1.,.13,.005),age);
  }
  COLOR = vec4(c,a*COLOR.a);
}
