uniform float phase;
uniform float danger;
uniform vec2 medallion;

float bend_at(float arc) {
  return sin(arc*5. - phase*1.8) + .56*cos(arc*12. - phase*3.4);
}

float clear_of_title(vec2 p) {
  float banner = smoothstep(115.,137.,-p.y) * (1. - smoothstep(190.,207.,-p.y));
  return 1. - banner * (1. - smoothstep(159.,173.,abs(p.x)));
}
