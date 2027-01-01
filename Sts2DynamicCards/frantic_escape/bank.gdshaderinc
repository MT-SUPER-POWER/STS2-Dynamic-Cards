// Card pixels in a horizontal plane anchored at the pickup slot.
// Both the ground and the moving head sample the same near bank.
uniform float phase;
uniform vec2 radius;
uniform float strength;
uniform float collapse;

float near_bank(vec2 p) {
  float x = p.x / radius.x;
  float lip = .86*sqrt(max(.0,1.-x*x));
  float wave = .057*sin(8.*x+1.4*phase)+.043*sin(19.*x-2.*phase);
  wave += .04*sin(33.*x+10.*collapse);
  // Two uneven fronts run over the lower lip instead of closing as
  // a symmetric iris. Their contact edge sweeps towards the far side.
  float bank = smoothstep(.0,.98,collapse);
  float rolling = sin(5.*x + 7.*bank) + .49*sin(14.*x - 11.*bank);
  wave += .114*rolling*sin(PI*bank);
  return (lip + wave - 1.18*bank)*radius.y - p.y;
}
