shader_type canvas_item;
render_mode unshaded;

// x: current clock, y: grip, z: shoulder displacement, w: outward pull.
uniform vec4 motion;
uniform vec2 reach;
uniform float swell;
uniform float withdraw;
uniform bool art_only;
uniform bool frame_only;
varying vec2 position;
varying float behind;
varying float light;
varying float strand;

float attraction(vec2 p) {
  vec2 d = normalize(p / vec2(150.,211.) + .0001) - reach;
  return (1. - smoothstep(.0,.84,length(d))) * length(reach);
}

// Parameterise the actual rounded rail by distance: two straights and
// two quarter turns, mirrored through the centre for the other half.
vec2 rail(float distance, out vec2 normal) {
  const float arc = 56.54867; // radius 36
  const float half_loop = 560. + 2. * arc;
  float s = mod(distance,2.*half_loop);
  float flip = s < half_loop ? 1. : -1.;
  s = mod(s,half_loop);
  vec2 p;
  if (s < 220.) {
    normal = vec2(0.,-1.);
    p = vec2(s - 110.,-206.);
  } else if (s < 220. + arc) {
    float a = (s - 220.) / 36.;
    normal = vec2(sin(a),-cos(a));
    p = vec2(110.,-170.) + normal * 36.;
  } else if (s < 560. + arc) {
    normal = vec2(1.,0.);
    p = vec2(146.,s - 390. - arc);
  } else {
    float a = (s - 560. - arc) / 36.;
    normal = vec2(cos(a),sin(a));
    p = vec2(110.,170.) + normal * 36.;
  }
  normal *= flip;
  return p * flip;
}

vec4 orbit(vec2 uv, float id, float fork) {
  float u = uv.x;
  float time = motion.x;
  float speed = id == 2. ? -123. : (id == 1. ? 103. : 82.);
  float phase = time * .95 + id * 2.75;
  float tail = (285. + id * 31. + 80. * motion.y) * (1. - .28 * fork);
  float s = time * speed + id * 427. + sign(speed) * ((u - .5) * tail - fork * 41.);
  vec2 n;
  vec2 p = rail(s,n);
  float curl = sin(u * 9.5 + phase + .65 * sin(time * 1.3 + u * 5.));
  float twist = u * 11. - phase * .77;
  float fold = sin(twist + .36 * curl + fork * .64);
  float bell = sin(PI * u);
  float pinch = smoothstep(.24,1.,abs(fold));
  float chase = attraction(p);
  float radius = 4. + fold * (11. + 4. * motion.y) + 4. * curl;
  radius += chase * 14. + swell * 4. + fork * 7. * cos(u * 8. + phase);
  float width = bell * (6.2 + 6.2 * pinch + 4. * motion.y + 5. * chase);
  width *= (1. - .59 * fork) * (.78 + .22 * sin(u * 8.7 + phase));
  // Part of each loop disappears behind the card, then crosses the bevel.
  float back = smoothstep(-.5,.4,cos(twist));
  float glow = .68 + .29 * curl + .32 * chase;
  float overhang = 9. + 11. * smoothstep(10.,48.,p.y);
  float depth = max(-overhang, radius + uv.y * width);
  return vec4(p + n * depth, back, glow);
}

void vertex() {
  behind = 0.;
  strand = CUSTOM1.z;
  if (strand > .5) {
    vec4 arc = orbit(UV,strand,CUSTOM1.w);
    VERTEX = arc.xy;
    behind = mix(arc.z,1.,withdraw);
    light = arc.w;
  } else {
    // VERTEX holds the waist wrap, CUSTOM0 the heel and shoulder poses.
    float wrap = smoothstep(0.,.5,motion.y);
    float close = smoothstep(.5,1.,motion.y);
    VERTEX = mix(mix(CUSTOM0.xy,VERTEX,wrap),CUSTOM0.zw,close);
    float outer = smoothstep(21.,124.,abs(VERTEX.x));
    float wave = motion.x * 1.72 + UV.x * 7.4 + VERTEX.x * .013;
    float chase = attraction(VERTEX) * outer;
    // A moving bend travels from the rail to the figure. At impact
    // the ends bite, straighten, and pull in opposite directions.
    float drift = outer * (1. - .83 * motion.y);
    VERTEX.y += (8. * sin(wave) + 4. * cos(wave * 1.67)) * drift;
    VERTEX.x += 5.2 * cos(wave * .73) * drift;
    VERTEX += chase * reach * 21.;
    VERTEX.y += (1. - outer) * motion.z * .78 * (1. - smoothstep(-38.,8.,VERTEX.y));
    VERTEX += CUSTOM1.xy * motion.w * (1. - .73 * outer);
    // Uncurl the hooked tips first, then reel the entire arm back
    // through its own side of the frame, keeping its outer bend anchored.
    float side = sign(CUSTOM1.x);
    float loose = smoothstep(.0,.34,withdraw) * CUSTOM1.w;
    VERTEX += loose * UV.x * vec2(9. * side, 1.4 * CUSTOM1.y);
    float retract = smoothstep(.04,.94,withdraw);
    float rail_y = CUSTOM1.y < 0. ? -124. : -4.;
    // Bend the palm and fingers together so the tips don't fold through
    // each other when their spread contracts.
    float curl = sin(retract * PI) * (1. - outer * .75);
    VERTEX.y += curl * (CUSTOM1.y * 2. + 5. * sin(VERTEX.x * .04));
    VERTEX.x = mix(VERTEX.x,side * 161.,retract);
    VERTEX.y = mix(VERTEX.y,rail_y,retract);
    light = .73 + .22 * sin(UV.x * 7.1 - motion.x * 1.85) + .3 * chase;
  }
  position = VERTEX;
}

void fragment() {
  float width = fwidth(UV.y);
  float aa = clamp(width,.008,.9);
  float edge = (1. - smoothstep(1. - aa,1.,abs(UV.y))) * (1. - smoothstep(1.,5.,width));
  float rim = .24 + .095 * sin(UV.x * 7.1);
  float shine = 1. - smoothstep(rim,rim + aa,UV.y + 1.);
  vec3 highlight = mix(vec3(.31,.49,.68),vec3(.55,.36,.68),step(.5,strand));
  vec3 ink = mix(vec3(.022,.015,.045),vec3(.115,.063,.18),.4 - .36 * UV.y);
  if (strand > .5) {
    vec2 q = abs(position) - vec2(126.,186.);
    float d = length(max(q,vec2(0.))) + min(max(q.x,q.y),0.) - 20.;
    edge *= mix(1.,smoothstep(-.8,.8,d),behind);
    if (art_only) discard;
  }
  vec2 d = abs(position + vec2(0.,73.)) - vec2(119.,88.);
  if (art_only && max(d.x,d.y) > 0.) discard;
  if (frame_only) edge *= smoothstep(0.,9.,max(d.x,d.y));
  ink = mix(ink,highlight * light,shine);
  edge *= 1. - smoothstep(.74,1.,withdraw);
  COLOR *= vec4(ink,edge);
}
