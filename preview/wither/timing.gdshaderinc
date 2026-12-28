// Shared choreography. The outer hand can echo individual fingers with a
// small delay while both places hit the same turn-end beat.
vec2 turn(vec2 v, float a) {
  float c = cos(a);
  float s = sin(a);
  return vec2(c*v.x - s*v.y, c*v.y + s*v.x);
}

float envelope(float t, float a, float b, float c, float d) {
  return smoothstep(a, b, t) * (1.0 - smoothstep(c, d, t));
}

float breath(float t, float form) {
  float inhale = sin(2.05*t - 0.42*sin(2.05*t));
  float gasp = sin(2.9*t) * (0.62 + 0.36*sin(1.45*t)) + 0.24*sin(5.8*t);
  return mix(mix(inhale, gasp, min(form, 1.)), 0.09*inhale, max(0., form-1.));
}

float reflex(float t, int finger, float form) {
  float f = float(finger);
  float drift = 0.5 + 0.5*sin(2.28*t + 0.41*sin(3.2*t) - f*0.83);
  float tremor = sin(13.4*t + f*2.3) * sin(5.8*t - f);
  float doublet = mod(t - f*.065, 2.62);
  float spasm = envelope(doublet, .42,.53,.59,.82) + .65*envelope(doublet,.76,.84,.9,1.28);
  float hook = mod(t - (3.-f)*.056, 3.1);
  float lock = envelope(hook, .08,1.18,1.58,1.75);
  float flesh = .10 + .30*drift + .028*tremor;
  float exposed = .12 + .16*drift + .49*spasm + .055*tremor;
  float claw = .085 + .51*lock + .04*drift;
  return mix(mix(flesh, exposed, min(1.,form)), claw, max(0.,form-1.));
}

float clench(float at, float form) {
  float pull = envelope(at,.29,.41,.61,.97);
  float spasm = envelope(at,.295,.39,.47,.62) + .79*envelope(at,.57,.69,.74,.99);
  float rake = envelope(at,.31,.427,.70,1.05);
  return mix(mix(pull,spasm,min(1.,form)), rake, max(0.,form-1.));
}

float recoil(float at) {
  float shock = at-.39;
  return sin(max(0.,shock)*36.) * envelope(shock,-.02,.04,.07,.34);
}
