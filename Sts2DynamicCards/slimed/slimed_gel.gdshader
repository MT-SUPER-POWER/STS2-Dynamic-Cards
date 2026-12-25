shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform vec2 foot;
uniform float tether;
uniform vec2 skin_lag;
uniform vec2 tip_lag;
uniform float angle;
uniform float lift;
uniform float recoil;
uniform float snap;
varying vec2 local_position;

void vertex() {
  local_position = VERTEX;
}

// Soft unions preserve a continuous meniscus between the drops and their film.
float weld(float a, float b, float radius) {
  float k = max(radius - abs(a-b),0.) / radius;
  return min(a,b) - k*k*radius*.25;
}

float oval(vec2 p, vec2 r) {
  // The long axis of a flat pool must not stretch its halo across the screen.
  float radius = min(r.x,r.y);
  vec2 segment = r - radius;
  float capsule = length(p-clamp(p,-segment,segment)) - radius;
  return mix(capsule,(length(p/r)-1.) * radius,.63);
}

// The stem is pinned to the frame. Its shoulder follows the skin while the
// round, heavier end carries on moving. Stretching also narrows the neck.
float drop(vec2 p, float height, float r, float drift, float weight, inout float shine) {
  vec2 tip = vec2(drift, height) + tip_lag * weight;
  tip.y = max(tip.y, height*.43);
  float u = clamp(dot(p,tip)/dot(tip,tip),0.,1.);
  vec2 bend = (skin_lag - .38*tip_lag) * weight * vec2(.92,.32);
  bend -= tip * dot(tip,bend) / dot(tip,tip);
  vec2 spine = tip*u + 4.*u*(1.-u)*bend;
  float radius = r*clamp(sqrt(height / length(tip)),.78,1.18);
  vec2 bulb = (p-tip)/radius;
  float spot = length((bulb + vec2(.39,.30))*vec2(1.38,.9));
  shine = max(shine,1.-smoothstep(.09,.29,spot));
  float neck = length(p-spine) - radius*(.45 + 1.16*pow(1.-u,3.));
  return weld(neck,length(p-tip)-radius,radius*.72);
}

// A continuous coat follows the four rounded corners. Slow swells carry
// the film down the rails, with more of it collecting on the low side.
float coat(vec2 p) {
  float side = sign(p.x);
  float rail = smoothstep(104.,144.,abs(p.x));
  float t = phase*1.7 + side*1.85;
  float descent = fract(.17*phase + .32*side);
  float front = p.y + 160. - 360.*descent;
  float swell = (1.-smoothstep(0.,38.,abs(front))) * sin(PI*descent);
  float wave = sin(.047*p.y-t) + .43*sin(.088*p.y+t*.57);
  float weight = (1.+side*skin_lag.x*.047);
  float width = mix(5.3+1.2*sin(.052*p.x-phase), (5.1+1.65*wave+3.7*swell)*weight, rail);
  float shift = mix(1.2*sin(.06*p.x+phase)+.22*skin_lag.y, 1.4*wave+2.*swell+.18*side*skin_lag.x, rail);
  float crown = 1.-smoothstep(-195.,-130.,p.y);
  width = max(3.45,mix(width, 4.8+1.35*cos(.044*p.x+phase), crown));
  shift = clamp(shift, -.46*width, .46*width) + 2.*(1.-rail);
  vec2 corner = max(abs(p)-vec2(124.,184.),vec2(0.));
  float center = length(corner)-21.-shift;
  // Round the ridge as well as the outline so the moving highlight
  // does not switch normals abruptly across the middle of a thin rail.
  return sqrt(center*center+3.) - sqrt(width*width+3.);
}

// Tiny air pockets stay below the skin, clipped to the thick part of the film.
vec3 pocket(vec2 p, float r) {
  float d = length(p)-r;
  float edge = 1.-smoothstep(.12,.85,abs(d));
  float light = 1.-smoothstep(.2,1.,length(p+vec2(.37,.42)*r));
  return vec3(.29,.33,.05)*edge + vec3(.56,.5,.39)*light
    - vec3(.13,.11,.0)*(1.-smoothstep(-1.,0.,d));
}

