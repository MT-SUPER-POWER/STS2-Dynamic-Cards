shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float pull;
uniform float flash;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

void fragment() {
  vec2 p = (UV - 0.5) * vec2(384.,512.);
  vec2 q = abs(p) - vec2(115.,175.);
  float edge = length(max(q,vec2(0.))) + min(max(q.x,q.y),0.) - 29.;
  if (edge < -23. || edge > 35.) {
    discard;
  }
  // Travelling splinters follow the silhouette without touching the rules.
  float angle = atan(p.y,p.x);
  float orbit = angle - phase * 0.32 - pull * 0.37;
  float folds = sin(orbit*9.) * 4. + sin(orbit*16. + phase) * 2.5;
  float d = edge - folds * 0.58 + 4. * pull;
  float shard = abs(fract(orbit * 13. / TAU + d * 0.018) - 0.5) * 2.;
  float ridge = abs(d - 2. - shard * 9. + folds);
  float band = 1. - smoothstep(0.,13.,abs(d));
  float glow = exp(-0.095 * ridge);
  float facet = (1. - smoothstep(3.,4.5,ridge)) * (1. - shard);
  float streak = (1. - smoothstep(0.,1.5,ridge)) * (1. - shard);
  vec3 cold = vec3(0.42,0.36,1.);
  vec3 hot = vec3(1.,0.045,0.13);
  vec3 light = mix(cold,hot,flash);
  float shimmer = 0.6 + 0.4 * sin(orbit*5. + folds*0.21);
  vec3 color = vec3(0.035,0.018,0.115) + light * (0.08 * glow + facet * 0.80 + streak * 1.16) * shimmer;
  color += light * (0.51 + 0.56 * flash) * exp(-abs(d+4.) * 0.34) * shimmer;
  float alpha = max(band * 0.87, glow * (0.47 + shimmer * 0.5) + facet * 0.29);
  alpha *= 1.0 - 0.64 * pull;
  alpha *= smoothstep(-21.,-9.,edge) * (1. - smoothstep(22.,34.,edge));
  COLOR = vec4(color,clamp(alpha,0.,1.)) * tint;
}
