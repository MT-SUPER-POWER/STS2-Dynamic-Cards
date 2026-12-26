uniform sampler2D smoke : repeat_enable, filter_linear;

// Keep the angular planes of the painted clouds, with softer smoke between them.
float facets(vec2 p) {
  p.x += p.y * .46;
  vec2 cell = floor(p);
  vec2 f = fract(p);
  vec2 corner = f.x > f.y ? vec2(1.,0.) : vec2(0.,1.);
  float a = textureLod(smoke, cell * .093, 0.).r;
  float b = textureLod(smoke, (cell + corner) * .093, 0.).r;
  float c = textureLod(smoke, (cell + 1.) * .093, 0.).r;
  return (a - .5) + (b - a) * max(f.x, f.y) + (c - b) * min(f.x, f.y);
}

vec3 mist(float f) {
  vec3 col = mix(vec3(.27,.08,.23),vec3(.57,.17,.22),smoothstep(.05,.2,f));
  col = mix(col,vec3(.83,.32,.195),smoothstep(.29,.4,f));
  col = mix(col,vec3(.97,.52,.3),smoothstep(.49,.6,f));
  return mix(col,vec3(1.,.78,.48),smoothstep(.68,.78,f));
}

vec4 over(vec4 back, vec4 front) {
  float a = back.a * (1. - front.a);
  return vec4((back.rgb * a + front.rgb * front.a) / max(.0001, a + front.a), a + front.a);
}

vec2 rim_point(vec2 p, vec2 gaze, float settling) {
  p -= gaze * vec2(1.,1.2);
  p.y -= 5. * settling;
  p.x *= 1. - settling * .012;
  return p;
}

// Both passes sample the same current. The envelope stays near the title
// while the folds inside it travel from the tail to the leading edge.
vec4 streamer(vec2 p, float time, float pull, float lift, bool upper) {
  float dir = upper ? 1. : -1.;
  float seed = upper ? 1.1 : 4.2;
  float x = dir * p.x;
  float sweep = (upper ? 103. : 88.) * (pull + 1.1 * lift);
  float drift = x - sweep - time * (upper ? 58. : 47.);
  float center = -35. + 17. * sin(time * .93 + seed) + .84 * sweep;
  float u = (x - center) / (114. + 8. * sin(time * 1.36 + seed) + 11. * pull);
  if (abs(u) >= 1.) {
    return vec4(0.);
  }
  float roll = drift * .046 + seed;
  float swell = .5 + .5 * sin(roll + .62 * sin(.61 * roll + seed));
  float curl = smoothstep(53.,147.,x) * (25. * pull + 14. * lift);
  float line = (upper ? -214. : -203.) - dir * 6. * u + curl + 8. * pull * pull + 12. * lift;
  line += 3.6 * sin(.78 * roll) + 1.6 * sin(1.84 * roll + seed);
  float y = p.y - line;
  vec2 flow = vec2(drift / 28. + seed, y / 14. + time * .24);
  float billow = facets(flow);
  float detail = facets(flow * 2.16 + billow);
  float n = .72 * billow + .34 * detail;
  float across = y + 6. * n;
  float width = (1. - abs(u)) * (2.3 + 6.9 * swell + 4.1 * n);
  float edge = width - abs(across);
  float light = .27 + .23 * across / max(width,1.) + .21 * swell + n;
  float alpha = .67 * smoothstep(-1.2,.7,edge) + .22 * smoothstep(-5.,2.,edge);
  // A thin fold peels off the lee side, then disappears into the haze.
  float trail = abs(across + 4.2 * sin(roll + seed) + 2.7 * detail);
  alpha += .32 * (1. - smoothstep(.3,2.4,trail)) * (1. - alpha);
  return vec4(mist(light),alpha * (1. - smoothstep(.58,1.,abs(u))));
}

vec4 streamers(vec2 p, float time, float cover, float dissolve) {
  // The tips keep travelling as the veil opens, without stopping at the seam.
  float pull = cover * cover * (1.7 - .7 * cover);
  float lift = 1. - pow(1. - dissolve,3.);
  vec4 far_cloud = streamer(p,time,pull,lift,true);
  vec4 near_cloud = streamer(p,time,pull,lift,false);
  vec4 col = over(far_cloud,near_cloud);
  col.a *= (1. - .38 * pull) * (1. - smoothstep(0.,.34,dissolve));
  return col;
}
