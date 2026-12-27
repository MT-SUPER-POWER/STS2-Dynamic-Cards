shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/soot/powder.gdshaderinc"

uniform float flame;
uniform float snuff;
uniform float updraft;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

// A bent taper with a short second tongue and a pale core. Its base is
// fixed to the painted wick, even as the smoke in the background turns.
vec3 candle(vec3 paint, vec2 w, float fire) {
  float flicker = sin(phase*9.3) + .46*sin(phase*16.1);
  float h = 5. + (26. + 2.9*flicker)*fire + 20.*air.y + 32.*air.z;
  float t = clamp(-w.y/h,0.,1.);
  float lean = t*t*(1.5 + 5.3*flicker + 10.*air.y) - 8.*sin(t*5.6-phase*.15)*t;
  float x = w.x - lean*fire;
  float r = 1.5 + 8.7*fire + 3.1*air.y + 11.*air.z;
  float width = r * pow(max(0.,1.-t),.64) * (.57 + .46*sin(t*5.1+.15));
  float d = length(vec2(x,max(w.y,0.))) - width + max(0.,-w.y-h);
  float fork = clamp(-w.y/(h*(.54+.065*flicker)),0.,1.);
  float off = w.x+r*(.38+.65*fork+.23*sin(fork*4.));
  float tip = length(vec2(off,max(w.y,0.))) - r*.46*(1.-fork);
  if (fire>.2 && fork<1.) d = min(d,tip);
  vec3 outer = mix(vec3(.91,.157,.025),vec3(1.,.57,.049),1.-smoothstep(-2.1,-.4,d));
  vec3 body = mix(outer,vec3(1.,.862,.345),1.-smoothstep(-4.1,-2.8,d+.065*max(-w.y,0.)));
  float core = length(vec2(x+1.,(w.y+.15*h)*.52));
  body = mix(body, vec3(1.,.995,.837), 1.-smoothstep(.35*r,.49*r,core));
  paint += vec3(.95,.215,.019) * exp(-max(0.,d)*.16) * .66;
  return mix(paint,body,1.-smoothstep(-.3,.65,d));
}

