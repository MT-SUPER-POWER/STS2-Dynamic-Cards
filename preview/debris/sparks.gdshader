shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float flight;
uniform vec2 heading;
uniform vec4 hits[6]; // location, time, magnitude
uniform float variant;
uniform bool frame;
uniform bool art;

varying flat float alpha;
varying flat float shade;
varying flat float dust;
varying flat float halo;

void vertex() {
  float i = float(INSTANCE_ID);
  vec3 h = fract((i+.82+variant)*vec3(.1346,.7861,.4319));
  h += dot(h,h.zxy+15.38);
  h = fract(h.zyx*(h.xxy+h.yzz));
  float a = h.x, b = h.y, c = h.z;
  vec2 p;
  vec2 ray;
  vec2 extent;
  float t;
  dust = .0;
  halo = .0;
  if (flight>=.0) {
    bool final_spray = art && i>=122.;
    float start = final_spray ? .51+.33*c : .05+.39*c;
    t = (flight-start)/(.22+.26*b);
    vec2 side = vec2(-heading.y,heading.x);
    vec2 root = side*(a-.5)*340. + heading*(.5-c)*302.;
    if (final_spray) {
      root = vec2(-12.,8.) + side*(a-.5)*94. + heading*(start*12.+801.*pow(start-.45,2.));
    }
    if (!frame && !final_spray) root = vec2(0.,-73.)+vec2((a-.5)*184.,(b-.5)*117.);
    ray = normalize(-heading+side*(b-.5)*.52);
    p = root + ray*(54.+c*205.)*t;
    extent = vec2(5.+a*34.,.51+1.39*b)*(1.-.62*t);
    shade = max(.0,1.-t*.96);
    alpha = (1.-smoothstep(.21,1.,t))*smoothstep(.0,.07,t);
    if (mod(i,13.)<1.) {
      halo = 1.;
      extent *= vec2(2.,9.);
      alpha *= .48;
    }
  } else if (i>=48. && frame) {
    // A narrow wisp of mineral dust skims the rim.
    float side = mod(i,2.)<1. ? -1. : 1.;
    t = fract(phase*(.12+.18*c)+a);
    float wave = sin(i+phase*.84);
    vec2 q = vec2(9.*wave,6.*cos(i+phase*.67));
    p = vec2(side*(143.+(b-.32)*17.),-112.+310.*a-33.*t)+q*.67;
    if (i>=142.) p = vec2(248.*a-124.,201.+12.*b-24.*t)+q*.47;
    if (i>=178.) p = vec2(side*(67.+43.*b),134.+41.*a-28.*t)+q;
    dust = step(.29,b);
    shade = .74+.2*wave;
    ray = vec2(cos(i+phase),sin(i+phase));
    extent = vec2(.58+.67*c,.43+.62*b);
    alpha = sin(3.14159*t)*(.28+.49*c);
    if (mod(i,5.)<1.) {
      halo = 1.;
      extent *= 3.9;
      alpha *= .55;
    }
  } else {
    int slot = min(5,INSTANCE_ID/8);
    vec4 hit = hits[slot];
    t = (phase-hit.z)/(.23+.25*b);
    vec2 unit = vec2(cos(6.283*a),sin(6.283*a));
    p = hit.xy + unit*(9.+36.*c)*t*(2.-t)*hit.w + vec2(.0,18.*t*t);
    ray = vec2(unit.x,unit.y+.48*t);
    extent = vec2(1.8+3.9*b,.6+a)*(.65+.41*hit.w);
    shade = .95-.94*t;
    alpha = (1.-smoothstep(.13,1.,t))*min(1.,hit.w*1.48);
    dust = step(.76,c);
    if (i>=48.) t = 2.;
    if (INSTANCE_ID%8==0) {
      halo = 1.;
      p = hit.xy;
      extent = vec2(27.,18.)*hit.w;
      alpha *= .96*(1.-smoothstep(.0,.58,t));
      dust = .0;
    }
  }
  if (flight<.0 && ((!frame && abs(p.y+73.)>85.) || (!art && abs(p.x)<130. && abs(p.y)<180.))) alpha = .0;
  if (t<.0 || t>=1.) alpha = .0;
  VERTEX = alpha < .002 ? vec2(.0) : p+mat2(ray,vec2(-ray.y,ray.x))*(VERTEX*extent);
}

void fragment() {
  vec2 q = abs(UV-.5)*2.;
  float d = q.y+.78*q.x;
  vec3 tint = mix(vec3(1.,.14,.01),vec3(1.,.91,.34),shade);
  tint += vec3(.0,.16,.5)*(1.-smoothstep(.0,.41,d));
  float coverage = 1.-smoothstep(.68,1.,d);
  if (halo>.5) {
    coverage = exp(-4.*dot(q,q))*(1.-smoothstep(.65,1.,length(q)));
    tint = vec3(1.,.27,.012);
  }
  COLOR = vec4(mix(tint,vec3(.72,.58,.51),dust),coverage*alpha*COLOR.a);
}
