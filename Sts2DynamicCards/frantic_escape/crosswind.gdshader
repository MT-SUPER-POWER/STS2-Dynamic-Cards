shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/frantic_escape/current.gdshaderinc"

uniform sampler2D wood : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D clouds : filter_linear_mipmap, repeat_disable;
uniform sampler2D sand : filter_linear_mipmap, repeat_disable;
uniform bool has_wood;
uniform bool has_sand;
uniform bool join_art;
uniform bool back;
varying vec2 local;
varying vec2 place;
varying vec4 ink;
varying vec2 kind;

// Root and fork in the original stump4 sprite. The buried end stays at
// the frame, while the split end reaches into the red ground of the art.
vec2 branch(vec2 uv, out float along) {
  vec2 d = uv-vec2(.28,.9);
  vec2 axis = vec2(.675,-.848);
  along = dot(d,axis)/dot(axis,axis);
  float across = dot(d,vec2(-axis.y,axis.x))/dot(axis,axis);
  vec2 root = vec2(-166.,37.);
  vec2 tip = join_art ? vec2(-61.,-20.) : vec2(-137.,-56.);
  tip += vec2(-3.*pull.y,1.5*pull.x)+vec2(-9.,5.)*scatter;
  vec2 span = tip-root;
  return root + along*span + .99*across*vec2(-span.y,span.x);
}

void vertex() {
  local = VERTEX;
  kind = UV;
  int lane = int(round(UV.x));
  int part = int(round(UV.y));
  vec2 p = vec2(0.);
  ink = vec4(1.);
  float strength = storm.y;
  if (lane<0) {
    if (!back && has_wood) {
      float along;
      p = branch(local,along);
      ink.r = along;
      ink.a = 1.-scatter*.57;
    }
  } else if (lane==5) {
    if (!back) {
      p = (local-.5)*vec2(494.,part==0 ? 102. : 65.);
      p.y += (part==0 ? -9. : -207.)-.092*p.x;
    }
  } else {
    vec2 anchor;
    vec2 extent;
    float alpha;
    float seed = float(lane*5+part)*2.39996;
    float t = storm.x;
    if (lane<3) {
      vec4 gust = gusts[lane];
      float height = lane_height(lane);
      // Two hazy sheets further away. A low, faster scud overtakes them
      // and crosses the lower part of the painting at the planted boot.
      float dx = (float(part)-2.)*46.;
      anchor = vec2(gust.x+dx,height+gust.y+12.*cos(seed));
      anchor.y += 6.*sin(t*1.92+seed)+pull.x*5.;
      extent = vec2(188.+52.*cos(seed),69.+18.*sin(seed));
      if (part<2) extent *= vec2(1.59,.61);
      extent *= gust.z*(.85+.34*strength);
      alpha = gust.w*(.21+.34*strength)*(.84+.16*sin(t*2.11+seed));
      if (lane==2) alpha *= .63*(1.-.62*pull.x);
      if (part<2) alpha *= .65;
      if (back!=(part==3)) alpha = 0.;
    } else if (lane==3) {
      // Sand trapped in the fork seeps out along the lower sill.
      float lift = gust_at(gusts[0],-128.);
      anchor = vec2(-145.+13.*lift,10.-9.*lift);
      extent = vec2(122.+55.*lift,33.+17.*lift);
      alpha = back ? 0. : (.14+.07*strength+.14*lift)*(1.-scatter);
    } else {
      float u = pulse.y;
      bool draw = pulse.x<0.;
      bool kick = pulse.x>0.;
      anchor = vec2(mix(pulse.x,233.,u),kick ? -18.+18.*u : (draw ? -190.+100.*u : 190.-94.*u));
      extent = vec2(142.+161.*u,44.+44.*u);
      alpha = back ? 0. : pulse.z*.60;
    }
    if (alpha>.0001) {
      vec2 offset = (local-.5)*extent;
      p = anchor+offset;
      p.y -= .115*p.x + offset.x*.068*sin(seed+t*1.32);
      p.x -= pull.y*17.;
    }
    ink = vec4(seed, .5+.5*sin(seed+1.54),strength,alpha);
  }
  ink.a *= COLOR.a;
  VERTEX = p;
  place = p;
}