void fragment() {
  vec2 p = (UV-.5)*vec2(250.,190.) - vec2(0.,73.);
  vec2 w = p - vec2(-14.5,-86.);
  float breath = .54 + .23*sin(phase*3.7) + .14*sin(phase*6.2+1.2);
  float lift = max(air.x,surge);
  float fire = max(smoothstep(0.,1.,flame)*(1.-surge),air.z);
  float light = .12 + .14*breath + .59*fire + .47*air.y + 1.7*air.z;
  float impact = arrival.y;
  float height = smoothstep(-15.,67.,-w.y);

  // Pull the black curls apart above the candle. Lock the painted wax
  // and wick in place. Only the cool, violet ink moves with the draft.
  vec2 shift = vec2(sin(w.y*.078 + phase*1.95)*4.2,cos(p.x*.055-phase*1.49)*2.8);
  shift += vec2(-6.,5.)*impact;
  shift += vec2(-w.x*.135,14.)*(.52*lift+.71*air.y+surge);
  vec2 uv = clamp(UV + height*shift/vec2(250.,190.),.002,.998);
  vec3 ink = texture(TEXTURE,uv).rgb;
  float wax = smoothstep(.02,.31,ink.r-ink.b);
  float dist = length(w*vec2(1.,.83));
  float bloom = exp(-dist/(14.+27.*fire+31.*air.z));
  float lum = dot(ink,vec3(.30,.56,.14));
  vec3 cold = mix(vec3(.065,.045,.095)+lum*vec3(.70,.66,.85),ink,.38+.38*wax);
  vec3 paint = mix(cold,ink,.12+.88*lift);
  paint *= 1.-(.24-.2*wax)*(1.-lift);
  paint += vec3(.99,.27,.046)*bloom*light*(.75+.43*wax);
  paint += vec3(.235,.09,.019)*wax*light*exp(-length(p-vec2(-17.,-49.))*.023);
  // Brief reflected heat from the coal. No flame silhouette until focus.
  paint += vec3(1.,.171,.022)*impact*(1.34*exp(-dist*.026)+.16*wax);

  // The ash lies on the lower ledge and climbs both corners. The centre
  // clears before the edges, with a small lip at the receding boundary.
  float side = smoothstep(40.,128.,abs(p.x));
  float grit = grain(p);
  float n = banks(p+vec2(54.,177.)+vec2(1.6,2.8)*sin(phase*.61));
  float ledge = p.y + 8. + 48.*side*side + 8.*sin(.085*p.x) + (n-.5)*37.;
  ledge -= lift*(26.+29.*side) + 7.*air.y + 9.*impact;
  float mask = smoothstep(-3.,1.8,ledge + 3.1*(grit-.5));
  float dust = smoothstep(-24.,0.,ledge+(grit-.5)*12.);
  float ridge = 1.-smoothstep(.8,6.,abs(ledge-1.));
  vec3 ash = charcoal(.19+.56*n+.25*ridge-.009*max(0.,ledge-8.),grit);
  ash += vec3(.44,.134,.042)*light*ridge*exp(-abs(p.x)*.017);
  ash += vec3(.72,.179,.035)*impact*ridge;
  paint = mix(paint,ash, (.88*mask+.11*dust)*(1.-surge));

  // A crest rolls off each bank before it breaks into individual motes.
  // The two sides shear at different speeds and drift beyond the sill.
  if (updraft<1.1 || arrival.x<1.) {
    bool falling = arrival.x<1.;
    float kick = falling ? arrival.x-.125 : updraft;
    float k = clamp((kick-.05-.054*step(0.,p.x))/.84,0.,1.);
    float rise = 1.-(1.-k)*(1.-k);
    vec2 drift = vec2(abs(p.x)-rise*35., p.y+rise*(falling ? 58. : 148.));
    float curl = 11.*sin(.055*p.y+8.*rise);
    float body = banks(vec2(drift.x*sign(p.x)+curl,drift.y+11.*k));
    float gap = drift.y+22.*side+(body-.5)*71.+curl;
    float clumps = smoothstep(.16,.63,body+.06*grit+.12*(1.-k));
    float cloudlet = 1.-smoothstep(4.,33.+21.*k,abs(gap));
    cloudlet *= smoothstep(16.,56.,drift.x)*smoothstep(0.,.15,k)*(1.-smoothstep(.26,.94,k));
    float light_rim = 1.-smoothstep(.5,5.,abs(gap+13.));
    vec3 dust_lit = charcoal(.08+body*.64+.16*light_rim,grit);
    dust_lit += vec3(.33,.11,.042)*light*light_rim;
    paint = mix(paint,dust_lit,cloudlet*clumps*(falling ? .72 : 1.));
  }

  // Fine smoke rises from the pinprick. On release the last tongue
  // stretches, detaches from the wick and thins out as it climbs.
  float trail = smoothstep(.045,.18,snuff)*(1.-smoothstep(.38,1.04,snuff));
  float u = clamp(-w.y/81.,0.,1.);
  float bend = 7.*sin(7.*u-3.2*phase)+3.*sin(13.*u-4.3*phase);
  float center = u*(10.+bend*2.5+trail*13.-impact*21.) + bend*.46;
  float plume = banks(p*.93+vec2(8.*phase,31.*phase));
  float width = 1.2+u*(7.+5.*trail+6.*impact) + 2.8*trail;
  float curl = abs(w.x-center-(plume-.5)*width*1.8)/width;
  float steam = (1.-smoothstep(.16,1.16,curl))*(.37+.55*plume);
  steam *= smoothstep(.01,.12,u)*(1.-smoothstep(.50,1.,u))*(1.-fire);
  steam *= .43 + .56*trail + .22*impact;
  paint = mix(paint,vec3(.86,.79,.80),steam);
  paint += vec3(.98,.35,.045)*exp(-dist*.113)*(.52+breath*.55);
  if (abs(w.x)<53. && w.y<26.) {
    paint = candle(paint,w,fire);
  }
  paint += vec3(1.,.58,.075)*impact*exp(-dist*.125)*1.75;
  COLOR = vec4(paint,1.) * tint;
}
