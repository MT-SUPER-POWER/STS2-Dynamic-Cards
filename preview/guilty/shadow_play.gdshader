shader_type canvas_item;
render_mode unshaded;

// Coordinates in the installed portrait. All silhouettes and brush edges
// are sampled from TEXTURE. Nothing is drawn onto the banner or the frame.
uniform float cycle;
uniform float freedom : hint_range(0., 1.) = 0.;
const vec2 SIZE = vec2(1000.,760.);
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

vec2 turn(vec2 p, float a) {
  float c = cos(a);
  float s = sin(a);
  return vec2(p.x*c-p.y*s,p.x*s+p.y*c);
}

float phrase(float t, vec4 keys) {
  return smoothstep(keys.x,keys.y,t)*(1.-smoothstep(keys.z,keys.w,t));
}

vec3 sample_art(sampler2D art, vec2 p) {
  return texture(art,clamp(p,vec2(1.),SIZE-1.)/SIZE).rgb;
}

// Blue over red isolates the violet sleeves, green separates the palms
// from the magenta shapes in the sky.
float violet(vec3 c) {
  return smoothstep(.022,.091,c.b-c.r)*smoothstep(-.012,.029,c.g-.47*c.r);
}

// The open hand low on the left of the painting throws a shadow on each
// side of the light. Its original sleeve continues past the image edge.
float cast_hand(sampler2D art, vec2 p, vec2 heel, float angle, float size, float close) {
  vec2 q = turn((p-heel)/size,-angle);
  q += vec2(172.,594.);
  float tip = 1.-smoothstep(526.,584.,q.y);
  q.x += 5.*tip*close;
  q.y -= 4.*tip*close;
  float crop = smoothstep(502.,515.,q.y)*(1.-smoothstep(251.,257.,q.x));
  crop *= smoothstep(67.,168.,q.x);
  crop *= 1.-smoothstep(702.,705.,q.y+.563*q.x);
  float palm = violet(sample_art(art,q))*.54;
  palm += violet(sample_art(art,q+vec2(.68,.33)))*.23;
  palm += violet(sample_art(art,q-vec2(.68,.33)))*.23;
  return palm*crop;
}

// The pulling hands cover the wrist in the original. The narrow section
// above their fingertips supplies the ink exposed as they slide back.
vec3 open_wrist(sampler2D art, vec2 q, vec3 paper) {
  float d = max(q.y-347.,0.);
  float left = 422.+22.*(1.-exp(-d*.040))-.00049*d*d;
  float right = 535.-8.*(1.-exp(-d*.04))+.124*d;
  float x = (q.x-left)/(right-left);
  float u = clamp(x+.032*sin(.021*d)*sin(PI*x),0.,1.);
  vec3 ink = sample_art(art,vec2(422.+113.*u,347.));
  float depth = smoothstep(377.,527.+42.*freedom,q.y);
  ink = mix(ink,sample_art(art,vec2(510.,537.)),depth);
  float edge = 1.-smoothstep(.482,.505,abs(x-.5));
  return mix(paper,ink,edge);
}

