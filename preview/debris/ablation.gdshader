shader_type canvas_item;
render_mode unshaded;

// This capture only exists for the played preview card. Dissolve the
// lettering, frame and space together while its debris flies independently.
uniform vec2 heading;
uniform float age;

float hash(vec2 p) {
  vec3 h = fract(p.xyx * vec3(.109, .1031, .0973));
  h += dot(h, h.yzx + 33.33);
  return fract((h.x + h.y) * h.z);
}

float noise(vec2 p) {
  vec2 f = fract(p);
  f = f*f*(3.-2.*f);
  vec2 i = floor(p);
  return mix(mix(hash(i), hash(i+vec2(1.,0.)),f.x),
             mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}

void fragment() {
  vec2 local = (UV-.5)*vec2(384.,480.);
  vec4 c = COLOR;
  if (c.a < .001) discard;
  c.rgb /= c.a;
  // Lead with a white-hot, curved shock front. Long narrow streamers cool
  // through gold and red as the surface breaks into flakes behind it.
  vec2 q = vec2(dot(local,vec2(-heading.y,heading.x)),dot(local,heading));
  float blast = smoothstep(.035,.62,age);
  float dist = q.y - 354. + 730.*blast + q.x*q.x*.0014;
  vec2 n = q*vec2(.036,.008);
  float grit = hash(floor(q*vec2(.49,.31)));
  dist += 102.*(noise(n)-.5) + 46.*(noise(n*3.4)-.5) + 20.*(grit-.5);
  if (dist>0.) discard;
  c.rgb *= 1.-blast*.68;
  c.rgb += vec3(.93,.142,.012)*exp(dist*.02);
  c.rgb = mix(c.rgb,vec3(1.,.34,.012),smoothstep(-46.,-14.,dist));
  c.rgb = mix(c.rgb,vec3(1.,.86,.21),smoothstep(-14.,-4.,dist));
  c.rgb = mix(c.rgb,vec3(1.,.99,.82),smoothstep(-6.,.0,dist));
  COLOR = c;
}
