// The two hands face away from the viewer. Curl travels outwards from the
// knuckle. Each phalanx has its own pitch, projected back onto the illustration.
const vec2 NEAR_BASE[5] = vec2[5](vec2(437.,260.), vec2(356.,289.), vec2(327.,338.),
    vec2(308.,391.), vec2(537.,318.));
const vec2 NEAR_TIP[5] = vec2[5](vec2(339.,62.), vec2(190.,118.), vec2(174.,195.),
    vec2(163.,319.), vec2(608.,154.));
const vec2 FAR_BASE[5] = vec2[5](vec2(812.,274.), vec2(837.,291.), vec2(851.,313.),
    vec2(831.,356.), vec2(739.,275.));
const vec2 FAR_TIP[5] = vec2[5](vec2(866.,84.), vec2(899.,153.), vec2(902.,270.),
    vec2(894.,321.), vec2(723.,156.));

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

// Breathing has its pivot at the base of the ribcage. Keep the outer edges
// pinned even in the enlarged, uncropped art view.
vec2 torso(vec2 p, float air, float brace, float squeeze, float jolt, float form) {
  vec2 border = smoothstep(vec2(0.), vec2(74., 67.), min(p, SOURCE - p));
  float head = smoothstep(486., 627., p.x) * (1. - smoothstep(126., 291., p.y));
  float shoulder = (1. - smoothstep(354., 544., p.x)) * (1. - smoothstep(170., 737., p.y));
  float lift = (13. * air + 12. * brace + 18. * squeeze + 6. * jolt);
  vec2 offset = vec2(-0.34, -1.) * shoulder * lift;
  offset.x += shoulder * 29. * squeeze;
  offset += head * vec2(3.*air + 9.*brace - 18.*squeeze, -4.*air + 7.*brace - 16.*squeeze - 5.*jolt);
  offset.y += 9.*head * sin(phase*4.) * (1.-form*.5) * smoothstep(54., 100., p.y);
  // Loose pale threads on the first costume. Their roots stay on the fabric.
  float loose = 1. - min(1., form);
  offset.y += loose * 17. * sin(phase*3.4 + p.x*.026) * (1.-smoothstep(0.,260.,p.x))
            * envelope(p.y, 404., 486., 615., 682.);
  return p + offset * border;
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

vec2 bend(vec2 p, int i, bool front, float curl, float spread, out float shade) {
  vec2 base = front ? NEAR_BASE[i] : FAR_BASE[i];
  vec2 tip = front ? NEAR_TIP[i] : FAR_TIP[i];
  float span = length(tip-base);
  vec2 axis = (tip-base) / span;
  vec2 normal = vec2(-axis.y, axis.x);
  vec2 q = p - base;
  float u = dot(q, axis) / span;
  // Contact with the shoulder shortens the last two bones most. The thumb
  // opposes the other digits instead of following their fan.
  float thumb = float(i==4);
  vec3 lengths = clamp(vec3(u, u-.43, u-.75), vec3(0.), vec3(.43,.32,.25));
  vec3 pitch = vec3(.54, .94, 1.055) * curl;
  float angle = front ? mix((1.47-float(i))*.24, -.56, thumb) : mix(-.42, .34, thumb);
  vec3 bank = angle * (curl * vec3(.32,1.08,1.69) - spread);
  vec3 projected = lengths*cos(pitch);
  float along = u - dot(lengths, vec3(1.)-cos(bank)*cos(pitch));
  float across = dot(projected, sin(bank));
  float weight = smoothstep(-.07,.27,u);
  vec2 axis_n = turn(normal, dot(bank, vec3(1.-smoothstep(.31,.52,u),
    smoothstep(.31,.52,u)-smoothstep(.64,.81,u),smoothstep(.64,.81,u))));
  vec2 v = (axis*along + normal*across)*span + axis_n*dot(q,normal);
  shade = 1. - smoothstep(.13,1.,u)*curl*.43;
  return mix(p, base + v, weight);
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

vec2 hand(vec2 p, bool front, int finger, float form, float lag, float surge, out float shade) {
  float time = phase-lag;
  float at = strike-lag;
  float brace = envelope(at, 0.,.292,.32,.44);
  float air = breath(time,form);
  float jolt = recoil(at);
  float claw = max(0.,form-1.);
  float spreading = min(1.28,brace + focus*.56 + surge*.86);
  float tension = clench(at,form);
  vec2 q = p;
  shade = 1.;
  if (finger > 0) {
    // Vary finger timing, never wrist timing. All the bases must stay attached.
    float delay = front ? abs(float(finger)-2.)*.021 : float(finger)*.011;
    float flex = reflex(time + (front ? .0 : .23), finger-1, form) * (front ? 1. : .65);
    float target = front ? .68 + .125*form : .63;
    float curl = mix(flex * (1.-spreading*.73), target, clench(at-delay,form));
    q = bend(p, finger-1, front, curl, spreading*.44, shade);
  }
  if (front) {
    vec2 wrist = vec2(498.,477.);
    float anchor = 1. - smoothstep(473.,760.,p.y);
    float rock = sin(time*1.8)*.04 + .017*air + .045*brace - (.062+.078*claw)*tension + .035*jolt;
    vec2 move = vec2(13.*sin(time*1.77) - 15.*spreading + (21.+20.*claw)*tension,
       -10.*air - 16.*spreading + (24.+36.*claw)*tension + 12.*jolt);
    q = wrist + turn(q-wrist, rock) * (1. + .036*focus + .015*brace) + move;
    q = mix(p, q, anchor);
  } else {
    // The rear elbow disappears under the foreground arm.
    vec2 wrist = vec2(767.,369.);
    vec2 elbow = vec2(566.,541.);
    vec2 arm = wrist-elbow;
    float reach = .17 * sin(time * 2.13) + .09*air + .31*brace + tension;
    vec2 pull = vec2(-45.,-27.)*reach + vec2(2., -10.)*jolt;
    vec2 to_wrist = arm+pull;
    float joint = dot(p-elbow,arm)/dot(arm,arm);
    vec2 forearm = elbow + to_wrist*joint + turn(normalize(to_wrist),1.5707963)
      * dot(p-elbow,turn(normalize(arm),1.5707963));
    vec2 palm = wrist + turn(q-wrist, -.12*reach + .032*sin(time*2.5)) + pull;
    q = mix(forearm,palm,smoothstep(.81,1.02,joint));
  }
  return q;
}

vec2 ribbon(vec2 p, float form, float surge) {
  vec2 root = vec2(889.,215.);
  float f = clamp((p.y-root.y)/335.,0.,1.);
  float shade;
  vec2 move = hand(root, false, 2, form, f*.26, surge, shade) - root;
  float tail = sin(phase*3.4 - f*5.) * 23. + sin(phase*5.4 - f*11.)*9.;
  return p + move*(1.-.38*f) + vec2(tail*f, 11.*f*sin(phase*3.4 - f*4.));
}
