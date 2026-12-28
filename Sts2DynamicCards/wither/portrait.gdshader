shader_type canvas_item;
render_mode unshaded;

uniform sampler2D before : source_color, filter_linear, repeat_disable;
uniform sampler2D artwork : source_color, filter_linear, repeat_disable;
uniform int stage;
uniform float phase;
uniform float focus;
uniform float strike;
uniform float upgrade;
uniform bool changing;
uniform bool animated;
const vec2 SOURCE = vec2(1000.,760.);

#include "pose.gdshaderinc"

varying vec2 screen;
varying vec4 layer;
varying vec4 light;
varying vec4 tint;

vec2 flake(vec2 corner, float i, float form, out vec4 color) {
  float f = fract(i*.618034);
  float k = fract(i*.3487+.33);
  float z = fract(i*.1736+.19);
  bool molt = upgrade < 1.47;
  vec2 origin = mix(vec2(465.,493.), vec2(183.+386.*f,124.+192.*z), k);
  float dt = upgrade - .15 - length(origin-vec2(524.,517.))*.0014;
  if (!molt) {
    dt = strike-.37-z*.16;
    origin = vec2(225.+340.*f,198.+252.*k);
  }
  float life = dt/(.32+.31*k);
  if (life <= .0 || life >= 1. || (!molt && (i>10.+form*8. || form<.5))) {
    color = vec4(0.);
    return vec2(0.);
  }
  float size = (3.+9.*z)*sin(life*PI);
  vec2 spin = vec2(corner.x*cos(4.*life+i),corner.y);
  vec2 drift = vec2((f-.46)*320.,-245.*k-93.)*dt + vec2(0.,239.)*dt*dt;
  color = vec4(mix(vec3(.96,.074,.38),vec3(.49,.89,.81),step(.4,f)),.35+.63*z);
  return origin + drift + turn(spin, life*4.+i)*size;
}

void vertex() {
  tint = COLOR;
  layer = CUSTOM0;
  int pass_id = int(CUSTOM0.x);
  bool front = CUSTOM0.y > .5;
  int finger = int(CUSTOM0.z);
  vec2 p = VERTEX;
  float shock = strike-.39;
  float form = float(stage) - ((changing && animated) ? 1.-smoothstep(.1,1.04,upgrade) : 0.);
  float grip = clench(strike,form);
  float surge = envelope(upgrade, .03,.49,.62,1.18);
  float shade = 1.;
  float flash = envelope(shock, -.064,.016,.062,.29);
  flash += (1.-abs(1.-form)) * .53*envelope(strike,.625,.69,.71,.84);
  if (!animated) {
    if (pass_id > 0) {
      p = vec2(0.);
    }
  } else if (pass_id < 2) {
    p = torso(p, breath(phase,form), envelope(strike,0.,.292,.32,.44), grip, recoil(strike), form);
  } else if (pass_id < 4) {
    p = hand(p, front, finger, form, .0, surge, shade);
    if (pass_id == 2) {
      p += vec2(9.,16.) * (1. + focus - grip*.4);
    }
  } else if (pass_id == 4) {
    p = ribbon(p, form, surge);
    float lit = smoothstep(251.,322.,VERTEX.y) * (.78 + .22*step(.4, CUSTOM0.w));
    tint *= vec4(mix(vec3(.18,.128,.15),vec3(.68,.747,.73),lit), 1.-min(1.,form));
  } else if (pass_id == 5) {
    vec2 tip = NEAR_TIP[finger-1];
    float trace = envelope(strike,.31,.43,.522,.735) * max(0.,form-1.);
    vec2 pos = hand(tip,true,finger,form,p.y*.21,surge,shade);
    vec2 prev = hand(tip,true,finger,form,p.y*.21+.01,surge,shade);
    vec2 n = pos-prev;
    n = vec2(n.y,-n.x) / max(length(n), .01);
    tint *= vec4(1.,.087,.407, trace*(1.-p.y));
    p = pos + n*p.x*(1.-p.y)*6.3*trace;
  } else {
    vec4 color;
    p = flake(p,CUSTOM0.z,form,color);
    tint *= color;
  }
  light = vec4(shade,flash,grip,surge);
  screen = p;
  VERTEX = p;
}

