shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float time;
void fragment() {
  vec2 p = UV*vec2(490.,240.) - vec2(383.,120.);
  float core = length(p);
  float tail = clamp(-p.x/362.,.0,1.);
  vec2 a = vec2(p.x,p.y + 31.*tail*tail);
  float streak = exp(-.11*abs(a.y)-.008*abs(a.x));
  float star = exp(-.30*abs(p.x)-.032*abs(p.y));
  float haze = exp(-.037*core);
  float line = 0.;
  for (int i=0; i<7; i++) {
    float k = float(i)+.62;
    float curve = sin(k*5.1+time*15.)*25.+cos(3.*k)*tail*75.;
    float f = abs(a.y + curve*sqrt(tail));
    line += (1.-smoothstep(.0,1.+k*.27,f))*(1.-smoothstep(.0,.32+.09*k,tail));
  }
  if (p.x>0.) line *= 1.-smoothstep(.0,21.,p.x);
  vec3 c = vec3(1.,.266,.023)*(haze*2.+.84*line);
  c += vec3(1.,.87,.47)*(1.67*streak+1.44*star+exp(-.085*core));
  c *= smoothstep(.0,.1,UV.x)*(1.-smoothstep(.82,1.,UV.x))*(1.-smoothstep(.75,1.,abs(p.y)/120.));
  COLOR = vec4(c,COLOR.a);
}
