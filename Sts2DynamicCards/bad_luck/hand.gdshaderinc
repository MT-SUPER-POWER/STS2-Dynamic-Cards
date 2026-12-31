// Both images use the same fingertip position and silhouette at contact.
uniform sampler2D painting : source_color, filter_linear, repeat_disable;
uniform sampler2D guides : filter_linear, repeat_disable;

// The wrist remains at the rim while each joint bends on its own rhythm.
// At contact the nail (625,283) meets the original white point (520,230).
vec4 sample_hand(vec2 p, vec4 pose) {
  vec2 xy = p*vec2(1000.,760.);
  if (xy.x < 440. || xy.y < 190.) return vec4(0.);
  float t = pose.x;
  float reach = pose.y;
  float off = 1.-smoothstep(-.25,-.008,pose.z);
  float recovery = smoothstep(.115,.41,pose.z);
  float arc = 4.*reach*(1.-reach);
  vec2 q = xy+reach*vec2(105.,53.)+vec2(-4.,9.)*arc;
  q += vec2(10.*sin(1.08*t)-10.,8.*cos(t*1.35)-5.)*(off+.48*recovery);
  float digit = q.y-283.-.56*(q.x-625.);
  float flex = mix(sin(1.84*t),cos(1.72*t+.51),smoothstep(-27.,-4.,digit));
  flex = mix(flex,sin(2.2*t+2.),smoothstep(33.,58.,digit));
  flex = mix(flex,.8*cos(1.48*t),smoothstep(210.,310.,digit));
  float end = 1.-smoothstep(656.,910.,q.x);
  q += vec2(-7.,12.)*end*flex*(off+.45*recovery);
  // The other nails trail the index and curl into the return movement.
  float lag = smoothstep(2.,92.,digit);
  float curl = smoothstep(-.02+.058*lag,.32+.065*lag,pose.z);
  q += end*vec2(13.,-19.)*sin(PI*curl)*lag;
  q -= vec2(.17,.23)*(q-xy)*smoothstep(130.,280.,digit);
  q -= (q-xy)*smoothstep(765.,995.,xy.x);
  q.y -= (q.y-xy.y)*smoothstep(642.,753.,xy.y);
  vec2 uv = q/vec2(1000.,760.);
  float a = texture(guides,uv).g;
  if (a < .001) return vec4(0.);
  vec3 c = texture(painting,uv).rgb;
  if (pose.z > -.021 && pose.z < .26) {
    float heat = 1.-smoothstep(.0,65.,abs(distance(q,vec2(625.,283.))-max(.0,pose.z)*1070.));
    c += vec3(.50,.21,.16)*heat*smoothstep(-.021,.03,pose.z)*(1.-smoothstep(.09,.26,pose.z));
  }
  return vec4(c,a);
}
