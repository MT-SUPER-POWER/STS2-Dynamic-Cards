shader_type canvas_item;
render_mode unshaded;

uniform float time;

float hash(float x) {
  return fract(sin(x*31.28+1.684)*13798.12);
}

void fragment() {
  vec2 p = (UV-.5)*vec2(1344.,768.);
  float t = max(.0,time);
  vec2 flat_p = p*vec2(1.,2.34);
  float dist = length(flat_p);
  float theta = atan(flat_p.y,flat_p.x+.001);
  float wedge = theta*4.13803+.21*sin(9.*theta)+.16*sin(5.*theta);
  float seed = hash(floor(wedge));
  float corner = abs(fract(wedge)-.5);
  float ridge = sin(theta*8.)*8.+cos(theta*11.)*6.+cos(theta*3.)*12.;
  float radius = max(6.,(144.+34.*seed-24.*corner+ridge)*smoothstep(-.008,.118,t));
  float r = dist/radius;
  float heat = .09+.91*exp(-1.32*t);
  // The inner wall faces away from the light. A broken raised lip and
  // long radial cracks remain visible after the flash has cleared.
  float bowl = 1.-smoothstep(1.03,1.47,r);
  vec3 c = vec3(.072,.035,.067)*.55;
  float a = max(bowl,.76*exp(-1.06*r));
  float mouth = length(flat_p+vec2(0.,13.))/(radius*.665);
  if (r<1.12) {
    if (mouth>1.) {
      // Jagged upper and lower bevels of the overturned basalt plates.
      float break_at = .82+.14*seed-.25*corner+.08*sin(theta*17.);
      float plane = step(r,break_at) + .26*step(fract(wedge),.42);
      float z = 1.-smoothstep(.71,.88,r);
      c = mix(vec3(.126,.071,.11),vec3(.35,.29,.285),seed);
      c *= .58+.62*plane+.26*sign(p.y);
      c += vec3(.54,.085,.002)*z*heat;
      if (r>1.03 || corner>.444) c *= .33;
      if (mouth<1.046 || (corner>.455 && seed>.44 && r<.94)) c += vec3(1.26,.21,.0)*(.41+heat);
      if (abs(r-break_at)<.026 && corner<.4) c += vec3(1.,.38,.046)*(.34+.75*heat);
    } else {
      float wall = length(flat_p-vec2(0.,38.))/(radius*.74);
      float vein = step(.86,wall+seed*.19);
      c += vec3(.32,.04,.021)*wall*wall*(.44+heat);
      c += vec3(.31,.091,.009)*vein*(seed+.2)*heat;
      c += vec3(.92,.17,.004)*exp(-12.*abs(mouth-.99))*(.43+heat);
      c += vec3(.69,.086,.003)*heat*pow(1.-mouth,3.);
    }
    a = 1.;
  } else {
    float fissure = .22*abs(fract(dist*.014+seed)-.5)+.003*dist*seed;
    float crack = abs(fract(wedge+fissure)-.5);
    if (crack < .071/(r*r) && r<1.08+.89*seed) {
      c = vec3(1.,.26,.015)*heat;
      a = .92;
    }
  }
  // Broad angular tongues break upward from a compressed white core.
  float radial = atan(-p.y,p.x+.001);
  float spikes = radial*2.7+.26+.15*sin(radial*10.);
  float offset = hash(floor(spikes)+6.);
  float tooth = max(.0,1.-abs(fract(spikes)-.50)*2.);
  float star = 99.+(89.+296.*offset)*pow(tooth,1.4+1.3*offset);
  float arc = length(p*vec2(.92,p.y>0. ? 2.7 : .97));
  float flare = arc / (star*(.42+smoothstep(.0,.111,t))+.01)+t*3.35;
  vec3 plasma = mix(vec3(1.,1.,.89),vec3(1.,.23,.009),smoothstep(.86,1.23,flare));
  float white = 1.-smoothstep(1.11,1.34,flare);
  c = mix(c,plasma,white);
  a = max(a,white);
  float ring = abs(dist-550.*(1.-exp(-4.1*t))-.24*ridge);
  float wave = (1.-smoothstep(.12,.65,t))*(exp(-.19*ring)+.41*exp(-.028*ring))*(.63+.33*sin(theta*5.7));
  float glow = exp(-arc*.0062)*(1.-smoothstep(.03,.65,t));
  c += vec3(1.,.63,.27)*wave + vec3(1.,.25,.025)*glow;
  a += wave+glow;
  float fade = (1.-smoothstep(1.47,2.47,t))*(1.-smoothstep(292.,378.,abs(p.y)))*(1.-smoothstep(553.,667.,abs(p.x)));
  COLOR = vec4(c,min(1.,a)*fade*COLOR.a);
}
