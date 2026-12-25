shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float stretch;
uniform vec2 skin_lag;
uniform vec2 tip_lag;
varying vec4 ink;
void vertex() {
  ink = COLOR;
}

// Stagger the heavy centre tongue and the two smaller lobes. Pin the edges
// so the illustration stays joined to the bevel as the wet surface sloshes.
vec2 flow(vec2 p) {
  vec2 mask = 4.0 * p * (1.0 - p);
  float centre = exp(-64.0 * (p.x - 0.55) * (p.x - 0.55));
  float wave = sin(phase * 1.85 + 8.0 * p.x) + 0.32 * cos(phase * 2.9 - 15.0 * p.x);
  vec2 lag = mix(skin_lag,tip_lag, smoothstep(.12,.89,p.y) * (.5 + .5*centre));
  p -= mask * lag * vec2(.0034,.0043) * smoothstep(.0,.65,p.y);
  p.y -= mask.y * (0.072 * wave + centre * (0.12 * stretch - 0.05) + 0.045 * stretch);
  p.x += mask.x * (0.022 * sin(phase * 2.1 - 6.0 * p.y) + 0.012 * sin(9.0 * p.x + phase * 1.7));
  return clamp(p, vec2(0.001), vec2(0.999));
}

vec3 bubbles(vec2 p) {
  vec2 id = floor(p);
  float seed = fract(sin(dot(id, vec2(31.61, 76.04))) * 1943.31);
  vec2 q = fract(p) - 0.5 + vec2(0.21 * sin(phase * 1.9 + seed * 39.0), 0.23 * cos(seed * 20.0));
  float radius = 0.034 + 0.154 * seed * seed;
  float d = length(q);
  float rim = 1.0 - smoothstep(0.0, 0.018, abs(d - radius));
  float shine = 1.0 - smoothstep(radius * 0.09, radius * 0.36, length(q + radius * vec2(0.42,0.46)));
  return vec3(0.45,0.58,0.13) * rim * 0.39 + vec3(0.82,0.89,0.39) * shine
    - vec3(0.10,0.12,0.02) * (1.0 - smoothstep(0.0,radius,d));
}

void fragment() {
  vec2 uv = flow(UV);
  vec3 c = texture(TEXTURE, uv).rgb;
  float lit = smoothstep(0.39,0.78,c.g);
  if (lit > 0.001) {
    vec2 q = uv * vec2(4.4,3.34);
    c += bubbles(q + vec2(0.,phase * 0.43)) * lit * 0.54;
  }
  float glint = max(0.0,texture(TEXTURE,uv + vec2(0.018,0.032)).r - texture(TEXTURE,uv - vec2(0.009,0.014)).r);
  c += vec3(0.84,0.69,0.44) * glint * (0.41 + 0.19 * sin(phase * 2.6 + uv.x * 11.));
  COLOR = vec4(c,1.) * ink;
}
