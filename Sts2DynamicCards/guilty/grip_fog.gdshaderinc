// Both the hand and the passing ribbons use this moving depth boundary.
uniform bool wandering;
uniform vec4 roots[4];
uniform vec2 wakes[4];
uniform vec4 immersion;
uniform vec4 field;

int grip_at(vec2 p) {
  return (p.y > 150. ? 2 : 0) + (p.x > 0. ? 1 : 0);
}