vec4 bark(vec2 uv) {
  vec4 art = texture(wood,uv);
  float edge = 1.-texture(wood,uv-vec2(.010,.013)).a;
  float root = smoothstep(.028,.323,ink.x+.057*(grit(uv*312.)-.5));
  float cast = texture(wood,uv+vec2(.003,-.035)).a*(1.-art.a);
  vec3 dry = vec3(.09,.063,.052)+art.rgb*vec3(.94,.84,.77);
  dry = mix(dry,vec3(.73,.524,.291),edge*.48);
  vec3 color = mix(OCHRE,dry,.29+.71*root);
  float shade = .44*cast*root;
  return vec4(mix(color,vec3(.097,.057,.041),shade),max(art.a*root,shade)*ink.a);
}

vec4 blowing(vec2 uv) {
  float seed = ink.r;
  float t = storm.x;
  vec2 q = uv;
  q.y += .067*sin(uv.x*6.+seed-2.51*t) + .033*sin(13.*uv.x+seed*3.-t*3.4);
  q = clamp(q,vec2(.01),vec2(.99));
  float density;
  if (!has_sand) {
    density = 1.-smoothstep(.04,.51,length(q-.5));
  } else if (kind.y<1.5 && kind.x<3.) {
    // sand_vfx contains three horizontal strips. sand_cloud contains
    // four soft dust silhouettes with irregular, partially transparent edges.
    float row = mod(kind.x+kind.y,3.);
    density = texture(sand,vec2(q.x,(q.y+row)/3.)).a;
  } else {
    float tile = mod(kind.x+kind.y,4.);
    density = texture(clouds,vec2((tile+q.x)/4.,q.y)).a;
  }
  float feather = smoothstep(.0,.17,min(uv.y,1.-uv.y))*smoothstep(.0,.12,min(uv.x,1.-uv.x));
  float fleck = grit(place*1.43-vec2(t*244.,-t*22.));
  vec3 hue = mix(OCHRE,SUNLIT,.17+.38*ink.g+.34*(1.-uv.y));
  float air = .86+.23*fleck;
  float alpha = density*feather*air*ink.a*(.87+.29*storm.y);
  float toe = length((place-vec2(79.,-26.))/vec2(48.,35.));
  alpha *= .35+.65*smoothstep(.30,1.35,toe);
  return vec4(hue,alpha);
}

float noise2(vec2 q) {
  vec2 i=floor(q);
  vec2 f=smoothstep(vec2(0.),vec2(1.),fract(q));
  return mix(mix(grit(i),grit(i+vec2(1.,0.)),f.x),
    mix(grit(i+vec2(0.,1.)),grit(i+vec2(1.)),f.x),f.y);
}

// The faster leading edge peels away from a shallow drifting bed. The
// filaments advect with the sand rather than tracing the frame.
vec4 silt(vec2 uv) {
  float t=storm.x;
  float x=place.x;
  float high=kind.y;
  float force=storm.y;
  vec2 q=vec2(x-187.*t+high*310., (uv.y-.5)*86.);
  float bend=noise2(q*vec2(.009,.028)+t*.36);
  q.y += (bend-.5)*20.+sin(x*.022-t*3.+high)*3.;
  float dunes=noise2(q*vec2(.020,.066)+bend);
  float wisps=noise2(q*vec2(.031,.26)+dunes);
  float grain=grit(q*1.35);
  float gust=gust_at(gusts[int(high)],x);
  float root=1.-smoothstep(6.,111.,abs(x+145.));
  float air=.58*bend+.26*dunes+.16*wisps;
  float lift=clamp(.10+gust*.52+root*.48+.30*force,0.,1.);
  float h=q.y/(11.+17.*lift);
  float bank=smoothstep(.08,.72,air-.32*abs(h)+.14*lift);
  float streak=smoothstep(.27,.87,wisps+.32*dunes)*smoothstep(.18,.78,air);
  float feather=smoothstep(.0,.25,min(uv.y,1.-uv.y));
  float alpha=bank*(.37+.38*streak+.17*grain)+.13*streak*grain;
  alpha *= (.32+.58*force+.13*root+.21*gust)*feather*(1.-.36*high);
  vec3 color=mix(vec3(.63,.463,.269),vec3(.95,.80,.55),.45*dunes+.34*grain+.21*wisps);
  return vec4(color,alpha*ink.a);
}

void fragment() {
  float mask = back ? smoothstep(-1.,2.,edge_distance(place)) : readable(place,join_art);
  vec4 paint;
  if (kind.x<-.5) paint=bark(local);
  else if (kind.x>4.5) paint=silt(local);
  else paint=blowing(local);
  float heel=length((place-vec2(79.,-26.))/vec2(45.,37.));
  if (kind.x>4.5) mask *= .29+.71*smoothstep(.23,1.22,heel);
  paint.a *= mask*margin(place);
  COLOR = paint;
}
