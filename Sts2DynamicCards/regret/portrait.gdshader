shader_type canvas_item;
render_mode unshaded;

uniform vec4 motion;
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
  COLOR = paint * tint;
}
