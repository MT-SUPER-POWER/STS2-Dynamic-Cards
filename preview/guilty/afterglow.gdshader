shader_type canvas_item;
render_mode unshaded, blend_add;

uniform sampler2D painting : filter_linear;
uniform float seconds;
varying vec2 local;

void vertex() {
  local = VERTEX - vec2(208.,328.);
}

void fragment() {
  float t = smoothstep(.77,1.69,seconds);
  float flare = smoothstep(.46,.84,seconds) * (1.-smoothstep(.84,1.35,seconds));
  vec2 p = local + vec2(33.*t,94.*t);
  float ray = p.x-.31*p.y-43.;
  float sun = exp(-length((p-vec2(2.,-113.))/vec2(55.,68.)));
  vec3 color = vec3(1.,.62,.23) * (.68*sun+.19*exp(-abs(ray)*.036))*flare;
  color *= smoothstep(-327.,-212.,local.y)*(1.-smoothstep(-69.,84.,local.y));

  // Once the bezel has fallen away, the hand can finally rise out of the
  // painting. Reuse the gold brushwork, winding the last light off the wrist.
  vec2 q = (p+vec2(125.,172.))*4.;
  if (q.x > 360. && q.x < 583. && q.y > 32. && q.y < 441.) {
    vec3 paint = texture(painting,q/vec2(1000.,760.)).rgb;
    float gilt = smoothstep(.04,.16,paint.r-paint.b);
    float end = mix(456.,197.,smoothstep(.91,1.51,seconds));
    float flame = 1.-smoothstep(end-132.,end,q.y+16.*sin(q.x*.078+seconds*7.));
    flame *= 1.-smoothstep(.97,1.49,seconds);
    color += mix(paint,vec3(1.,.90,.56),.24+.72*t) * gilt * flame * smoothstep(.68,.83,seconds);
  }
  // A narrow glint travels through the fingertips, then closes.
  vec2 star = p - vec2(11., -155.);
  float glint = smoothstep(.68,.87,seconds)*(1.-smoothstep(.87,1.27,seconds));
  color += vec3(1.,.87,.55)*glint*(exp(-abs(star.y)*.83-abs(star.x)*.017)
         + exp(-abs(star.x)*.86-abs(star.y)*.062) + .75*exp(-length(star)*.125));
  COLOR = vec4(color,1.);
}
