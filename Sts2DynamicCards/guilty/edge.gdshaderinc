// Card-local coordinates. Preserve the neighbouring card and its cost orb.
uniform vec4 left_card;
uniform vec4 right_card;

float bezel(vec2 p) {
  vec2 q = abs(p) - vec2(116.,178.);
  return length(max(q,vec2(0.))) + min(max(q.x,q.y),0.) - 31.;
}

float clearance(vec2 p, vec4 transform) {
  if (dot(transform.zw,transform.zw)<.001) return 1.;
  vec2 q = transform.xy + transform.zw*p.x + vec2(-transform.w,transform.z)*p.y;
  float cost = length(q-vec2(-126.,-172.))-44.;
  return smoothstep(.0,8.,min(bezel(q)-4.,cost));
}

float room(vec2 p, float d) {
  if (d <= -3.) return 1.;
  float mask = min(clearance(p,left_card),clearance(p,right_card));
  return mix(1.,mask,smoothstep(-3.,5.,d));
}
