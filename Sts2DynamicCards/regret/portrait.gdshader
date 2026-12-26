shader_type canvas_item;
render_mode unshaded;

uniform vec4 motion;
uniform vec2 tug; // ankle drag, opposing pull
uniform sampler2D mist : repeat_enable, filter_linear;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

float tooth(float x) {
  return abs(fract(x) * 2. - 1.);
}

void fragment() {
  vec2 p = (UV - .5) * vec2(250.,190.) - vec2(0.,73.);
  float pull = motion.y;
  float away = smoothstep(24.,88.,abs(p.x + 8.));
  // Keep the sword tip and the planted foot still as the shoulders drop.
  float torso = (1. - smoothstep(-65.,6.,p.y)) * (1. - away);
  vec2 sample_at = p - vec2(-.36,1.) * motion.z * torso;
  sample_at.y += away * (3.5 - 2. * pull) * sin(p.x * .036 + motion.x * 1.25);

  // At one card the ankle skids left while the shoulders counterbalance.
  // At two or three the sword arm and hip pull apart without breaking.
  float heel = smoothstep(-66.,3.,p.y) * (1. - smoothstep(10.,60.,p.x));
  float lean = smoothstep(-84.,-40.,p.y);
  float strain = 1. - smoothstep(40.,102.,abs(p.x));
  sample_at.x += (24. * heel - 6. * torso) * tug.x * (1. - away);
  sample_at.y -= 3. * heel * tug.x * (1. - away);
  float planted = 1. - smoothstep(-39.,7.,p.y);
  float twist = strain * planted * tug.y;
  sample_at.x -= mix(15.,-12.,lean) * twist;
  sample_at.y += mix(4.,-3.,lean) * twist;

  // A fault from helmet to hip opens between the opposing grips.
  // The upper and lower halves separate along the painted facets.
  float gap = 100.;
  float break_light = 0.;
  if (motion.w > .001 && p.x > -93. && p.x < 93.) {
    float y = sample_at.y;
    float body = smoothstep(-118.,-97.,y) * (1. - smoothstep(-52.,-23.,y));
    float force = motion.w * body * (1. - smoothstep(42.,88.,abs(p.x)));
    float seam = -12. - .21 * (y + 75.) + 11. * tooth((y + 2.) * .029)
      - 5.6 * tooth(y * .059) + 2.8 * tooth(y * .138);
    float x = sample_at.x - seam;
    float grip = 10.5 + 5. * tooth((y + 7.) * .026) + 1.7 * tooth(y * .11);
    float side = sign(x);
    float split = grip * force;
    // Only the torn edge splinters. Keep the outside of each arm intact.
    sample_at.x -= side * force * mix(grip, 14., smoothstep(11.,22.,abs(x)));
    sample_at.y -= force * (mix(-5.,5.,smoothstep(-89.,-47.,y)) + 3. * side);
    gap = abs(x) - split + 1. - force;
    float chip = tooth(y * .089 + side * .21);
    break_light = force * (.25 + .75 * chip) * (1. - smoothstep(.0,1. + 2.7 * chip,abs(gap)));
  }
  vec2 uv = (sample_at + vec2(0.,73.)) / vec2(250.,190.) + .5;
  vec4 paint = texture(TEXTURE,clamp(uv,vec2(.002),vec2(.998)));
  float armour = smoothstep(.04,.14,paint.b - paint.r) * smoothstep(.23,.37,paint.b);
  float corridor = abs(p.x + 11. + .14 * (p.y + 90.));
  float shade = smoothstep(8.,115.,corridor) * pull;
  paint.rgb *= 1. - shade * .67 * (1. - armour);
  paint.rgb += vec3(.055,.10,.13) * pull * armour * smoothstep(.50,.92,paint.g);
  vec3 opening = mix(vec3(.027,.036,.081),vec3(.068,.128,.166),smoothstep(-113.,-32.,p.y));
  paint.rgb = mix(opening,paint.rgb,smoothstep(-.3,.3,gap));
  paint.rgb += vec3(.28,.54,.68) * break_light;
  // Dark mist layered directly over the painting. Cold light catches
  // the thin crests so they read against the blue-black background.
  vec2 wind = vec2(.052,.021) * motion.x;
  vec2 sky = UV * vec2(1.18,1.76);
  float billow = texture(mist,sky - wind).r - .5;
  float wisp = texture(mist,sky * vec2(1.8,2.3) + wind + vec2(0.,billow * .32)).r - .5;
  float curl = texture(mist,sky * vec2(3.2,4.8) - wind * 1.7 + vec2(.1,wisp * .25)).r - .5;
  float folds = billow * .27 + wisp * .14 + curl * .055;
  float front = UV.y - .75 + .11 * (UV.x - .5) + folds;
  float back = UV.y - .48 - .22 * (UV.x - .5) - folds * .78;
  float rim = (1. - smoothstep(.0,.082,abs(front + .051))) * (.75 + wisp * .56);
  float drift = (1. - smoothstep(.0,.13,abs(back))) * (.5 + billow);
  float dense = smoothstep(-.05,.05,front) * (1. - smoothstep(.07,.24,front));
  float haze = clamp(.6 * dense + .34 * drift + .12 * pull,0.,.8);
  float low = smoothstep(.54,.80,UV.y);
  float through = 1. - armour * (.91 - .50 * low);
  paint.rgb = mix(paint.rgb,vec3(.009,.008,.026),haze * through);
  paint.rgb += vec3(.117,.14,.185) * (rim + .72 * drift) * through;
  COLOR = paint * tint;
}
