const float BURN_DURATION = 0.94;

// Computes spark (pos, span, angle) for:
//   kind 0: 36 rising rim coals (i in 0..35)
//   kind 1: 8 blister cinders (i in 0..7)
//   kind 2: 21 burst fan sparks (i in 0..20)
void burn_spark_state(
  int kind, float i, float phase, float surge, float elapsed, vec2 beats,
  out vec2 pos, out float span, out float angle
) {
  pos = vec2(0.0);
  span = 0.0;
  angle = 0.0;

  if (kind == 0) {
    float seed = i * 2.39996;
    float life = fract(phase * (0.39 + 0.1 * cos(seed)) + i * 0.618);
    float x = 152.0 + sin(seed + life * 7.0) * 11.0 + life * (13.0 + 12.0 * sin(seed * 4.1));
    pos = vec2(mod(i, 2.0) > 0.5 ? x : -x, 221.0 - life * 480.0);
    span = (1.6 + 0.81 * sin(seed * 3.6)) * sin(PI * life) * (1.0 + 0.45 * surge);
    angle = sin(seed + life * 9.0) * 0.61;
  } else if (kind == 1) {
    bool left = mod(i, 2.0) < 0.5;
    float beat = left ? beats.x : beats.y;
    float seed = i * 2.4;
    float life = fract(beat - 0.78 - floor(i * 0.5) * 0.048) * (1.68 + 0.21 * sin(seed));
    if (life < 1.0) {
      vec2 origin = left ? vec2(-40.0, -92.0) : vec2(-17.0, -55.0);
      float reach = (left ? -164.0 : 164.0) + 12.0 * sin(seed);
      pos = mix(origin, vec2(reach, -135.0 + 24.0 * cos(seed)), life);
      pos.y -= (13.0 + 9.0 * cos(seed)) * sin(life * PI) + 5.0 * sin(seed + life * 8.0);
      span = (1.25 + 0.62 * sin(seed)) * sin(life * PI) * smoothstep(-153.0, -132.0, pos.y);
      angle = (left ? 1.0 : -1.0) + 0.41 * cos(seed + life * 6.0);
    }
  } else if (elapsed < BURN_DURATION) {
    float u = clamp((elapsed - mod(i, 4.0) * 0.037) / 0.68, 0.0, 1.0);
    float dir_a = -PI * 0.5 + sin(i * 5.13) * 1.35;
    vec2 dir = vec2(cos(dir_a), sin(dir_a));
    vec2 origin = mod(i, 2.0) > 0.5 ? vec2(-40.0, -92.0) : vec2(-17.0, -55.0);
    pos = origin + dir * ((77.0 + 33.0 * sin(i * 4.6)) * u * (2.0 - u));
    pos.y += u * u * 36.0;
    float fade = smoothstep(-151.0, -132.0, pos.y) * (1.0 - smoothstep(-8.0, 1.0, pos.y));
    span = sin(PI * u) * (2.5 + cos(i * 2.0)) * fade;
    angle = dir_a + PI * 0.5 + u;
  }
}
