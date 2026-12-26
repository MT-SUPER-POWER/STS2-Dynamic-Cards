shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float elapsed;
uniform float surge;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

void fragment() {
  vec2 p = (UV - 0.5) * vec2(416, 544);
  vec2 corner = abs(p) - vec2(122, 183);
  float d = length(max(corner, vec2(0))) + min(max(corner.x, corner.y), 0.0) - 23.0;
  if (d < -14.0 || d > 34.0) {
    discard;
  }
  // Two wet filaments follow the bevel. A pulse catches the outer edge
  // during the lift. Their motion stays continuous as the pulse fades.
  float angle = atan(p.y * 0.71, p.x);
  float t = phase * 0.39;
  float run = angle + t + surge * sin(elapsed * 4.0) * 0.18;
  float wave = sin(6.0 * run) + 0.52 * sin(13.0 * angle + t * 8.0);
  float stream = 0.5 + 0.5 * sin(4.0 * run + 0.8 * wave);
  float ripple = sin(26.0 * angle + t * 14.0 + 1.3 * wave);
  float swell = pow(max(0.0, sin(14.0 * run + 0.56 * wave)), 6.0);
  float width = 1.15 + 0.90 * stream + 0.30 * ripple + 2.0 * swell + 0.75 * surge;
  float at = d + 0.85 - wave * 1.7 - 0.66 * ripple - 0.52 * width;
  float body = 1.0 - smoothstep(width - 0.5, width + 0.65, abs(at));
  float gloss = 1.0 - smoothstep(0.22, 1.08, abs(at - width * 0.46));
  float thread = 1.0 - smoothstep(0.0, 1.0, abs(d + 5.5 + 1.65 * sin(7.0 * run + wave)));
  float pulse = surge * (0.55 + 0.45 * cos(3.0 * angle + elapsed * 14.0));
  float glow = exp(-abs(d) / (6.0 + 3.0 * surge));
  float shade = smoothstep(-14.0, -6.0, d) * (1.0 - smoothstep(19.0, 33.0, d));
  // Leave the energy jewel and the tips of the ribbon intact.
  shade *= smoothstep(34.0, 45.0, length(p - vec2(-133, -178)));
  shade *= 0.22 + 0.78 * smoothstep(10.0, 30.0, abs(p.y + 149.0));
  vec3 ink = mix(vec3(0.01, 0.32, 0.24), vec3(0.35, 0.86, 0.025), stream * 0.79 + 0.21 * pulse);
  float glint = gloss * body * (0.38 + 0.55 * stream) + thread * (1.0 - stream);
  ink = mix(ink, vec3(0.83, 1.0, 0.29), min(1.0, glint + 0.31 * pulse));
  float alpha = max(body * 0.88, max(glint * 0.75, glow * (0.49 + 0.32 * pulse)));
  COLOR = vec4(ink, alpha * shade) * tint;
}
