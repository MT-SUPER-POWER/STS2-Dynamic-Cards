// The forked trees lean with the same prevailing wind as the boss room.
// Each placement specifies the buried root and the exposed split end.
uniform sampler2D stump1 : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D stump2 : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D stump4 : source_color, filter_linear_mipmap, repeat_disable;
uniform bool trees;

vec2 wood_point(vec2 uv, int id, float t, float kick, out vec4 ink) {
  vec2 root = vec2(-153.,64.);
  vec2 tip = vec2(-104.,-96.);
  float thickness = .78;
  int tree = 4;
  if (id == 1) {
    root=vec2(-133.,115.); tip=vec2(-181.,-50.); tree=1; thickness=.61;
  } else if (id == 2) {
    root=vec2(119.,-151.); tip=vec2(171.,-243.); tree=4; thickness=.91;
  } else if (id == 3) {
    root=vec2(116.,41.); tip=vec2(189.,-82.); tree=1; thickness=.69;
  } else if (id == 4) {
    root=vec2(148.,20.); tip=vec2(110.,-113.); tree=4; thickness=-.86;
  } else if (id == 5) {
    root=vec2(125.,193.); tip=vec2(173.,77.); tree=2; thickness=.69;
  } else if (id == 6) {
    root=vec2(-160.,48.); tip=vec2(-52.,-16.); tree=4; thickness=.79;
  }
  vec2 foot_uv = tree==1 ? vec2(.27,.91) : vec2(.28,.90);
  vec2 grain = (tree==1 ? vec2(.978,.108) : vec2(.955,.052))-foot_uv;
  vec2 delta = uv-foot_uv;
  float x = dot(delta,grain)/dot(grain,grain);
  float y = dot(delta,vec2(-grain.y,grain.x))/dot(grain,grain);
  float sign_x = id==0 || id==1 || id==6 ? -1. : 1.;
  float sway = sin(t*2.71+float(id)*1.41)+.45*sin(5.6*t+float(id));
  float strain = 2.4*storm.y*sway + pull.x*4.;
  tip += vec2(strain-9.*pull.y,2.*sway+8.*pull.x);
  tip += vec2(sign_x*26.,19.)*kick;
  root.x += sign_x*kick*9.;
  vec2 axis = tip-root;
  vec2 p = root + x*axis + thickness*y*vec2(-axis.y,axis.x);
  p.x += sin(PI*clamp(x,0.,1.))*strain;
  float light = .78+.19*clamp(x,0.,1.);
  if (id==1 || id==2 || id==3) light *= .8;
  ink = vec4(light,float(tree),x,1.-kick*.53);
  return p;
}

vec4 wood_sample(vec2 uv, float tree) {
  return tree<1.5 ? texture(stump1,uv) : (tree<3. ? texture(stump2,uv) : texture(stump4,uv));
}

vec4 bark(vec2 uv, vec4 ink) {
  vec4 art = wood_sample(uv,ink.y);
  float sun = 1.-wood_sample(uv-vec2(.008,.014),ink.y).a;
  float grit = fract(31.975*fract(dot(floor(uv*348.),vec2(.37,.047))));
  float root = smoothstep(.08,.48,ink.z+.09*(grit-.5));
  float shade = wood_sample(uv+vec2(.004,-.025),ink.y).a*(1.-art.a);
  float splinter = .5+.5*sin((uv.x+.61*uv.y)*140.+2.*sin(uv.y*23.));
  vec3 painted = vec3(.058,.044,.052)+art.rgb*vec3(1.08,.91,.74)*ink.x;
  painted += vec3(.062,.035,.016)*smoothstep(.5,.95,splinter)*ink.z;
  painted = mix(painted,vec3(.98,.658,.234),sun*(.43+.25*splinter));
  vec3 wood = mix(vec3(.87,.61,.28),painted,.07+.93*root);
  float alpha = art.a*root;
  float shadow = .49*shade*root;
  return vec4(mix(wood,vec3(.094,.045,.05),shadow),max(alpha,shadow)*ink.a);
}
