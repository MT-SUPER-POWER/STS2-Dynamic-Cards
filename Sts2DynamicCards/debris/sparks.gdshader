shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/debris/orbit.gdshaderinc"

uniform vec3 spark_state; // x = phase, y = heat, z = idle_phase
uniform float flight;
uniform vec2 heading;
uniform vec4 hits[6]; // location, time, magnitude
uniform float variant;
uniform vec4 fragments[17];
uniform bool gpu_idle = false;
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
      root = vec2(-8.,21.) + side*(a-.5)*94. + heading*(start*8.+734.*pow(max(.0,start-.293),2.));
    }
    if (!frame && !final_spray) root = vec2(0.,-73.)+vec2((a-.5)*184.,(b-.5)*117.);
    ray = normalize(-heading+side*(b-.5)*.52);
    if (final_spray && c>.58) ray = normalize(heading+side*(a-.5)*.72);
    p = root + ray*(54.+c*205.)*t;
    extent = vec2(5.+a*34.,.51+1.39*b)*(1.-.62*t);
    shade = max(.0,1.-t*.96);
    alpha = (1.-smoothstep(.21,1.,t))*smoothstep(.0,.07,t);
    if (mod(i,13.)<1.) {
      halo = 1.;
      extent *= vec2(2.,9.);
      alpha *= .48;
    }
  } else if (i>=48.) {
    // Let only a few flecks escape the moving fragments. Keep the rest
    // of the shared batch dormant until the card is actually played.
    float hot = smoothstep(.26,1.20,spark_state.y);
    if (!frame || i>=54.+15.*hot) {
      t = -1.;
      alpha = .0;
      p = vec2(.0);
      ray = vec2(1.,.0);
      extent = vec2(.0);
      shade = .0;
    } else {
      int slot = INSTANCE_ID%9;
      vec4 source;
      if (gpu_idle) {
        vec3 pos = orbit_eval_pos(slot, spark_state.z);
        source = vec4(pos.xy, .0, ORBIT_DATA[slot].w * (1. + pos.z * .0014));
      } else {
        source = fragments[slot];
      }
      t = fract(spark_state.x*(.39+.26*b)+a);
      vec2 up = source.y < -211. ? vec2(.0,-1.) : vec2(sign(source.x),.0);
      vec2 arc = normalize(up*.73+vec2(.68*sin(i*2.),-.95));
      p = source.xy+arc*(source.w*.76+t*(10.+13.*c+12.*hot));
      p.y += 6.*t*t;
      ray = arc;
      extent = vec2(1.1+hot*1.45,.57+.49*a);
      shade = .98-.45*t;
      alpha = sin(3.14159*t)*(.56+.37*hot);
      if (source.w<.5) alpha = .0;
    }
  } else {
    int slot = INSTANCE_ID/8;
    vec4 hit = hits[slot];
    t = (spark_state.x-hit.z)/(.23+.25*b);
    vec2 unit = vec2(cos(6.283*a),sin(6.283*a));
    p = hit.xy + unit*(9.+36.*c)*t*(2.-t)*hit.w + vec2(.0,18.*t*t);
    ray = vec2(unit.x,unit.y+.48*t);
    extent = vec2(1.8+3.9*b,.6+a)*(.65+.41*hit.w);
    shade = .95-.94*t;
    alpha = (1.-smoothstep(.13,1.,t))*min(1.,hit.w*1.48);
    dust = step(.76,c);
    if (INSTANCE_ID%8==0) {
      halo = 1.;
      p = hit.xy;
      extent = vec2(27.,18.)*hit.w;
      alpha *= .96*(1.-smoothstep(.0,.58,t));
      dust = .0;
    }
  }
  if (flight<.0 && ((!frame && abs(p.y+73.)>85.) || (!art && abs(p.x)<130. && abs(p.y)<180.))) alpha = .0;
  if (flight<.0) {
    float rail = max(abs(p.x)-124.,max(22.-p.y,p.y-181.));
    alpha *= smoothstep(.0,max(extent.x,extent.y),rail);
  }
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
