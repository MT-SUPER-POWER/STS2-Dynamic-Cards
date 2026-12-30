// A dark ink outline, ruby body, narrow orange meniscus and a broken
// reflection. Keep these values common to the rails, pendants and spray.
vec3 lacquer(float light, float glaze, float heat) {
  vec3 c = mix(vec3(.105,.002,.039),vec3(.52,.001,.066),smoothstep(-.05,.45,light));
  c = mix(c,vec3(.95,.016,.039),smoothstep(.42,.76,light));
  c = mix(c,vec3(1.,.25,.013),smoothstep(.74,1.08,light));
  c += vec3(.42,.086,.011) * heat * (.28+light);
  return mix(c, mix(GOLD, HOT, smoothstep(.45,.96,glaze)), clamp(glaze,0.,1.));
}

vec4 over(vec4 bottom, vec4 top) {
  float a = top.a + bottom.a * (1.-top.a);
  return vec4(mix(bottom.rgb,top.rgb,top.a/max(.001,a)),a);
}

float stroke(float width, float d, float aa) {
  return 1. - smoothstep(width-aa, width+aa, abs(d));
}

float fuse(float a, float b, float radius) {
  float h = max(radius - abs(a-b),0.) / radius;
  return min(a,b) - h*h*radius*.25;
}

// Concave neck, round heavy end. As it pinches off, the stem draws
// upwards while the free bead accelerates away under gravity.
vec4 pendant(vec2 p, float radius, float stem, float fall, float bend, float heat, float aa) {
  float length_y = max(.1,stem - radius*1.46*min(1.,fall));
  float h = clamp(p.y / length_y,0.,1.);
  float x = p.x - bend * h * h;
  float thick = (.21+.14*h) + 1.23*pow(1.-h,4.);
  float lip = abs(x) - radius*thick;
  float stalk = max(lip,max(p.y-length_y,-p.y));
  vec2 centre = p - vec2(bend, stem + radius*fall);
  float head = length(centre * vec2(1.,.85)) - radius;
  float d = fuse(stalk,head,radius*.78);
  float alpha = (1.-smoothstep(-aa,aa,d-.81)) * smoothstep(.0,radius*1.1,p.y);
  float bulb = 1.-smoothstep(.15,1.3,length(centre)/radius);
  float shine = stroke(.12*radius,x+min(thick,.93)*radius*.63,aa) * (.53+.41*sin(h*6.));
  float spot = 1.-smoothstep(.1*radius,.16*radius+aa,length(centre+radius*vec2(.47,.39)));
  float lower = stroke(.09*radius,head+.16*radius,aa) * smoothstep(-.18,.75,centre.y/radius);
  float mid = .47+.18*bulb-.23*x/radius+.31*lower+.16*cos(h*5.);
  vec3 body = lacquer(mid, max(shine*(1.-bulb),spot+.72*lower),heat);
  body = mix(body,INK,smoothstep(-.37-aa,.32,d));
  return vec4(body,alpha);
}