float overhangs(vec2 p, float d, inout float shine) {
  float side = sign(p.x);
  float x = abs(p.x);
  float cycle = 1.58*phase+side*1.7;
  // The two shelves wrap around the portrait corners into the side rails.
  vec2 ledge = vec2(x-96.,p.y-13.-1.4*sin(.058*x+cycle)-.18*skin_lag.y);
  d = weld(d,oval(ledge,vec2(45.,6.4+.95*cos(cycle))),10.);
  d = weld(d,oval(vec2(x-139.,p.y-10.),vec2(10.,21.)),9.);
  float bounce = 8.*lift+7.*recoil;
  if (p.x < 0.) {
    d = weld(d,drop(p-vec2(-66.,13.),24.+6.*sin(cycle)+bounce,7.1,1.7*sin(phase),.60,shine),10.);
    d = weld(d,drop(p-vec2(-149.,-77.),39.+7.*sin(cycle)+bounce,7.6,-16.+2.*cos(cycle),.98,shine),11.);
  } else {
    d = weld(d,drop(p-vec2(87.,13.),39.+8.*sin(cycle)+bounce,8.8,2.5*sin(phase*1.4),.84,shine),11.);
    d = weld(d,drop(p-vec2(147.,10.),54.+6.*cos(cycle)+bounce,8.1,18.+3.*sin(cycle),1.02,shine),11.);
  }
  return d;
}

// A strand has two fixed endpoints. As it stretches, the middle narrows
// first. After rupture both free ends pull back to their respective anchors.
float strand(vec2 p, vec2 root, vec2 anchor, float width, float delay) {
  vec2 axis = anchor - root;
  float len = max(length(axis),.01);
  vec2 dir = axis / len;
  float u = clamp(dot(p-root,dir)/len,0.,1.);
  float age = snap-delay;
  float gap = smoothstep(0.,.27,age)*(1.-smoothstep(.66,.86,snap));
  float cut = .48 + .08*sin(root.x);
  if (u < cut) {
    u = min(u,cut*(1.-gap));
  } else {
    u = max(u,mix(cut,1.,gap));
  }
  float ends = abs(2.*u - 1.);
  float tension = smoothstep(9.,70.,len);
  // Long pulls leave a fine, supple neck between the two wet ends.
  float stretch = smoothstep(120.,380.,len);
  float core = smoothstep(10.,14.,width);
  float neck = mix(.19,.106+.079*core,stretch);
  float radius = width * (neck + 1.2/max(len,7.) + .44 * pow(ends,3.+stretch*6.));
  // One thicker bead drains down the central filament.
  float flow = fract(phase*.39);
  radius += 3.9*core*stretch*sin(PI*flow)*(1.-smoothstep(0.,15.,abs(u-flow)*len));
  vec2 line = root + u*axis;
  // Bend across the strand, not along its length. Its centre stays connected
  // even on a fast diagonal drag where both endpoints are far apart.
  vec2 normal = vec2(dir.y,-dir.x);
  float swing = dot(normal,tip_lag) * .36 + 3.6*sin(phase*2.6+root.x) + 7.*recoil;
  // Gravity bows a diagonal pull downward. The finer strands gather
  // into the central one as the card moves away from the hand.
  float sag = min(min(.21*len,96.),.27*max(axis.y,0.))*dir.x;
  swing += stretch * (8.*sin(phase*1.65 + root.x*.012) - sag - .29*(root.x+11.)*dir.y);
  line += normal * sin(u*PI)*tension*swing;
  float d = length(p-line) - radius;
  if (age > 0. && age < .44) {
    vec2 debris = mix(root,anchor,cut) + normal * sin(cut*PI)*tension*swing;
    debris += vec2(sin(root.x)*40.,344.*age-38.)*age;
    float bead = width * .34 * smoothstep(0.,.08,age) - 9.*smoothstep(.24,.44,age);
    d = min(d,length(p-debris) - bead);
  }
  return d;
}

