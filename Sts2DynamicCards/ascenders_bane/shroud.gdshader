shader_type canvas_item;
render_mode unshaded;

#include "res://Sts2DynamicCards/ascenders_bane/cloud.gdshaderinc"

uniform vec2 bounds;
uniform float phase;
uniform float cover;
uniform float dissolve;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

float rounded_box(vec2 p, vec2 size, float radius) {
  vec2 q = abs(p) - size + radius;
  return length(max(q,vec2(0.))) + min(max(q.x,q.y),0.) - radius;
}

void fragment() {
  vec2 local = (UV - .5) * bounds;
  float rim = rounded_box(local,vec2(145.,205.),35.);
  if (rim > 25. || cover <= .001) {
    discard;
  }

  // Continue the two banks at y = -21 and 199. Each turn travels right
  // across the face, disappears behind the right edge and rises on the left.
  float opening = smoothstep(.10,.95,dissolve);
  vec2 radial = local * vec2(1.,.74);
  float r = length(radial);
  float spread = mix(-12.,232.,opening);
  float push = clamp(spread / max(45.,r),0.,1.);
  vec2 p = local * (1. - .47 * push);
  p += vec2(-radial.y,radial.x) * (.34 * push);
  float x = clamp(p.x / 161.,-1.,1.);
  float around = asin(x) / PI;
  float depth = sqrt(max(0.,1. - x * x));
  // Six narrow turns fit between the two original wisps. Let neighbouring
  // strands join them in sequence instead of stretching one thick band.
  float pitch = 220. / 6.;
  float travel = cover * 1.72 + .64 * (1. - pow(1. - dissolve,2.5));
  float turn = (p.y + 21. + 23. * (1. - depth)) / pitch + 1.12 * around + travel;
  float flow = around * 306. - travel * 112.;
  vec2 wind = vec2(flow,p.y + travel * pitch);
  wind.y += sin(wind.x * .041 + phase) * 14.;
  float billow = facets(wind / vec2(35.,26.));
  float fold = facets((wind + billow * vec2(43.,19.)) / vec2(16.,11.));
  float detail = facets((wind + vec2(fold,billow) * 17.) / vec2(8.,6.));
  float n = .74 * billow + .46 * fold + .21 * detail;
  float curl = 6. * sin(flow * .046 + phase) + 16. * n;
  turn += curl / pitch;
  float winding = floor(turn + .5);
  float across = (turn - winding) * pitch;
  float row = mod(winding + 3.,6.) - 3.;
  float start = .105 * abs(row) + .23 * around + .036 * sin(winding * 2.);
  float lay = smoothstep(start - .05,start + .23,cover);
  // Start feeding wisps right away and spread the fill over the whole
  // sequence so the last few gaps close without a sudden wall of smoke.
  float fill = mix(cover,smoothstep(.12,1.,cover),.52);
  float width = 1.1 + lay * (2.7 + 3.3 * fold) + fill * (14. - 13. * opening);
  float edge = width - abs(across);
  float trail = smoothstep(-3.,1.5,edge - 5. * billow);
  float line = smoothstep(-7.,2.,edge - 4. * sin(flow * .05 + phase));
  float alpha = (trail * .71 + line * .29) * (.57 + .43 * cover);
  float wisp = abs(across - 5. * sin(flow * .037 + phase) + 7. * fold + 6.);
  float thread = (1. - smoothstep(.6,3.,wisp)) * (.52 + .46 * sin(flow * .061 - phase));
  alpha = max(alpha,.53 * thread) * lay * smoothstep(0.,.19,cover);

  // The overhanging folds shade the turn beneath them. Keep the warm
  // leading edges visible as the wind carries the smoke around the back.
  float bottom = mix(sin(TAU * turn),sin(TAU * turn / 3.),fill * .79);
  bottom *= .59 + .41 * cos(phase * 2. + flow * .044);
  float light = .265 + .21 * bottom + .83 * n + .16 * fold;
  light += .19 * exp(-abs(across - min(9.,width * .76)) * .44);
  vec3 color = mix(mist(light),vec3(.97,.6,.37),.33 * thread) * (.81 + .19 * depth);
  float release = smoothstep(.06,.54,dissolve);
  float outer = 1. - smoothstep(-6.,19.,mix(rim,r - 151.,release) - (38. + 44. * release) * n);
  float banner = rounded_box(local - vec2(0.,-165.),vec2(163.,41.),13.);
  float seal = (1. - smoothstep(1.,10.,min(rim,banner))) * smoothstep(.61,1.,cover);
  alpha = max(alpha * outer, seal * (1. - smoothstep(.06,.23,dissolve)));

  // Only a released VFX has a positive dissolve value. Let the background
  // show through at the centre first and keep that hole open as it grows.
  float front = r - spread + clamp(curl * 1.77 + 24. * fold,-r * .29,r * .29);
  float hollow = smoothstep(-10.,9.,front);
  float billows = smoothstep(-26.,8.,front + 29. * fold) * smoothstep(-15.,-3.,front);
  color += vec3(.36,.23,.11) * exp(-abs(front) * .066) * smoothstep(.13,.35,dissolve);
  float drift = 1. - smoothstep(.38,.98,dissolve + n * .21);
  float opening_mask = mix(hollow,billows,.41 * smoothstep(.16,.4,dissolve));
  alpha *= opening_mask * drift * (1. - smoothstep(12.,25.,rim));
  COLOR = vec4(color,alpha) * tint;
}
