shader_type canvas_item;
render_mode unshaded;

uniform float drain;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

void fragment() {
  vec2 size = vec2(250.0, 190.0);
  vec2 hub = vec2(125.0, 92.0);
  vec2 p = UV * size - hub;
  float r = length(p) / 110.0;
  float angle = atan(p.y, p.x + 0.0001);
  vec3 ink = texture(TEXTURE, UV).rgb;

  // Three tongues of liquid wrap into the emblem. The leading edge
  // travels farther than the fluid behind it as the pool empties.
  float pull = smoothstep(0.0, 0.94, drain);
  float turn = pull * (2.15 - 1.05 * min(r, 1.0));
  float spin = 3.0 * (angle - turn + r * 1.62) + 0.49 * sin(angle * 5.0 + drain * 7.0);
  float strand = 0.5 + 0.5 * cos(spin);
  float stretch = smoothstep(0.08, 0.41, drain) * (1.0 - smoothstep(0.61, 0.91, drain));
  float edge = mix(1.51, -0.15, pull) + stretch * (strand - 0.44) * 0.34 - r;
  float wet = smoothstep(-0.10, 0.08, edge);

  // Only displace the pool outside the printed mark. The three dark
  // hooks stay in the same place as the last green drains out from under them.
  vec2 spun = vec2(p.x * cos(turn) + p.y * sin(turn), p.y * cos(turn) - p.x * sin(turn));
  vec2 uv = (hub + spun * (1.0 + 0.67 * pull)) / size;
  vec3 swirl = texture(TEXTURE, 1.0 - abs(mod(uv, 2.0) - 1.0)).rgb;
  float mark = 1.0 - smoothstep(0.96, 1.13, length(p / vec2(70,65)));
  // The source has a green gradient. A flat brightness threshold would
  // erase the gold and dark strokes on the lower half of the symbol.
  float symbol = mark * smoothstep(0.02, 0.19, 0.33 + 0.59 * UV.y - ink.g);
  float trim = mark * smoothstep(0.39, 0.59, ink.r - 0.26 * UV.y);
  vec3 fluid = mix(swirl, ink, mark);
  vec3 dry = mix(vec3(0.036,0.19,0.17), vec3(0.21,0.38,0.23), UV.y);
  dry *= 0.90 + 0.23 * ink.g;
  dry = mix(dry, vec3(0.011,0.064,0.063), symbol);
  dry += vec3(0.17,0.18,0.056) * trim;
  float shadow = exp(-abs(edge + 0.066) * 18.0);
  float lip = exp(-abs(edge - 0.022) * 44.0);
  vec3 result = mix(dry * (1.0 - 0.55 * shadow), fluid, wet);
  result += vec3(0.13,0.21,0.025) * strand * wet * stretch;
  result = mix(result, vec3(0.91,1.0,0.37), lip * (0.36 + 0.64 * strand));
  result = mix(result, ink, symbol * wet);

  // The last bead pinches down to a point as the two rim currents meet.
  float radius = 10.0 * smoothstep(0.51,0.76,drain) * (1.0 - smoothstep(0.80,1.0,drain));
  float bead = (1.0 - smoothstep(radius - 0.75, radius + 0.75, length(p))) * min(radius,1.0);
  result += vec3(0.10,0.18,0.03) * (radius * 0.1) * exp(-15.0 * r * r);
  vec3 pearl = mix(vec3(0.02,0.40,0.19), vec3(0.77,1.0,0.06),
    1.0 - smoothstep(0.34,0.87,length(p / max(1.0,radius) - vec2(0.20,-0.18))));
  float glint = 1.0 - smoothstep(0.09,0.24,length(p / max(1.0,radius) - vec2(0.28,-0.39)));
  result = mix(result, mix(pearl,vec3(1.0,1.0,0.8),glint), bead);
  COLOR = vec4(result,1.0) * tint;
}
