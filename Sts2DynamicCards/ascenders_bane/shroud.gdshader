shader_type canvas_item;
render_mode unshaded;

#include "res://Sts2DynamicCards/ascenders_bane/cloud.gdshaderinc"

uniform vec2 bounds;
uniform float phase;
uniform float cover;
uniform float dissolve;
uniform bool released;
uniform vec3 start_pose;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

float rounded_box(vec2 p, vec2 size, float radius) {
  vec2 q = abs(p) - size + radius;
  return length(max(q,vec2(0.))) + min(max(q.x,q.y),0.) - radius;
}

// A narrow leading wisp entrains softer smoke. Sample each bank in its
// own moving coordinates so the folds travel with it around the card.
// Returns opacity, light on the fold and displacement of the clearing edge.
vec3 bank(vec2 p, float longitude, float depth, float direction, float time) {
  bool upper = direction > 0.;
  float speed = upper ? 286. : 235.;
  float height = upper ? -21. : 199.;
  float along = direction * longitude;
  float drift = along - speed * time;
  float rise = (upper ? 105. : 138.) * time;
  float slant = (upper ? .18 : .15) * direction * p.x;
  float y = p.y - height + slant + rise + 36. * (1. - depth);
  vec2 wind = vec2(drift, y) + (upper ? vec2(0.) : vec2(131.,-73.));
  wind.x += 12. * sin(wind.y * .035 + phase * .45);
  wind.y += 15. * sin(drift * .031 + phase * .53);
  float curl = facets(wind / vec2(67.,26.));
  vec2 roll = vec2(cos(curl * 4.),sin(curl * 4.));
  float fold = facets((wind + vec2(27.,13.) * roll) / vec2(37.,9.));
  float detail = facets((wind + vec2(fold,curl) * 12.) / vec2(16.,4.));
  float field = .61 * curl + .54 * fold + .26 * detail;

  // A curl can split off and trail its own bank. The two paths meet at
  // different angles and don't repeat at fixed intervals down the card.
  float crest = y + 13. * sin(drift * .034) + 27. * field;
  float branch = crest + (upper ? 79. : 107.) - 31. * sin(.021 * drift + 1.8 * direction) - 23. * curl;
  float gap = min(abs(crest),abs(branch));
  float travel = smoothstep(-.21,.18,cover - .0018 * along);
  float thickness = 2.5 + 5. * cover + 5.5 * fold;
  float wisp = 1. - smoothstep(.0,thickness + 4.,gap);
  float leading = smoothstep(-.1,.29,cover - .00165 * along - .23 * step(abs(branch),abs(crest)));
  float vein = 1. - smoothstep(.006,.112,abs(fold + .17 * roll.y));
  float lead = max(wisp * leading,vein * travel * .24);
  float arrival = .57 + .00086 * along - .18 * exp(-gap * .029) - .68 * field;
  float density = smoothstep(arrival - .30,arrival + .26,cover);
  float alpha = max(lead * (.75 + .35 * detail),density * (.29 + .68 * cover));
  float light = .245 + .80 * field + .10 * roll.y + .24 * wisp + .16 * vein + .32 * detail;
  return vec3(alpha,light,field);
}

void fragment() {
  vec2 local = (UV - .5) * bounds;
  float rim = rounded_box(local,vec2(145.,205.),35.);
  if (rim > 25. || (cover <= .001 && local.y > -175.)) {
    discard;
  }

  // The stock puff and the centre opening start together after handoff.
  float opening = 1. - pow(1. - dissolve, 2.);
  vec2 radial = local * vec2(1.,.74);
  float r = length(radial);
  float spread = released ? mix(10.,222.,opening) : -10.;
  float push = clamp(spread / max(45.,r),0.,1.);
  vec2 p = local * (1. - .47 * push);
  float x = clamp(p.x / 161.,-1.,1.);
  float longitude = asin(x) * 127.;
  float depth = sqrt(max(0.,1. - x * x));
  // Let the existing wisps drift at the same speed through the stock puff.
  float time = .31 * cover + .26 * dissolve;
  vec2 twist = vec2(-radial.y,radial.x) * (.29 * push);
  vec3 a = bank(p + twist,longitude + twist.x,depth,1.,time);
  vec3 b = bank(p - twist,longitude - twist.x,depth,-1.,time);

  // Let the denser fold pass in front. Translucent tails share the
  // intervening haze instead of leaving straight gaps between them.
  float near_a = smoothstep(-.21,.21,a.x - b.x + .21 * (a.z - b.z) - .0016 * p.y);
  float n = mix(b.z,a.z,near_a);
  float light = mix(b.y,a.y,near_a);
  float alpha = max(a.x,b.x);
  alpha += .27 * min(a.x,b.x) * (1. - alpha);
  alpha *= smoothstep(0.,.23,cover);
  vec3 color = mist(light) * (.83 + .17 * depth);
  float release = smoothstep(.0,.32,dissolve);
  float outer = 1. - smoothstep(-6.,19.,mix(rim,r - 151.,release) - (38. + 44. * release) * n);
  float banner = rounded_box(local - vec2(0.,-165.),vec2(163.,41.),13.);
  float seal = (1. - smoothstep(1.,10.,min(rim,banner))) * smoothstep(.59,.9,cover);
  alpha = max(alpha * outer, seal);

  // The stock VFX moves above adjacent cards at release. Keep the face
  // veiled until then and leave only loose folds over the native smoke.
  if (released) {
    float wisps = smoothstep(.09,.68,light + .36 * n);
    float feather = 1. - smoothstep(92.,194.,r - n * 95.);
    alpha *= (.22 + .65 * wisps) * feather;
  }

  float front = r - spread + clamp(n * 62. + 23. * b.z,-r * .29,r * .29);
  float hollow = smoothstep(-10.,9.,front);
  float billows = smoothstep(-26.,8.,front + 29. * a.z) * smoothstep(-15.,-3.,front);
  color += vec3(.36,.23,.11) * exp(-abs(front) * .066) * smoothstep(.13,.35,dissolve);
  float drift = 1. - smoothstep(.38,.98,dissolve + n * .21);
  float opening_mask = mix(hollow,billows,.41 * smoothstep(.16,.4,dissolve));
  alpha *= opening_mask * drift * (1. - smoothstep(12.,25.,rim));
  float haze = smoothstep(.0,.56,dissolve);
  color = mix(color, vec3(.29,.26,.30), .24 * smoothstep(.7,1.,cover) + .5 * haze);
  alpha *= 1. - .44 * haze;
  vec4 col = vec4(color,alpha);
  if (local.y < -124. && dissolve < .34) {
    vec3 pose = start_pose * (1. - cover);
    vec2 cap = rim_point(local,pose.xy,pose.z);
    vec4 curls = streamers(cap,phase,cover,dissolve);
    curls.a *= (1. - smoothstep(11.,25.,rim)) * (1. - .44 * pose.z);
    col = over(col,curls);
  }
  COLOR = col * tint;
}
