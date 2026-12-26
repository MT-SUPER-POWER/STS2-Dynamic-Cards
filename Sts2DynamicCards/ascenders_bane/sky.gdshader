shader_type canvas_item;
render_mode unshaded;

uniform vec2 gaze;
uniform float phase;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

void fragment() {
  // Keep the painted stone rigid as the two cloud banks drift past it.
  vec2 p = (UV - .5) * vec2(250., 190.) + vec2(0., -73.);
  vec2 stone = p - gaze * vec2(2.4, 1.7);
  float depth = clamp((stone.y + 168.) / 150., 0., 1.);
  float axis = 25. - 1.8 * depth;
  float half_width = 10. + depth * depth * 13. + 16. * depth;
  float edge = abs(stone.x - axis) - half_width;
  float sky = smoothstep(1., 22., edge);
  float base = smoothstep(-34., -5., stone.y + .2 * abs(stone.x - 22.));
  float drift = phase * 1.36;
  vec2 cloud = vec2(7. * sin(drift + p.y * .046), 3.3 * sin(drift * .76 + p.x * .056));
  cloud += vec2(3.4 * sin(p.x * .088 + drift * .82), 2.2 * cos(drift + (p.x + p.y) * .074));
  vec2 sample_pos = stone + (cloud + gaze * vec2(5.,3.)) * sky;
  // A second, faster bank rolls over the foot of the tower.
  sample_pos += base * vec2(4. * sin(.09 * p.x - phase * 1.9) - 4. * gaze.x,
    5.0 * cos(phase * 2. + p.x * .054) - 2. * gaze.y);
  vec2 uv = (sample_pos + vec2(0., 73.)) / vec2(250., 190.) + .5;
  vec4 paint = texture(TEXTURE, clamp(uv, vec2(.002), vec2(.998)));
  vec3 col = paint.rgb;
  float heat = smoothstep(.09,.32,col.r - col.b);
  float roll = sin(drift + p.x * .064 - p.y * .046);
  col += heat * vec3(.09,.07,.04) * max(sky,base) * (.42 + .58 * roll);
  COLOR = vec4(col, paint.a) * tint;
}
