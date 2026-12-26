shader_type canvas_item;
render_mode unshaded;

uniform float age;
uniform bool frame_only;

void fragment() {
  vec2 p = (UV - 0.5) * vec2(416, 544);
  vec2 q = abs(p) - vec2(122, 183);
  float d = length(max(q, vec2(0))) + min(max(q.x, q.y), 0.0) - 23.0;
  if (d > 42.0) {
    discard;
  }
  float safe = smoothstep(35.0, 46.0, length(p - vec2(-133, -178)));
  safe *= smoothstep(8.0, 23.0, abs(p.y + 149.0));
  // A travelling meniscus wets the lower panel, then rolls up the
  // shoulders. The pigment stays translucent over the rules.
  float side = smoothstep(65.0,150.0,abs(p.x));
  float crest = 201.0 - 410.0 * smoothstep(-0.05,0.35,age);
  crest -= 39.0 * side + 16.0 * sin(p.x * 0.031 - age * 14.0) + 9.0 * cos(p.x * 0.067 + age * 9.0);
  float depth = p.y - crest;
  float surface = smoothstep(-9.0, 2.0, depth);
  float wet = surface * (1.0 - smoothstep(0.0,18.0,d));
  float lip = exp(-abs(depth) * 0.16);
  float curl = p.y * 0.043 + age * 29.0 + sign(p.x) * 1.5;
  float peel = sin(curl + 0.5 * sin(2.0 * curl));
  float film = exp(-abs(d - 3.0 * peel) * 0.085);
  // The outside edge peels up in the same direction as the bubbles.
  float strand = 1.0 - smoothstep(0.50, 2.8, abs(d - 13.0 - 8.0 * peel));
  strand *= side * surface * smoothstep(0.0, 0.75, cos(curl));
  float tint = mix(0.36, 0.58 + 0.32 * peel, side);
  vec3 gel = mix(vec3(0.01,0.41,0.24), vec3(0.45,0.91,0.035), tint);
  gel = mix(gel, vec3(0.87,1.0,0.28), max(lip, strand));
  float wash = wet * (0.15 + side * 0.16 + lip * 0.31);
  float strength = max(wash, max(strand * 0.65, film * surface * 0.6));
  strength *= 1.0 - smoothstep(26.0,42.0,d);
  strength *= smoothstep(0.0,0.095,age) * (1.0 - smoothstep(0.27,0.54,age));
  if (frame_only) {
    strength *= smoothstep(0.0,4.0,max(abs(p.x)-125.0,abs(p.y+73.0)-95.0));
  }
  COLOR *= vec4(gel, safe * strength);
}
