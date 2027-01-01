vec2 edge_point(float distance, float offset) {
  float s = mod(distance + 690.,1380.) - 690.;
  float u = min(abs(s),690. - abs(s));
  vec2 side = vec2(s < 0. ? -1. : 1., abs(s) > 345. ? -1. : 1.);
  if (u <= 120.) return side * vec2(u,209.+offset);
  if (u >= 164.) return side * vec2(148.+offset,345.-u);
  float a = (u-120.) * PI/88.;
  return side * (vec2(120.,181.) + (28.+offset)*vec2(sin(a),cos(a)));
}
