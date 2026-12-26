shader_type canvas_item;
render_mode unshaded;

uniform vec4 motion;

void fragment() {
  vec2 p = (UV - .5) * vec2(310.,432.);
  vec2 q = abs(p) - vec2(126.,186.);
  float d = length(max(q,vec2(0.))) + min(max(q.x,q.y),0.) - 20.;
  if (d < -35. || d > 7.) discard;
  float rail = smoothstep(-23.,-10.,d);
  float pulse = .5 + .5 * sin(p.y * .031 + p.x * .016 + motion.x * .97);
  float shine = 1. - smoothstep(.7,3.4,abs(d + 1.6));
  float light = (.87 + .13 * pulse) * (1. - .25 * motion.y);
  vec3 violet = mix(vec3(.19,.06,.32),vec3(.37,.14,.55),rail) * light;
  violet += vec3(.23,.16,.25) * shine;
  violet = mix(violet, vec3(.09,.043,.17), .73 * motion.w);
  float veil = smoothstep(-35.,-10.,d) * (1. - smoothstep(-.55,.6,d));
  float glow = .22 * (1. - smoothstep(.0,7.,abs(d)));
  float bevel = 1. - smoothstep(-24.,-12.,d);
  float art = 1. - smoothstep(15.,36.,p.y);
  COLOR *= vec4(violet,(veil * .8 + glow) * (1. - bevel * art));
}
