shader_type canvas_item;
render_mode unshaded;

uniform bool frame_only = false;
uniform float phase;
uniform float surge;
uniform float flow;
uniform float tilt;
uniform float bob;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

// A quarter ellipse continues each painted arc past the gold bevel. At its
// vertical tangent the path joins the sides and curls under the card.
float streamer(vec2 p, float side, float edge, float sway) {
  float x = abs(p.x);
  float y = p.y + (bob - (p.x - 13.75) * tilt) * (1. - smoothstep(77.,133.,x));
  // The right brushstroke sits lower, just below the painted butterfly.
  float center = 45. - side * 8.;
  vec2 radius = vec2(108. + sway, 55.);
  vec2 q = vec2(x - 44., y + center) / radius;
  float r = length(q);
  float bend = (r - 1.) * r / max(length(q / radius), .001);
  return mix(bend, edge - 8. - sway, smoothstep(-8.,8.,y + center));
}

void fragment() {
  vec2 p = (UV - .5) * vec2(416.,544.);
  vec2 q = abs(p) - vec2(107.,167.);
  float d = length(max(q,vec2(0.))) + min(max(q.x,q.y),0.) - 37.;
  float x = abs(p.x);
  if (d > 43. || (d < -25. && (x < 45. || p.y < -149. || p.y > -20.))) {
    discard;
  }

  float side = sign(p.x);
  float arc = atan(p.y * .71,p.x);
  float twist = sin(arc * 4. - flow) * (7. + 4. * surge) + 3. * cos(arc * 7. + phase);
  float ribbon = streamer(p, side, d, twist);
  if (frame_only) {
    ribbon = d - 8. - twist;
  }
  float height = smoothstep(-149.,-132.,p.y);
  float start = smoothstep(46.,112.,x);
  float tail = 1. - smoothstep(165.,221.,p.y) * (1. - smoothstep(8.,126.,x));
  float reach = mix(start,tail,smoothstep(135.,185.,p.y)) * height;
  float fold = .5 + .5 * sin(arc * 5. - 2. * flow + .7 + p.x * .004);
  float swell = smoothstep(82.,144.,x) * (1. - smoothstep(-50.,35.,p.y));
  float width = (.65 + 4.6 * fold * fold + 1.65 * swell) * reach;
  float body = 1. - smoothstep(-.65,.65,abs(ribbon) - width);
  float line = exp(-abs(ribbon + .68 * width) * 1.1);
  float shine = exp(-abs(ribbon) * .14);
  vec3 silk = mix(vec3(.10,.37,.89),vec3(.35,.96,1.),.18 + .62 * fold + .2 * swell);
  silk += vec3(.28,.31,.32) * line + vec3(.17,.11,.06) * surge;

  // A broken, dimmer echo leaves stretches of the original frame exposed.
  float echo = d - 5. + twist;
  float gleam = .5 + .5 * cos(arc * 5. - 2. * flow);
  float crown = 1. - smoothstep(-178.,-120.,p.y);
  float veil = exp(-abs(d) * .092) * smoothstep(-25.,-15.,d);
  float wisp = 1. - smoothstep(-.7,.7,abs(echo) - (.35 + 3. * gleam + crown));
  float back = wisp * (.2 + .56 * gleam) + .28 * exp(-abs(echo) * .21);
  back *= smoothstep(-23.,-10.,d);
  float glow = veil * (.51 + .22 * surge) + shine * reach * .48;
  vec3 color = vec3(.055,.079,.38) + vec3(.05,.31,.53) * (gleam * veil + shine * reach);
  vec3 reflection = mix(vec3(.38,.22,.95), vec3(.16,.92,1.),crown * (.5 + .5 * sin(arc * 3. - flow)));
  color = mix(color,reflection + vec3(.1,.12,.05) * gleam,back);
  color = mix(color,silk,body * reach);
  float opacity = max(max(back,glow),body * reach * .96);
  // Let the gold bevel catch some light where the ribbon crosses it.
  float bounce = exp(-abs(x - 131.) * .075 - abs(ribbon) * .062) * swell;
  color += vec3(.05,.36,.41) * bounce;
  opacity = max(opacity,bounce * .63);
  opacity *= mix(1.,smoothstep(-23.,-12.,d),smoothstep(-25.,0.,p.y));
  opacity *= 1. - smoothstep(26.,42.,d);
  COLOR = vec4(color,min(1.,opacity)) * tint;
}
