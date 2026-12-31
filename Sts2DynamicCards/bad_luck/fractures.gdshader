shader_type canvas_item;
render_mode unshaded;

// GPU-driven fracture network replacing per-frame CPU draw_line() calls.
// Shared static ArrayMesh packs per-segment geometry and timing:
//   VERTEX  = p0 (growth start point)
//   UV      = p1 (growth end point)
//   CUSTOM0 = (normal.x, normal.y, width, id * 0.19)
//   CUSTOM1 = (t_start or -1.0 if always open, seg_duration, u in {0,1}, side_and_pass)
uniform float age = -1.0;
uniform float gleam = 0.5;

varying vec4 v_color;

void vertex() {
  vec2 p0 = VERTEX;
  vec2 p1 = UV;
  vec2 normal = CUSTOM0.xy;
  float width = CUSTOM0.z;
  float id_angle = CUSTOM0.w;
  float t_start = CUSTOM1.x;
  float seg_dur = CUSTOM1.y;
  float u = CUSTOM1.z;
  bool is_sheen = abs(CUSTOM1.w) > 1.5;
  float side = sign(CUSTOM1.w);

  bool is_old = t_start < -0.5;
  float local = is_old ? 1.0 : (age - t_start);
  if (local <= 0.0) {
    VERTEX = vec2(0.0);
    v_color = vec4(0.0);
  } else {
    float ratio = is_old ? 1.0 : min(1.0, local / seg_dur);
    vec2 tip = mix(p0, p1, ratio);
    vec2 base_pos = mix(p0, tip, u);
    float near_exit = is_old ? 0.0 : (1.0 - smoothstep(0.0, 0.073, t_start));
    float angle = gleam * 1.8 + id_angle;
    float reflected = abs(dot(normal, vec2(cos(angle), sin(angle))));
    float flash = 1.0 - smoothstep(0.008, 0.068, local);
    float brightness = 0.27 + 0.68 * reflected * reflected + 0.38 * flash;
    float open = smoothstep(0.0, 0.025, local);
    float lip = width * (0.42 + 0.58 * open) * (1.0 + 0.87 * near_exit);
    if (!is_sheen) {
      vec3 core = mix(vec3(0.009, 0.045, 0.067), vec3(0.40, 0.018, 0.074), near_exit);
      v_color = vec4(core, 0.9 * open);
      VERTEX = base_pos + normal * (side * lip * 0.5);
    } else {
      float sheen_w = 0.28 + 0.18 * reflected;
      v_color = vec4(0.83, 1.0, 1.0, brightness);
      VERTEX = base_pos + normal * (lip * 0.48 + side * sheen_w * 0.5);
    }
  }
}

void fragment() {
  COLOR = v_color;
}
