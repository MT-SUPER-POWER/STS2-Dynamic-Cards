shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled, fog_disabled;

uniform float freedom;

void vertex() {
  float width = mix(.017,.010,freedom) * smoothstep(.05,.42,UV.x);
  VERTEX += normalize(NORMAL) * width;
}

void fragment() {
  if (UV.y > .55) discard;
  float dawn = smoothstep(.28,1.,freedom);
  vec3 ink = mix(vec3(.062,.025,.12), vec3(.39,.24,.32), dawn);
  ink = mix(ink, vec3(1.,.78,.48), dawn*smoothstep(.12,.7,-NORMAL.y));
  ALBEDO = pow(ink, vec3(2.2));
}
