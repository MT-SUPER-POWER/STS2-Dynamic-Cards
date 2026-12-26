shader_type canvas_item;
render_mode unshaded;

uniform sampler2D smoke : repeat_enable, filter_linear;
uniform float phase;
uniform float surge;
uniform bool frame_only = false;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

float outline(vec2 p) {
  vec2 q = abs(p) - vec2(120.,181.);
  return length(max(q,vec2(0.))) + min(max(q.x,q.y),0.) - 25.;
}

void fragment() {
  vec2 p = (UV - .5) * vec2(416.,544.);
  float d = outline(p);
  float x = abs(p.x);
  // Firelight reaches the bevel and the two lower portrait corners.
  // Leave the title, type plaque and rules outside its reach.
  float side = smoothstep(85.,136.,x) * smoothstep(-147.,-96.,p.y);
  float foot = smoothstep(31.,108.,x) * smoothstep(-53.,10.,p.y);
  float bevel = frame_only ? 0. : max(side,foot) * (1. - smoothstep(15.,32.,p.y)) * (1. - smoothstep(140.,157.,x));
  if ((d < -22. && bevel <= 0.) || d > 64.) {
    discard;
  }
  // Pull vertical filaments through two different rising layers of smoke.
  // Above the crown, flames rise from the top edge rather than the corners.
  vec2 drift = vec2(p.x, p.y + phase * 89.);
  float sway = textureLod(smoke, drift / vec2(146.,217.), 2.).r - .5;
  drift.x += sway * 30. + sin(p.y * .08 + phase * 6.) * 3.;
  float broad = textureLod(smoke, drift / vec2(103.,232.) + vec2(0.,phase * .19), 2.).r;
  float fine = textureLod(smoke, drift / vec2(56.,125.) - vec2(.12,phase * .11), 2.).r;
  float noise = broad * .73 + fine * .27;
  float rise = 1. - smoothstep(-217.,-171.,p.y);
  float base = smoothstep(185.,215.,p.y);
  float extent = 16. + 17. * rise + 12. * surge - 7. * base;
  float outside = max(0.,d - 1.) / extent;
  float inside = max(0.,-d - 1.) / (14. + 5. * surge);
  float ridge = noise * 1.12 + .17 + .075 * surge - outside * .68 - inside * .86 - .11 * base;
  // The inner tongues share the updraft with the outer flame. Their roots
  // follow the bottom of the artwork, curling up the sides near the bevel.
  float lip = max(x - 139., p.y - 14. + 3. * surge);
  float pool = noise * 1.26 - .26 + .13 * surge - abs(lip + 11. * sway) / (30. + 17. * surge);
  float embers = pool - (1. - bevel) * .73;
  ridge = max(ridge, embers);
  float line = exp(-abs(d + 2. + 5. * sway) * .38);
  float body = smoothstep(.17,.29,ridge);
  float gold = smoothstep(.52,.59,ridge);
  float core = smoothstep(.81,.89,ridge + .08 * line);
  vec3 fire = mix(vec3(.76,.043,.012),vec3(1.,.29,.015),smoothstep(.27,.47,ridge));
  fire = mix(fire,vec3(1.,.56,.047),gold);
  fire = mix(fire,vec3(1.,.88,.39),core);
  fire += vec3(.2,.21,.24) * line + vec3(.1,.17,.10) * surge;
  float aura = exp(-.069 * abs(d)) * (.61 + .31 * surge);
  float opacity = max(aura, body * (.86 + .14 * gold));
  float light = bevel * (.12 + .43 * noise + .16 * surge);
  fire += vec3(.23,.29,.06) * bevel * (1. - body);
  float inner = smoothstep(.12,.51,embers) * bevel;
  opacity = max(opacity * smoothstep(-22.,-15.,d),max(inner,light));
  opacity *= 1. - smoothstep(41.,63.,d);
  COLOR = vec4(fire,opacity) * tint;
}
