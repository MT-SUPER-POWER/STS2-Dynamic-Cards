shader_type canvas_item;
render_mode unshaded;

// x: seconds, y: pull, z: shoulder displacement in card units.
uniform vec3 motion;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

void fragment() {
  vec2 p = (UV - .5) * vec2(250.,190.) - vec2(0.,73.);
  float pull = motion.y;
  float away = smoothstep(24.,88.,abs(p.x + 8.));
  // Keep the sword tip and the planted foot still as the shoulders drop.
  float torso = (1. - smoothstep(-65.,6.,p.y)) * (1. - away);
  vec2 sample_at = p - vec2(-.36,1.) * motion.z * torso;
  sample_at.y += away * (3.5 - 2. * pull) * sin(p.x * .036 + motion.x * 1.25);
  vec2 uv = (sample_at + vec2(0.,73.)) / vec2(250.,190.) + .5;
  vec4 paint = texture(TEXTURE,clamp(uv,vec2(.002),vec2(.998)));
  // The painted shadows fan out behind the armour. Preserve its cool highlights.
  float armour = smoothstep(.04,.14,paint.b - paint.r) * smoothstep(.23,.37,paint.b);
  float corridor = abs(p.x + 11. + .14 * (p.y + 90.));
  float shade = smoothstep(8.,115.,corridor) * pull;
  paint.rgb *= 1. - shade * .67 * (1. - armour);
  paint.rgb += vec3(.055,.10,.13) * pull * armour * smoothstep(.50,.92,paint.g);
  COLOR = paint * tint;
}
