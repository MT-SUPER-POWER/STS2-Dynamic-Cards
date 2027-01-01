shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/debris/orbit.gdshaderinc"

// A single canvas batch. UV.x carries the depth of a vertex, UV.y selects
// a rock and pass, RGB encodes a flat face normal. All views share the mesh.
uniform bool bolide;
uniform bool gpu_idle = false;
uniform vec2 idle_state; // x = orbit_phase, y = heat
// Per-view constants. The fourth components are speed, sign and tilt rate.
uniform vec4 tilt_axes[17];
uniform vec4 roll_axes[17];
uniform vec4 spin_phases[17];
uniform vec4 bodies[17]; // xy, spin, radius
uniform vec4 axes[17];   // travel direction, depth, temperature
uniform vec4 traces[80]; // sampled world lines of four fast bodies
uniform int newest;
uniform float clock;
uniform float flight = -1.;
uniform vec2 heading = vec2(.321,-.947);
uniform float size_px = 87.;

varying vec2 point;
varying vec2 disc;
varying float depth;
varying float mode;
varying vec4 shade;
varying vec3 material_pos;
varying vec3 facing;
varying float body_id;

vec3 tumble(vec3 p, vec3 axis, vec2 cs) {
  return p*cs.x + cross(axis,p)*cs.y + axis*dot(axis,p)*(1.-cs.x);
}

vec2 peel(vec2 center, float i, float t) {
  float delay = fract(.754*i+.317);
  float age = max(.0,t-.083*delay);
  vec2 side = vec2(-heading.y,heading.x);
  float u = smoothstep(.0,.43,age);
  float along = dot(center,heading)*(1.-.55*u);
  float across = dot(center,side)*(1.-.84*u);
  float slip = age*age*(1035.+475.*delay);
  if (i==0. || i==2. || i==5. || i==7.) {
    float head = 734.*pow(max(.0,t-.293),2.);
    along = mix(along,head-116.-delay*113.,u);
    across += u*(41.*sin(5.77*i+1.83)+9.*sin(12.*t));
  } else {
    along -= slip;
  }
  return heading*along+side*across;
}