// The artwork is packed without mipmaps. Filter in portrait space, including
// while foreshortening a fingertip at normal hand size.
vec3 paint(sampler2D source, vec2 uv, vec2 dx, vec2 dy) {
  return .25 * (texture(source,uv-dx-dy).rgb + texture(source,uv+dx-dy).rgb +
    texture(source,uv-dx+dy).rgb + texture(source,uv+dx+dy).rgb);
}

// Continue the planes of the coat and the radial cuts of the sky behind the
// hands. Use raw source coordinates so the fill moves with the torso.
vec3 underpaint(vec2 p, bool front, float form) {
  float cloth = 1.-min(form,1.);
  if (front) {
    float d = p.y - p.x*.65 + abs(p.x-224.)*.30;
    float fold = p.x - .42*p.y;
    float plane = .5;
    if (fold > 218. && d < -45.) { plane = .9; }
    if (fold > 182. && d > -87.) { plane = .22; }
    if (d > -44. && fold < 226.) { plane = .18; }
    if (d > 9. && d < 102.-p.x*.12) { plane = .45; }
    if (d > 120.) { plane = .29; }
    if (d > 153.) { plane = .08; }
    if (p.x + .47*p.y > 563. || p.y > 370.+abs(p.x-240.)*.24) { plane = .035; }
    vec3 coat = mix(vec3(.15,.215,.246), vec3(.274,.247,.369), cloth);
    return coat*plane;
  }
  float exposed = max(0.,form-1.);
  float hem = 760. + (p.y-189.)*.45 - max(0.,p.y-335.)*1.11;
  if (p.x < hem || p.x < 718.) {
    return vec3(.008,.013,.022) * step(hem - 40.,p.x);
  }
  float h = clamp(p.y/550.,0.,1.);
  vec3 sky = mix(vec3(.196,.098,.328),vec3(.398,.075,.27),h);
  sky += exposed * vec3(.08,-.073,.05-.07*h);
  vec2 ray = p - vec2(585.,392.);
  float slope = ray.y / max(1.,ray.x);
  float streak = step(.0,ray.x-214.-32.*sin(phase*2.2));
  float edge = min(min(abs(slope+.115),abs(slope+.54)),abs(slope+.99));
  edge = min(edge,abs(slope-.25));
  float wedge = 1.-smoothstep(.0,.006, edge - max(0.,ray.x-252.)*.000128);
  vec3 beam = vec3(.36,-.033,.062) * streak * wedge * (.43+.31*form);
  float intensity = 1.-smoothstep(328.,543.,p.y);
  return sky + (beam + vec3(.27,.002,.066)*(light.y + .45*light.w))*intensity;
}

float hash(vec2 p) {
  vec3 v = fract(vec3(p.xyx) * vec3(.1031,.11369,.13787));
  v += dot(v, v.yzx + 19.19);
  return fract((v.x+v.y)*v.z);
}

float grain(vec2 p) {
  vec2 cell = floor(p);
  vec2 f = fract(p);
  return mix(mix(hash(cell),hash(cell+vec2(1.,0.)),f.x),
    mix(hash(cell+vec2(0.,1.)),hash(cell+vec2(1.,1.)),f.x), f.y);
}

// A broken edge advances from the wrists into the digits. A different
// delay per finger leaves the claw tips to emerge one after another.
float erosion(vec2 p, bool front, float finger) {
  vec2 joint = front ? vec2(524.,517.) : vec2(693.,455.);
  float reach = length(p-joint) / (front ? 510. : 414.);
  float travel = layer.x < .5 ? .15 + .00145*length(p-vec2(495.,445.)) : .08 + .68*reach;
  vec2 cell = vec2(p.x+p.y*.33,p.y-p.x*.29);
  travel += (grain(cell/54.)-.5)*.166 + (grain(cell/15.)-.5)*.068;
  return upgrade - travel - .025 * finger;
}

