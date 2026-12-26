shader_type canvas_item;
render_mode unshaded;

uniform float drain;
varying vec4 tint;
void vertex() {
  tint = COLOR;
}

void fragment() {
  vec2 size = vec2(250, 190);
  vec2 center = vec2(125, 92);
  vec2 p = UV * size - center;
  float r = length(p) / 110.0;
  float liquid = smoothstep(0.94, 1.14, length(p / vec2(70, 65)));
  float turn = 2.15 * drain * (1.0 - smoothstep(0.35, 1.65, r));
  vec2 swirl = vec2(p.x * cos(turn) - p.y * sin(turn), p.x * sin(turn) + p.y * cos(turn));
  vec2 uv = (center + swirl * (1.0 + 0.80 * drain)) / size;
  vec3 ink = texture(TEXTURE, UV).rgb;
  // Mirror the edge instead of stretching the last texel into a stripe.
  vec3 drawn = texture(TEXTURE, 1.0 - abs(mod(uv, 2.0) - 1.0)).rgb;
  float angle = atan(p.y, p.x + 0.0001);
  float spin = 3.0 * angle + 15.0 * r + 7.0 * drain;
  float front = r + 0.17 * sin(spin) - mix(1.54, 0.24, drain);
  vec3 quiet = mix(vec3(0.018, 0.16, 0.15), vec3(0.18, 0.38, 0.13), UV.y);
  vec3 pool = mix(drawn, quiet, smoothstep(-0.17, 0.15, front));
  float crest = exp(-abs(front) * 22.0) * (0.55 + 0.45 * cos(spin));
  pool += vec3(0.46, 0.60, 0.12) * crest;
  vec3 result = mix(ink, pool, liquid * smoothstep(0.0, 0.20, drain));
  // Let the pool recede under the dark emblem too, leaving its ink in place.
  float pigment = smoothstep(0.12, 0.36, ink.g);
  float recede = smoothstep(0.46, 0.93, drain) * (1.0 - liquid) * pigment;
  result = mix(result, quiet, recede * 0.87);
  result *= mix(vec3(1.0), vec3(0.65, 0.86, 0.87), drain);
  COLOR = vec4(result, 1.0) * tint;
}