void vertex() {
  int code = int(round(UV.y));
  int index = code%32;
  int kind = code/32;
  float id = float(index);
  float alpha = COLOR.a;
  vec4 pose;
  vec4 dir;
  if (bolide) {
    vec2 offset = vec2(.0);
    float r = size_px;
    float trail = -clock*132.;
    if (index==2) { offset=vec2(-118.+trail*.17,-112.-trail); r=9.; }
    if (index==5) { offset=vec2(138.-trail*.27,-201.-trail*1.3); r=15.; }
    if (index==7) { offset=vec2(84.+trail*.20,-68.-trail); r=7.; }
    pose = vec4(offset,clock*(6.83+id)+1.02+id,r);
    dir = vec4(.0,1.,74.,1.18);
  } else if (gpu_idle && flight < .0) {
    float ip = idle_state.x;
    float h_idle = clamp(.29 + .63 * idle_state.y + .16 * sin(ip * 12.566370614 + id * .79), .13, 1.25);
    if (kind == 3) {
      pose = vec4(.0);
      dir = vec4(.0, 1., .0, h_idle);
    } else {
      vec2 t_dir;
      vec3 pos = orbit_eval(index, ip, t_dir);
      float b_spin = ip * 6.283185307 * float(2 + (index % 3)) + id * .95;
      float b_rad = ORBIT_DATA[index].w * (1. + pos.z * .0014);
      pose = vec4(pos.xy, b_spin, b_rad);
      dir = vec4(t_dir, pos.z, h_idle);
    }
  } else {
    pose = bodies[index];
    dir = axes[index];
  }
  float burn = max(.0,flight);
  float hot = dir.w;
  mode = float(kind);
  body_id=id;
  material_pos=vec3(VERTEX,UV.x);
  facing=vec3(.0);
  depth = dir.z;
  disc = VERTEX;
  float size = pose.w;
  if (flight>=.0) {
    float end = .345+.015*pose.w+.066*fract(id*1.23);
    size *= 1.-smoothstep(end-.203,end,flight);
    pose.xy = peel(pose.xy,id,flight);
    dir.xy = normalize(mix(dir.xy,heading,smoothstep(.0,.25,flight))+.001);
    depth += 350.*smoothstep(.0,.37,flight);
  }
  if (kind==3) {
    int k = int(round(VERTEX.x));
    int base = index*20;
    int ofs = newest+20-k;
    vec4 at = traces[base+ofs%20];
    vec4 near = traces[base+(ofs+1)%20];
    vec4 far = traces[base+(ofs+19)%20];
    vec2 tangent = (k==0?at.xy:near.xy)-(k==19?at.xy:far.xy);
    vec2 n = normalize(vec2(-tangent.y,tangent.x)+vec2(.0001));
    float age = float(k)/19.;
    float lane = UV.x;
    float band = (index==0 ? 7.4 : (index==1 ? 2.2 : 4.6));
    float width = band*(.05+pow(1.-age,1.8))*(1.-.75*lane);
    point = at.xy+n*(width*VERTEX.y + lane*(band+3.)*(1.-age*.31));
    depth = at.z;
    disc = vec2(age,VERTEX.y);
    float power = (.38+.58*hot)*(1.-smoothstep(.0,.128,burn));
    shade = vec4(1.,.36+.23*lane,.06,power*pow(1.-age,1.3)*at.w);
  } else if (kind==2) {
    // Soft asymmetric wakes under the hot faces.
    float extended = smoothstep(.0,.21,burn);
    vec2 scale = vec2(2.+3.7*extended,1.68);
    vec2 shift = VERTEX*scale-vec2(.28+3.57*extended,.0);
    point = pose.xy+mat2(dir.xy,vec2(-dir.y,dir.x))*shift*size;
    shade = vec4(1.,.23+.21*extended,.043,.65*hot+.35*extended);
  } else {
    vec3 axis = normalize(vec3(.43,.61,.8));
    vec3 local = vec3(VERTEX,UV.x);
    vec3 normal = COLOR.rgb*2.-1.;
    float angle = pose.z;
    if (!bolide) {
      vec4 lean = tilt_axes[index];
      vec4 roll = roll_axes[index];
      vec4 phase = spin_phases[index];
      // The original angle includes drag impulses. Use it as a continuous
      // clock for the two rotations, without moving the center or the wake.
      float slow = angle*lean.w;
      float swing = .84*sin(.73*slow+phase.x)+.52*sin(.37*slow+phase.y);
      angle = (slow+swing)*roll.w+phase.z;
      float tilt = slow*phase.w+phase.x;
      vec2 wobble = vec2(cos(tilt),sin(tilt));
      local = tumble(local,lean.xyz,wobble);
      normal = tumble(normal,lean.xyz,wobble);
      axis = roll.xyz;
    }
    vec2 spin = vec2(cos(angle),sin(angle));
    local = tumble(local,axis,spin);
    normal = tumble(normal,axis,spin);
    facing=local;
    float back = float(kind);
    float rim = max(.0,dot(normal.xy,dir.xy));
    float extent = clamp(size*.14,.72,bolide?4.:2.);
    point = pose.xy+local.xy*(size*(1.+local.z*.073)+back*extent);
    float lum = dot(normal,vec3(-.37,-.71,.53));
    float value = clamp(floor((lum+.65)*2.67)*.25,.0,1.);
    vec3 base = mix(vec3(.13,.08,.117),vec3(.86,.545,.33),pow(value,1.42));
    if (index==2 || index==7 || index==8) {
      base = mix(vec3(.115,.1,.105),vec3(.837,.749,.649),pow(value,1.6));
    }
    if (index>=9) {
      vec3 bright = mod(id,3.)<.5?vec3(1.,.72,.27):vec3(.97,.87,.72);
      base = mix(vec3(.19,.16,.17),bright,.11+.84*value);
    }
    if (bolide) {
      float l = clamp(.43+normal.y*.38+normal.x*.16+value*.26,.0,1.);
      base = mix(vec3(.087,.062,.094),vec3(.59,.28,.154),value*.95);
      base += vec3(.25,.044,.0)*smoothstep(.45,.83,l);
    }
    base = mix(base,vec3(1.,.29,.02),min(1.,hot*smoothstep(.24,.9,rim)));
    base = mix(base,vec3(1.,.89,.41),min(1.,hot*smoothstep(.71,1.,rim)));
    float fired = smoothstep(.07,.42,flight);
    base = mix(base,vec3(1.,.42,.073),fired*.76)+vec3(.15,.28,.09)*fired;
    if (kind==1) {
      float front = dot(normalize(local.xy+vec2(.0001)),dir.xy);
      base = mix(vec3(.086,.047,.091),vec3(1.,.31,.06),smoothstep(-.21,.49,front)*(.52+.42*hot));
      base = mix(base,vec3(1.,.96,.61),smoothstep(.39,.96,front)*min(1.,hot));
    }
    if ((kind==0 && normal.z<=.0) || (kind==1 && normal.z>.0)) size=.0;
    shade=vec4(base,1.);
  }
  if (size<.18 && kind!=3) point = vec2(.0);
  if (kind==3 && burn>.13) point=vec2(.0);
  VERTEX=point;
  shade.a*=alpha;
}