void fragment() {
  vec2 p = UV*SOURCE;
  int pass_id = int(layer.x+.5);
  bool front = layer.y > .5;
  vec2 dx = dFdx(UV) * .25;
  vec2 dy = dFdy(UV) * .25;
  if (any(lessThan(screen,vec2(0.))) || any(greaterThan(screen,SOURCE))) {
    discard;
  }
  vec2 coord = UV;
  if (pass_id == 3 && !front && p.y>405.) {
    // The visible lower edge of the far forearm is hidden by the near wrist.
    vec2 arm = normalize(vec2(-201.,172.));
    float dist = dot(p-vec2(767.,369.),arm);
    coord -= arm * max(0.,dist-135.)*.86 / SOURCE;
  }
  vec3 c = vec3(1.);
  float alpha = 1.;
  if (pass_id == 1) {
    float form = float(stage) - (changing ? 1.-smoothstep(.24,.77,upgrade) : 0.);
    c = underpaint(p, front, form);
    if (!front && layer.z > .5) {
      alpha = (1.-smoothstep(549.,575.,p.y))*smoothstep(857.,873.,p.x);
      alpha *= 1.-smoothstep(371.,431.,p.y)*min(1.,form);
    }
  } else if (pass_id == 2) {
    c = vec3(.005,.002,.019);
    alpha = .35 * (1.-smoothstep(437.,622.,p.y));
  } else if (pass_id == 0 || pass_id == 3) {
    c = paint(artwork, coord, dx, dy);
  }
  if (animated && (pass_id == 0 || pass_id == 3)) {
    float flash = light.y;
    float clench = light.z;
    float pulse = light.w;
    float crust = 0.;
    float exposed = min(1.,float(stage));
    if (changing && upgrade < 1.24) {
      float cut = erosion(p,front,layer.z);
      vec3 prev = paint(before, coord, dx, dy);
      float contrast = smoothstep(.02,.27,length(prev-c));
      c = mix(prev,c,smoothstep(-.014,.014,cut));
      crust = (1.-smoothstep(.0,.036,abs(cut))) * (.16+.84*contrast);
      if (stage == 1) {
        exposed = smoothstep(-.014,.014,cut);
      }
    }
    float rim = smoothstep(.18,.61,c.r-c.g) * smoothstep(.19,.44,c.b);
    float bone = smoothstep(.08,.44,c.g-c.r*.4) * smoothstep(.15,.61,c.b);
    float tracer = pow(max(0.,cos(p.y*.024+p.x*.006+phase*3.8)),8.);
    if (pass_id == 0) {
      c *= 1. - .14*clench;
      c += rim*vec3(.46,.018,.14)*(flash + pulse*.43 + .08*tracer);
    } else {
      // Suppress bits of sky caught between the fingers on the UV strips.
      float backdrop = smoothstep(-.002,.038,c.r-c.g) * (1.-smoothstep(.40,.59,c.r));
      alpha *= 1.-backdrop*smoothstep(.054,.175,c.b);
      // Light is only visible through the dark gaps between metacarpals.
      vec2 center = front ? vec2(423.,366.) : vec2(790.,306.);
      float palm = 1.-smoothstep(.70,1.,length((p-center)/(front ? vec2(116.,108.) : vec2(56.,59.))));
      float gap = (1.-smoothstep(.065,.21,c.g)) * (1.-rim) * palm * exposed;
      float ember = pow(max(0.,sin(phase*3.6 + .026*p.y - .016*p.x)), 6.);
      c += vec3(.87,.03,.29)*gap*(.21*ember+.65*flash+.32*clench+.43*pulse);
      c *= light.x;
      c += bone * (vec3(.094,.18,.147)*(.15*tracer + .52*pulse + .46*focus)
        + vec3(.29,.16,.22)*flash);
      c += rim*vec3(.61,.046,.23)*(.34*tracer + .93*flash + .32*clench + .44*pulse);
    }
    c += crust * (vec3(.42,.062,.19) + bone * vec3(.06,.34,.28));
  }
  COLOR = vec4(c,alpha) * tint;
}