void fragment() {
  vec2 p = UV*SIZE;
  float t = cycle*10.;
  float a = TAU*cycle;
  float hold = 1.-freedom;
  // A breath, a tug from each side, then both hands pulling together.
  float try_up = phrase(t,vec4(.18,1.88,2.25,2.7))+phrase(t,vec4(2.96,4.04,4.35,4.91))
               + phrase(t,vec4(5.15,5.94,6.19,6.7))+phrase(t,vec4(7.15,8.55,8.89,9.99));
  float first = phrase(t,vec4(2.13,2.65,2.83,3.74));
  float next = phrase(t,vec4(4.28,4.82,5.02,5.96));
  float both = phrase(t,vec4(6.03,6.59,6.98,8.04));
  float pull = (.65*first+.86*next+both)*hold;
  float grasp_l = phrase(t,vec4(1.48,2.33,2.85,3.63))+phrase(t,vec4(5.42,6.2,6.97,7.95));
  float grasp_r = phrase(t,vec4(3.3,4.33,5.02,5.68))+phrase(t,vec4(5.85,6.5,7.,7.83));
  vec2 grip = vec2(grasp_l,grasp_r)*(1.-smoothstep(vec2(.30,.04),vec2(1.,.82),vec2(freedom)));

  // Root the motion at the wrist. Pin the outer ends and the bottom of
  // the illustration. Keep the original highlights and orange contour.
  float tilt = .068*(grip.x-grip.y)+.026*sin(2.*a);
  float rise = mix(71.,-2.,freedom)+45.*pull-mix(61.,6.,freedom)*try_up+3.*sin(3.*a);
  vec2 travel = vec2(19.*(grip.y-grip.x)+7.*sin(a),rise);
  float center = 1.-smoothstep(120.,405.,abs(p.x-482.));
  float pin = 1.-smoothstep(425.,735.,p.y);
  vec2 pivot = vec2(483.,358.);
  vec2 q = pivot+turn(p-pivot-travel*center*pin,-tilt*center*pin);
  // Do not stretch the edge of the texture above the moving fingertips.
  q.y = max(q.y,7.);
  vec3 base = sample_art(TEXTURE,q);

  // A separate inverse map moves the original violet hands across the
  // wrist. At the bottom it rejoins the unmodified painting.
  float right = mix(step(491.,q.x),smoothstep(403.,584.,q.x),smoothstep(499.,572.,q.y));
  float side = 2.*right-1.;
  float lock = mix(grip.x,grip.y,right);
  float release = mix(smoothstep(.20,.97,freedom),smoothstep(.01,.78,freedom),right);
  float near = 1.-smoothstep(85.,280.,abs(q.x-491.));
  float anchor = 1.-smoothstep(500.,643.,q.y);
  vec2 near_shift = vec2(side*((85.-20.*right)*release-12.*lock),53.*release-47.*lock);
  vec2 far_shift = vec2(side*(22.*freedom-13.*pull),27.*freedom-30.*pull+8.*sin(3.*a+q.x*.015));
  vec2 shift = mix(far_shift,near_shift,near)*anchor;
  shift.x *= smoothstep(0.,105.,min(p.x,SIZE.x-p.x));
  vec2 h = q-shift*mix(smoothstep(346.,446.,q.y),1.,near);
  vec3 crowd = sample_art(TEXTURE,h);
  float center_wrist = smoothstep(366.,399.,h.x)*(1.-smoothstep(648.,684.,h.x));
  vec3 paper = sample_art(TEXTURE,vec2(392.,clamp(q.y,340.,462.)));
  vec3 gap = mix(crowd,paper,center_wrist);
  float under = smoothstep(345.,354.,q.y);
  base = mix(base,open_wrist(TEXTURE,q,gap),under);
  float mask = violet(crowd)*smoothstep(356.,359.,h.y);
  mask *= mix(smoothstep(-1.,3.,side*(h.x-491.)),1.,smoothstep(526.,610.,h.y));
  mask = max(mask,smoothstep(512.,590.,h.y));

  // Negative space between the two large shadows opens with each stage.
  float l = (.50+.10*sin(2.*a+.35)+.32*grasp_l+.17*first+.23*next)*pow(hold,.72);
  float r = (.48+.14*cos(3.*a)+.48*grasp_r)*hold;
  vec2 left = vec2(-265.+406.*l,526.-57.*l+34.*sin(2.*a));
  vec2 right_heel = vec2(-307.+432.*r,215.+85.*r+38.*cos(a));
  float west = cast_hand(TEXTURE,p,left,-.06+.29*l,4.64,l);
  float east = cast_hand(TEXTURE,vec2(SIZE.x-p.x,p.y),right_heel,.76-.18*r,3.22,r);
  float shade = max(west,east*.88)*smoothstep(.0,.23,hold);

  float gold = smoothstep(.01,.18,base.r-base.b);
  float ink = 1.-smoothstep(.08,.19,max(base.r,base.b));
  float body = max(gold,ink);
  // Split the shaft into angled facets that share the existing palette.
  float beam_x = 554.-p.y*.21 + 27.*sin(a);
  float width = 33.+freedom*114.+43.*try_up-21.*pull+p.y*.31;
  float x = p.x-beam_x;
  float light = 1.-smoothstep(width-3.,width+5.,abs(x));
  float slit = 1.-smoothstep(6.,10.,abs(x+width+20.+.035*p.y));
  float seam = 1.-smoothstep(0.,17.,abs(x-width-22.-.018*p.y));
  float fade = 1.-smoothstep(52.,612.,p.y);
  float sun = (.37+.41*freedom+.20*try_up-.19*pull)*fade;
  vec3 lilac = sample_art(TEXTURE,vec2(205.,570.));
  vec3 sky_dark = sample_art(TEXTURE,vec2(273.,660.));
  vec3 warmth = sample_art(TEXTURE,vec2(449.,293.));
  vec3 glow = mix(lilac,warmth,.06+.56*freedom*fade);
  float air = 1.-smoothstep(166.,427.,abs(x)/(1.+.35*freedom));
  float streak = 1.-smoothstep(17.,22.,abs(x+.61*width-.096*p.y));
  float strength = sun*(light*.31+slit*.31+seam*.13+air*.26+streak*.09);
  strength += .14*freedom*freedom*light*(1.-smoothstep(37.,292.,p.y));
  // A little reflected violet between the fingers keeps their negative
  // shapes readable when a neighbour hides the right side of the card.
  float backlight = hold*(.14+.10*pull)*air*smoothstep(10.,218.,p.y)*(1.-smoothstep(348.,563.,p.y));
  vec3 lit = base+(strength*glow+backlight*lilac)*(1.-body);
  float dusk = .42+.37*hold+.18*max(l,r);
  vec3 umbra = mix(base*.45,sky_dark*.80,.55);
  lit = mix(lit,umbra,shade*dusk*(1.-.81*body));
  float shine = (.10+.21*freedom+.12*try_up)*fade*light;
  lit += (vec3(1.)-lit)*shine*gold*smoothstep(.27,.89,base.g);
  // Only the lighter painted facets on the crowd catch the returning light.
  float reflection = smoothstep(.54,.89,crowd.b)*(1.-smoothstep(112.,435.,abs(x)));
  crowd += glow*reflection*(.04+.13*freedom);
  COLOR = vec4(mix(lit,crowd,mask),1.)*tint;
}
