shader_type canvas_item;
render_mode unshaded;

#include "res://Sts2DynamicCards/ascenders_bane/cloud.gdshaderinc"

uniform vec2 bounds;
uniform vec2 gaze;
uniform float phase;
uniform float settling;
uniform bool frame_only;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

vec4 over(vec4 back, vec4 front) {
  float a = back.a * (1. - front.a);
  return vec4((back.rgb * a + front.rgb * front.a) / max(.0001, a + front.a), a + front.a);
}

// The two separate wisps above the name move at different depths.
vec4 streamer(vec2 p, float seed, float wind) {
  vec2 drift = (p + vec2(wind * 25.,phase * 4.)) / vec2(22.,13.);
  float n = facets(drift) * .69 + facets(drift * 2.1) * .38;
  float u = p.x / 115.;
  float width = max(0.,1. - abs(u)) * (6.2 + 3.2 * sin(8. * u + seed + wind));
  float y = p.y + u * (10. - seed * 1.2) + 3. * sin(5. * u + wind * .79 + seed) + n * 8.;
  float edge = width * (.92 + n) - abs(y);
  float lit = .34 + .35 * y / max(width, 1.) + n;
  float alpha = .67 * smoothstep(-1.2,.7,edge) + .22 * smoothstep(-6.,2.,edge);
  return vec4(mist(lit),alpha * (1. - smoothstep(.66,1.,abs(u))));
}

// The two banks pass each other, turning behind the bevel at each end.
vec4 current(vec2 p, float height, float bend, float tilt, float seed, float d) {
  float x = abs(p.x);
  float direction = height < 0. ? 1. : -1.;
  // Turn just outside the 145-unit bevel. Keep the long vertical sweep
  // behind the card independent of the much narrower horizontal bend.
  float span = 152. - bend;
  float slope = tilt * p.x + 5. * sin(p.x * .025 - direction * phase * .75 + seed);
  float stretch = 1.40 + .82 * step(0.,height) + .25 * sin(phase * .64 + seed + p.x * .012);
  float h = (p.y - height - slope) / stretch + bend;
  vec2 q = vec2(max(0.,x - span), h);
  float radius = length(q);
  float offset = radius - bend;
  if (abs(offset) > 34.) {
    return vec4(0.);
  }
  float depth = smoothstep(-24.,15.,h);
  float outside = smoothstep(-3.,2.,d);
  float shown = mix(outside,1.,depth);
  if (height < 0. && frame_only) {
    shown *= smoothstep(-16.,-6.,d);
  }
  shown *= 1. - smoothstep(19.,34.,abs(offset));
  if (shown < .001) {
    return vec4(0.);
  }

  float half_loop = 2. * span + PI * bend;
  float along = span + bend * acos(clamp(q.y / max(.001,radius),-1.,1.));
  if (x < span) {
    along = h < 0. ? half_loop - x : x;
  }
  float angle = sign(p.x) * along * PI / half_loop;
  float drift = angle - phase * direction * (height < 0. ? .49 : .41) + seed;
  float swell = .5 + .5 * sin(drift * 3. + 1.1 * sin(drift * 2.));
  float curl = sin(drift * 5. + phase * .69);
  vec2 flow = vec2(cos(drift),sin(drift));
  float billow = facets(flow * 6.1 + vec2(phase * .42, offset * .075));
  float fold = facets(flow * 17. + vec2(offset * .14 - phase * .41,billow * 1.6));
  float n = .68 * billow + .51 * fold;
  float center = 3. * curl + 1.4 * sin(drift * 9. - phase * .38) + 7. * n;
  float across = (offset - center) * mix(1.,stretch,abs(q.y) / max(.01,radius));
  float eddy = sin(4. * drift - phase * .46) * 10. + n * 14.;
  float plume = facets(flow * 25. + vec2(phase * .67 + 2.2 * n,across * .21));
  float width = max(.3,1. + swell * (5.3 + 9. * n) + 4. * fold);
  float edge = width - abs(across + n * 4.) + 4. * plume;
  float density = smoothstep(-1.75,1.,edge);
  float veil = smoothstep(-12.,6.,edge - billow * 18. + plume * 7.);
  // A loose secondary fold separates from the lit underside, then frays.
  float ribbon = abs(across - eddy + fold * 6. + 4. * plume);
  float tail = 1. - smoothstep(.6,3.8 + 3. * swell,ribbon);
  float thin = 1. - smoothstep(.25,2.5,abs(across + eddy * 1.24 - 5. * curl + 2. * plume));
  float a = density * .51 + veil * .26 + tail * .28 + thin * .18;
  a *= (.17 + .83 * smoothstep(.0,.71,swell + .88 * billow)) * shown;
  float light = .34 + .19 * across / max(width,2.) + n * .88 + .07 * curl + plume * .34;
  vec3 color = mix(vec3(.91,.56,.49),mist(light),.18 + .82 * density);
  return vec4(color, min(.87,a) * (.64 + .36 * depth));
}

void fragment() {
  vec2 local = (UV - .5) * bounds;
  vec2 q = abs(local) - vec2(110.,170.);
  float d = length(max(q,vec2(0.))) + min(max(q.x,q.y),0.) - 35.;
  vec2 p = local - gaze * vec2(1.,1.2);
  p.y -= 5. * settling;
  p.x *= 1. - settling * .012;
  float x = abs(p.x);
  if (d > 25. || (d < -21. && (p.y < -111. || (p.y > 26. && p.y < 142.) || frame_only))) {
    discard;
  }
  vec4 col = vec4(0.);
  if (p.y < -179.) {
    col = streamer(p + vec2(32. + 14. * sin(phase * .52),215.),1.1,phase);
    col = over(col,streamer(p + vec2(-38. - 16. * cos(phase * .44),205.),4.2,-.83 * phase));
  }
  if (p.y < 33.) {
    vec4 upper = current(p,-21.,40.,-.163,.32,d);
    upper.a *= (1. - smoothstep(4.,26.,p.y)) * mix(.61,1.,smoothstep(47.,120.,x));
    col = over(col,upper);
  }
  if (p.y > -56.) {
    vec4 lower = current(p,199.,42.,.065,1.74,d);
    lower.a *= smoothstep(-53.,23.,p.y) * smoothstep(149.,174.,p.y + max(0.,x - 124.) * 4.);
    col = over(col,lower);
  }
  // Feather only the loose ends, leaving the thick and thin folds intact.
  col.a *= 1. - smoothstep(11.,25.,d);
  col.a *= 1. - .44 * settling;
  COLOR = col * tint;
}
