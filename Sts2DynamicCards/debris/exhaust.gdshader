shader_type canvas_item;
render_mode unshaded;
uniform float age;
uniform float load_jet;
uniform float clock;
uniform vec2 heading;
uniform vec2 screw;

float hash(vec2 p) {
  vec3 h=fract(p.xyx*vec3(.109,.1031,.0973));
  h+=dot(h,h.yzx+33.33);
  return fract((h.x+h.y)*h.z);
}
float noise(vec2 p) {
  vec2 i=floor(p),f=fract(p);
  f=f*f*(3.-2.*f);
  return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
float jet(vec2 p,vec2 nozzle,vec2 axis,float radius,float extent) {
  vec2 v=p-nozzle;
  float u=dot(v,-axis)/extent;
  float x=dot(v,vec2(-axis.y,axis.x));
  float s=clamp(u,.0,1.);
  float chop=noise(vec2(x*.056,6.1*u-clock*17.))+.51*noise(vec2(x*.16,9.8*u-clock*24.));
  float width=radius*(.62+chop*.63)*(1.-s);
  float d=abs(x+sin(u*8.-clock*12.)*radius*.23*s+radius*s*.38*(chop-.6));
  return (1.-smoothstep(.0,width+.16,d))*smoothstep(-.039,.016,u)*(1.-s)*(.4+.86*chop);
}
void fragment() {
  vec2 p=UV*vec2(860.,1040.)-vec2(440.,420.);
  float v=smoothstep(-.076,.092,age);
  float m=max(age,.0);
  float scorch=smoothstep(.035,.62,m);
  vec2 q=vec2(dot(p,vec2(-heading.y,heading.x)),dot(p,heading));
  float av=354.-730.*scorch;
  float grain=noise(vec2(.066*q.x,.014*q.y+clock*11.));
  float ripple=noise(vec2(.19*q.x,.025*q.y+clock*19.));
  float heat=.0;
  float gas=.0;
  // Purge the two open lines just before the orbital material breaks away.
  vec2 vent_a=normalize(mix(vec2(-.59,-.807),heading,v));
  vec2 vent_b=normalize(mix(vec2(.47,-.84),heading,v));
  float length1=28.+load_jet*17.+142.*v;
  float flush=.10*load_jet+.86*v;
  gas+=jet(p,vec2(150.,-98.),normalize(vent_a+vec2(-.25,.0)),14.+22.*v,length1*.93)*flush*(1.-smoothstep(.026,.23,age));
  gas+=jet(p,vec2(-151.,143.),vent_b,15.+23.*v,length1*1.31)*flush*(1.-smoothstep(.094,.33,age));
  float eddy=noise(vec2(.072*q.x,.026*q.y+clock*7.));
  float fume=gas*clamp(.1+1.02*ripple+.68*grain,.0,1.);
  // A ragged moving air front, compressed and then drawn down the tail.
  float x=abs(q.x-11.);
  float crown=q.y+.0014*q.x*q.x;
  vec2 n=q*vec2(.036,.008);
  float pressure=crown-av+102.*(noise(n)-.5)+46.*(noise(n*3.4)-.5);
  float window=smoothstep(.145,.224,m)*(1.-smoothstep(.365,.503,m));
  float ragged=.1+2.1*pow(clamp(.43*grain+.66*ripple+.28*eddy,.0,1.),3.);
  float lip=exp(-abs(pressure)*.057);
  float runoff=exp(-abs(pressure)*.023)*smoothstep(-6.,8.,pressure);
  float wave=(lip*.54+runoff*.55*ragged)*window*(1.-smoothstep(121.,209.,x));
  wave*=(1.-smoothstep(137.,172.,abs(p.x)))*(1.-smoothstep(199.,236.,abs(p.y)));
  float tail=0.;
  if (age>.0) {
    vec2 rel=p-screw;
    vec2 stream=vec2(dot(rel,vec2(-heading.y,heading.x)),dot(rel,heading));
    float f=clamp(-stream.y/446.,.0,1.);
    float pulse=(.9+.23*sin(clock*44.));
    float broken=(grain*.56+ripple*.44);
    float radius=mix(123.,38.,smoothstep(.21,.63,m))*(1.-.82*f);
    float dx=abs(stream.x+(grain-.5)*(14.+31.*f)+.65*f*sin(40.*f-clock*18.));
    float tongues=noise(vec2(.036*stream.x, .011*stream.y+clock*9.));
    float edge=1.-smoothstep(.05,1.23,dx/max(1.,radius));
    float wick=pow(max(.0,.5+broken-.48*f),1.7);
    float vorticity=.68+1.15*pow(tongues,1.2);
    tail=edge*wick*vorticity*(1.-f)*pulse*smoothstep(-.05,.21,-stream.y/139.);
    tail*=smoothstep(.21,.42,m)*(1.-smoothstep(.605,.94,m));
    float shell=abs(stream.y+.009*stream.x*stream.x-45.+(grain-.5)*4.);
    float halo=exp(-shell*.095)*(1.-smoothstep(31.,103.,dx));
    heat+=halo*smoothstep(.35,.5,m)*(1.-smoothstep(.61,.79,m))*.76;
  }
  heat+=wave*.84+tail;
  float bright=smoothstep(.16,.98,heat);
  vec3 hot=mix(vec3(.70,.072,.008),vec3(1.,.396,.021),bright);
  hot=mix(hot,vec3(1.,.94,.51),smoothstep(.81,1.47,heat));
  hot=mix(hot,vec3(1.,.99,.87),smoothstep(1.5,2.11,heat));
  float a=smoothstep(.008,1.,heat)*.84+.34*heat;
  // White gas under the brief amber flash at each broken fitting.
  vec3 steam=mix(vec3(.35,.30,.29),vec3(.96,.862,.70),smoothstep(.32,.84,eddy));
  steam+=vec3(.58,.14,.015)*smoothstep(.37,1.,fume);
  float mist=clamp(.85*fume,.0,.83)*(1.-clamp(a,.0,1.));
  hot=(steam*mist+hot*a)/max(.0005,a+mist);
  a+=mist;
  float cut=smoothstep(.0,.12,UV.y)*(1.-smoothstep(.8,1.,UV.y))*(1.-smoothstep(.78,.96,abs(2.*UV.x-1.)));
  COLOR=vec4(hot,min(a,1.)*cut);
}
