// Keep the visible palm continuous over the lip. The shadow narrows into
// a pointed fold facing the painting as the wrist falls into the fog.
vec4 wrist_tail(int i, vec2 p) {
  vec4 root = roots[i];
  vec2 off = p-root.xy;
  float height = off.y;
  float hand = (1.-smoothstep(.2,.90,immersion[i]))*smoothstep(.10,.77,wakes[i].x);
  if (height < -34. || height > 41. || hand < .01) return vec4(0.);
  float lower = step(1.5,float(i));
  float side = sign(root.x);
  float slide = height*root.z/max(.48,-root.w);
  float base = smoothstep(-25.,26.,height);
  float to_center = mix(7.,34.,lower)*base*base;
  float flow = sin(height*.12+TAU*cycle+float(i))*(.9+2.3*base);
  float x = (off.x+slide)*side+to_center+flow;
  float width = mix(14.,15.,lower)*(1.-.89*smoothstep(-9.,30.,height));
  float coverage = smoothstep(-34.,-13.,height)*(1.-smoothstep(-5.,31.,height));
  float edge = 1.-smoothstep(width*.79,width+1.3,abs(x));
  float trim = 1.-smoothstep(.05,2.,abs(x+.52*width));
  float shade = smoothstep(-.05,.07,x/width-.17-.18*flow);
  float crease = smoothstep(-.13,.09,abs(x+height*.49+.25*flow)-width*.27);
  vec3 sleeve = mix(vec3(.57,.44,.73),vec3(.12,.06,.25),.79*base+.17*shade);
  sleeve += vec3(.08,.056,.145)*trim*base;
  float warmth = smoothstep(.59,1.,freedom);
  sleeve = mix(sleeve,sleeve*vec3(1.3,1.17,.86),warmth);
  return vec4(sleeve,edge*coverage*hand*hand_opacity[i]*(.47+.22*lower)*(1.-warmth*.40)*(.86+.14*crease));
}

// Arc length along both rails and the curved foot. The mist drifts
// independently of the grip. Only the short shadow under a wrist follows it.
vec4 mist_at_edge(float d) {
  vec2 q = vec2(abs(local.x)-116.,local.y-178.);
  float s = local.x;
  if (q.y<0.) s = sign(local.x)*(116.+22.5*PI-q.y);
  else if (q.x>0.) s = sign(local.x)*(116.+45.*atan(q.x,q.y));
  float a = cycle*TAU;
  float foot = smoothstep(150.,221.,local.y);
  float dark = 1.-smoothstep(.15,.82,freedom);
  float left = 1.-smoothstep(-166.,-34.,s);
  float right = smoothstep(246.,352.,s);
  float last = left*smoothstep(22.,117.,local.y)+right*(1.-smoothstep(-83.,4.,local.y));
  float current = s*.037+2.*a;
  float arc = 5.2*sin(current+.7*cos(.063*s+a))+3.*sin(.068*s+3.*a);
  vec2 p = vec2(.0038*s+cycle,(d-arc)*.012);
  float noise = cloud_at(p);
  float eddy = cloud_at(2.*p+vec2(.26,.45)*noise);
  float bank = smoothstep(-.26,.31,.76*noise+.42*eddy+.08*sin(current));
  float line = d-10.-6.*foot-arc-10.*noise-4.*eddy;
  float spread = 9.+11.*bank+5.*foot;
  float air = 1.-smoothstep(.0,spread,abs(line));
  float drift = cloud_at(vec2(s*.006+2.*cycle,line*.022)+vec2(eddy*.12,noise*.23));
  float ridge = line+2.6*drift+4.*sin(s*.078+3.*a+1.3*eddy);
  float thread = (1.-smoothstep(.07,1.62,abs(ridge)))*smoothstep(.47,.94,bank);
  float curl = (1.-smoothstep(.1,5.,abs(ridge-6.*sin(current))))*smoothstep(-.26,.29,eddy+drift);
  float bloom = 1.-smoothstep(.12,15.,abs(line-11.-7.*sin(current+eddy)-6.*drift));
  float gaps = smoothstep(.04,.95,.51+.53*sin(current+eddy*.8));
  float alpha = air*(.14+.26*bank)+bloom*(.075+.08*bank)+.34*thread+.20*curl;
  alpha *= mix(.18+.4*foot,1.,gaps)*mix(.39*last,1.,dark);
  float light = smoothstep(-.25,.30,noise+.5*drift+.16*eddy);
  vec3 ink = mix(vec3(.19,.084,.32),vec3(.54,.27,.75),light);
  ink = mix(ink,vec3(.82,.53,.94),thread*.72+curl*.29);
  ink = mix(ink,vec3(.82,.51,.42),smoothstep(.53,1.,freedom));
  vec4 fog = vec4(ink,alpha*.77);
  if (wandering) {
    int i = grip_at(local);
    vec4 root = roots[i];
    vec2 off = local-root.xy;
    float under = immersion[i];
    fog = over(fog,wrist_tail(i,local));
    // The roll of smoke that hides a slip stays against the rail.
    float dive = smoothstep(.02,.57,under)*(1.-smoothstep(.65,.98,under));
    float offset = i<2 ? off.y+18. : off.x;
    float fold = d-8.+noise*17.+4.*sin(.14*offset+a);
    float veil = (1.-smoothstep(0.,26.,abs(fold)))*(1.-smoothstep(10.,59.,abs(offset)));
    fog = over(fog,vec4(mix(vec3(.06,.022,.14),ink,.28*bank),.78*veil*dive));
  }
  fog.a *= smoothstep(-13.,.6,d)*(1.-smoothstep(34.,55.,d))*smoothstep(-164.,-106.,local.y);
  return fog;
}