void fragment() {
  vec2 p = local_position;
  // Early cutout inside the portrait center, well clear of the coat and overhangs.
  if (abs(p.x) < 86. && p.y > -165. && p.y < -30.) {
    discard;
  }
  float d = coat(p);
  float shine = 0.;
  float opacity = 1.;
  bool top_half = p.y < 140.;
  bool is_held = false;
  vec2 base = vec2(0.);
  if (top_half) {
    if (p.y >= -125.) {
      d = overhangs(p,d,shine);
    }
  } else {
    d = weld(d,drop(p-vec2(-108.,204.),24.+6.*cos(phase*1.83)+9.*lift,8.,-3.,1.06,shine),10.);
    d = weld(d,drop(p-vec2(111.,204.),14.+4.*sin(phase*2.1)+7.*lift,6.4,1.5,.65,shine),9.);
    vec2 held = foot-vec2(0.,217.);
    float held_len = length(held);
    base = p-vec2(0.,210.)-.48*held;
    base.y -= 2.2*sin(base.x*.06+phase) + .8*cos(.115*base.x-1.46*phase);
    float rest = weld(d,oval(base,vec2(92.,8.7+1.6*sin(phase+.091*base.x))),11.);
    if (held_len > 0.001) {
      is_held = true;
      // The pool stays planted as the card tilts. The hanging ends and
      // the middles of the strands are free to swing between the anchors.
      vec2 tangent = vec2(cos(angle),-sin(angle));
      vec2 floor_delta = p-foot;
      vec2 floor_pos = vec2(dot(floor_delta,tangent),dot(floor_delta,vec2(-tangent.y,tangent.x)));
      floor_pos.y -= .78*sin(floor_pos.x*.066+phase);
      float reach = smoothstep(120.,425.,held_len);
      float spread = 1. - .89*reach;
      float card = d;
      d = weld(d,oval(floor_pos,vec2((82.+3.*sin(phase))*(1.-.69*reach),5.2+recoil)),17.);
      d = weld(d,strand(p,vec2(-65.,205.),foot-52.*spread*tangent,8.,.0),8.);
      d = weld(d,strand(p,vec2(-11.,205.),foot-22.*spread*tangent,14.,.13),11.);
      d = weld(d,strand(p,vec2(51.,205.),foot+58.*spread*tangent,10.,.065),9.);
      d = mix(rest,d,smoothstep(0.,17.,held_len));
      // Keep the rim and free drops opaque while the attachment lets go.
      opacity = mix(1.,tether,smoothstep(0.,12.,card)*smoothstep(0.,17.,held_len));
    } else {
      d = rest;
    }
  }
  if (d > 26.5) {
    discard;
  }
  // Outside the lit film edge (d >= 1.3), only the soft halo remains.
  // Wide margin (d > 8.0) keeps 2x2 derivative quads intact near the film.
  if (d > 8.0) {
    float glow = .16*exp(-d*.137)*(1.-smoothstep(11.,26.,d));
    COLOR *= vec4(vec3(.41,.77,.058), glow*opacity);
  } else {
    vec3 air = vec3(0.);
    if (d < -0.5) {
      if (top_half) {
        float t = fract(.17*phase + .32*sign(p.x));
        vec2 bead = vec2(abs(p.x)-146.,p.y + 160. - 360.*t);
        air = (pocket(bead,2.6) + pocket(bead+vec2(1.6,6.5),1.35))*sin(t*PI);
      } else if (!is_held) {
        vec2 bead = base-vec2(-38.+4.*cos(phase),.5);
        air = pocket(bead,2.9) + pocket(bead-vec2(7.,1.6),1.3) +
          pocket(base-vec2(46.+3.*sin(phase),2.),1.9);
      }
    }
    // Toon shading across the thickness, with a moving reflection on wet edges.
    vec2 gradient = vec2(dFdx(d),dFdy(d)) / max(.001,length(dFdx(p)));
    float light = dot(gradient,vec2(-.56,-.83)) / max(length(gradient),1.03);
    float deep = smoothstep(-9.,-1.,d);
    float ripple = sin(.048*p.x-.038*p.y+phase*1.8);
    vec3 c = mix(vec3(.16,.45,.044),vec3(.61,.84,.026),.48 + .19*ripple + .2*deep);
    c = mix(c,vec3(.74,.94,.11),smoothstep(.2,.65,light)*deep*.76);
    c = mix(c,vec3(.74,.95,.18),smoothstep(.38,.78,-light)*(1.-smoothstep(.5,2.1,abs(d+2.2)))*.85);
    float glint = smoothstep(.48,.86,light) * (1.-smoothstep(.14,1.45,abs(d+2.1)));
    float streak = smoothstep(.42,.93,sin(.076*p.y-.047*p.x+phase)*cos(.055*p.x+phase*.83));
    c += vec3(.48,.45,.54)*glint*(.4+.75*streak) + vec3(.51,.53,.49)*shine;
    c += air*(1.-smoothstep(-3.,-.9,d));
    c = mix(c,vec3(.06,.21,.04),smoothstep(-1.1,.22,d));
    float film = 1.-smoothstep(.25,1.3,d);
    float glow = .16*exp(-max(0.,d)*.137)*(1.-smoothstep(11.,26.,d));
    COLOR *= vec4(mix(vec3(.41,.77,.058),c,film), max(glow,film)*opacity);
  }
}
