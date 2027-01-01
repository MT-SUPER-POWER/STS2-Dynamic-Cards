shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float time;

void fragment() {
  float u = UV.x;
  float v = UV.y*2.-1.;
  float ripple = sin(27.*u-time*26.)*sin(13.*u+v*7.+time*14.);
  float d = abs(v+.11*(1.-u)*ripple);
  float core = exp(-9.*d);
  float fire = exp(-3.4*d)*(.83+.17*ripple);
  float sparks = pow(max(0.,sin(u*78.-time*33.+v*7.)*cos(v*21.+u*12.)),14.);
  vec3 c = vec3(1.4,.24,.018)*fire+vec3(1.36,.77,.13)*core*u;
  c += vec3(1.,.43,.06)*sparks*(1.-d);
  COLOR = vec4(c,COLOR.a*smoothstep(0.,.78,u)*(1.-smoothstep(.76,1.,d)));
}