// Three branching mineral seams stay on the turning geometry. The hot
// side is defined in the direction of travel, independent of the spin.
float facet(vec3 p, vec3 axis) {
  float d=dot(p,axis)+.14*abs(p.z*2.+p.x*.63);
  d+=.11*abs(fract(dot(p,axis.zxy)*1.9+.13)-.5);
  return abs(d);
}

// Nearest two sites on the turning stone give each crust plate a stable
// outline. Only the meteor uses this, never the small orbiting rocks.
vec2 crust(vec3 pos) {
  vec3 p = normalize(pos)+.04*sin(11.*pos.yzx+4.*pos.zxy);
  float first = -2.;
  float second = -2.;
  float plate_light = .0;
  for (int k=0;k<18;k++) {
    float z = (float(k)+.5)/9.-1.;
    float a = float(k)*2.39996;
    vec3 site = vec3(vec2(cos(a),sin(a))*sqrt(1.-z*z),z);
    float score = dot(p,site)+.058*sin(float(k)*17.);
    if (score>first) plate_light = fract(float(k)*.38197);
    second = max(second,min(first,score));
    first = max(first,score);
  }
  return vec2(first-second,plate_light);
}

void fragment() {
  vec4 tint=shade;
  if (bolide && mode==.0) {
    float front=facing.y+.19*abs(facing.x);
    float hot=smoothstep(-.52,.81,front);
    float seam=facet(material_pos,vec3(.22,.89,-.39));
    float branch=facet(material_pos,vec3(-.92,.42,.27));
    float seam2=facet(material_pos,vec3(.68,-.31,.76));
    seam=min(seam,min(branch+.014*(1.-hot),seam2+.036*abs(material_pos.y)));
    vec2 cell=crust(material_pos);
    seam=min(cell.x,seam+.025);
    float split=(1.-smoothstep(.003,.017+.015*hot,seam))*(.34+.66*smoothstep(-.68,.47,front));
    tint.rgb*=.38+.45*cell.y;
    float heat=hot*hot;
    float rim=smoothstep(.42,.95,front);
    tint.rgb+=vec3(.38,.055,.004)*heat+vec3(.84,.124,.0)*exp(-seam*17.)*(.42+.58*hot);
    tint.rgb=mix(tint.rgb,vec3(1.,.39+.59*heat,.084+.47*heat),split);
    tint.rgb+=vec3(.54,.24,.011)*rim;
    tint.rgb=mix(tint.rgb,vec3(1.,.93,.56),smoothstep(.72,.94,front)*.83);
    if (body_id>.1) tint.rgb+=vec3(.33,.083,.01);
  }
  if (!bolide && depth<.0) {
    vec2 d=abs(point)-vec2(128.,188.);
    float r=length(max(d,vec2(.0)))+min(max(d.x,d.y),.0)-20.;
    tint.a*=smoothstep(-.5,1.1,r);
  }
  if (mode>2.5) {
    float center=abs(disc.y);
    tint.rgb=mix(vec3(1.,.83,.34),tint.rgb,smoothstep(.19,.64,center));
    tint.a*=.79*(1.-smoothstep(.45,1.,center));
  } else if (mode>1.5) {
    tint.a*=exp(-5.*dot(disc,disc))*(1.-smoothstep(.62,1.,length(disc)));
  }
  COLOR=tint;
}
