shader_type canvas_item;
render_mode unshaded;

// A travelling hook pulls a bowed chain taut between two moving sockets.
uniform sampler2D links : filter_linear, repeat_disable;
uniform float span;
uniform float reach;
uniform float flight;
uniform float recoil;
uniform float wind;
uniform float bow;
varying vec2 point;
varying vec4 tint;

void vertex() {
  tint = COLOR;
  point = VERTEX;
}

void fragment() {
  float x = clamp(point.x / max(reach, 1.), 0., 1.);
  float bend = sin(PI*x);
  float curve = bow * bend;
  float tangent = PI * bow * cos(PI*x) / max(reach,1.);
  vec2 p = vec2(point.x, (point.y - curve) * inversesqrt(1. + tangent*tangent));
  float along = p.x + .25 * (PI*bow)*(PI*bow) / max(reach,1.) * (x + sin(TAU*x)/TAU);
  float nose = reach - p.x;
  float heat = 1. - smoothstep(0.,100.,abs(nose));
  float start = mix(25.,span,wind);
  float trunk = smoothstep(start, start + 12., p.x) * smoothstep(0.,10.,nose);
  float dist = mod((along - reach) / .45, 108.);
  vec2 uv = (vec2(229.,645.) + vec2(.45,1.)*dist + vec2(1.,-.45)*p.y/.48) / 1024.;
  vec4 link = texture(links, uv);
  float metal = smoothstep(.43,.97,link.r);
  float bevel = texture(links, uv + vec2(.003,.002)).a - texture(links, uv - vec2(.003,.002)).a;
  vec3 paint = mix(vec3(.12,.042,.20),vec3(1.,.45,.13),metal);
  paint += vec3(1.,.87,.55) * (bevel*.53 + metal*(heat*.6 + recoil*.72));
  vec4 chain = vec4(mix(vec3(.14,.032,.18),paint,smoothstep(.48,.83,link.a)),link.a);
  float haze = (1. - smoothstep(3., 23., abs(p.y))) * (.34 + .25 * heat);
  vec3 color = mix(vec3(.85,.108,.015),chain.rgb,chain.a);
  float alpha = max(chain.a,haze) * trunk;
  // A pair of tapered, hooked jaws opens on approach and bites on impact.
  vec2 jaw = vec2(nose,abs(p.y));
  float rim = abs(length((jaw - vec2(8.,0.)) * vec2(.75,1.)) - 10.);
  float tip = 1. - smoothstep(2.,4.,rim);
  tip *= smoothstep(-7.,5.,nose + jaw.y * .5);
  float ray = max(0.,1. - length((jaw - vec2(4.,0.)) * vec2(.025,.076)));
  float flare = min(1.,tip + ray * ray + recoil * (1. - smoothstep(4.,31.,length(jaw))));
  color = mix(color, vec3(1.,.57,.095) + vec3(.08,.36,.51) * (ray + tip),flare);
  alpha = max(alpha,flare);
  COLOR = tint * vec4(color, alpha * smoothstep(.0,.14,flight) * (1. - smoothstep(.7,1.,wind)));
}
