shader_type canvas_item;
render_mode unshaded;

uniform bool art_only;
uniform bool frame_only;
uniform float phase;
uniform float lift;
uniform vec2 arrival = vec2(1.,0.);
uniform vec3 ages; // lift-off, release, exhaust

varying float ember;
varying float seed;

void vertex() {
  float i = float(INSTANCE_ID);
  vec3 rnd = fract(vec3(i+.76)*vec3(.1831,.2345,.3281));
  rnd += dot(rnd,rnd.yzx+19.19);
  rnd = fract((rnd.xxy+rnd.yzz)*rnd.zyx);
  float a = rnd.x;
  float b = rnd.y;
  float c = rnd.z;
  float side = mod(i,2.)<1. ? -1. : 1.;
  float t = 0.;
  vec2 p;
  float r;
  float hot;
  float alpha = 1.;
  if (ages.z > 0.) {
    // Exhaust is faster and originates right at the wick.
    t = ages.z / (.36+.35*b);
    float travel = 1.-pow(max(0.,1.-t),2.6);
    p = vec2(-14.5,-86.)+vec2(cos(i*2.4),sin(i*2.4))*(23.+travel*(70.+115.*a));
    p.y -= t*61.;
    if (frame_only) p = vec2(side*(141.+travel*54.),-140.+325.*c-t*91.);
    r = 1.9+3.9*c;
    hot = step(.4,a)*(1.-.75*t);
    alpha = 1.-smoothstep(.24,1.,t);
  } else if (i<12.) {
    // Occasional cool motes already adrift in the idle smoke.
    t = fract(phase*(.24+.25*b)+a);
    p = vec2(side*(51.+53.*c+sin(i+t*6.)*11.),6.-165.*t);
    if (frame_only) p.x = side*(146.+sin(i+t*5.)*10.);
    r = .9+1.47*b;
    hot = step(.72,c)*(.55+.45*lift);
    alpha = .78*sin(3.14159*t);
    // Fine, intermittent sparks follow the flame. No detached flames
    // over the artwork when only the frame is enabled.
    if (!frame_only && i<3.) {
      float u = fract(phase*.69+i/3.)*1.52;
      p = vec2(-14.5+sin(i*9.+u*4.)*u*18.,-102.-u*59.);
      r = 1.05+.92*b;
      hot = 1.;
      alpha = lift * smoothstep(0.,.3,u)*(1.-smoothstep(.56,1.,u));
    }
  } else if (arrival.x<1.) {
    // A low arc of powder from the ledge and smaller chips that fly past
    // the nameplate. Let the heavy ones fall back before the last sparks.
    bool shoulder = frame_only || (!art_only && i>=29.);
    t = clamp((arrival.x-.205-.14*b)/(.38+.27*c),0.,1.);
    float push = 1.-pow(1.-t,2.4);
    if (shoulder) {
      p = vec2(130.+(a-.5)*27.+(24.+19.*b)*push,
        -108.-62.*c-push*(91.+69.*a)+t*t*74.);
    } else {
      p = vec2(45.+52.*a+(12.+26.*c)*push,
        -7.-32.*a-push*(55.+36.*b)+t*t*81.);
    }
    p.x = side*p.x + 7.*sin(i+6.*t)*t;
    r = 1.55+2.4*c;
    hot = step(.59,b)*(1.-smoothstep(.27,.78,t));
    alpha = smoothstep(0.,.08,t)*(1.-smoothstep(.37,1.,t));
  } else if (ages.y < ages.x) {
    // Heavy flakes land first. Each one rolls in the cooling downdraft.
    t = clamp((ages.y-.22*a)/(.57+.56*c),0.,1.);
    p = vec2(39.+74.*b+sin(i+t*7.)*16.,-132.-48.*a+(138.+31.*a)*t*t);
    if (frame_only) p.x = 145.+11.*sin(i+t*6.);
    p.x *= side;
    r = .94+2.6*c;
    hot = 0.;
    alpha = .83*smoothstep(0.,.28,t)*(1.-smoothstep(.69,1.,t));
  } else {
    // Pressure rolls flakes from the sill around the outer smoke curls.
    t = clamp((ages.x-.055-.19*c-.09*b)/(.43+.47*b+.12*a),0.,1.);
    float arc = 1.-(1.-t)*(1.-t);
    p = vec2(28.+79.*a+arc*(36.+42.*c)+sin(t*6.+i)*t*33.,
      4.-a*a*32.-(93.+127.*fract(i*.618))*arc+sin(i+6.*t)*19.*arc);
    if (frame_only) p.x = 140.+arc*(14.+17.*c)+sin(t*5.+i)*t*13.;
    p.x *= side;
    r = 1.3+3.6*c;
    hot = step(.81,a)*(1.-.62*t);
    alpha = smoothstep(.0,.096,t)*(1.-smoothstep(.42,1.,t));
  }
  // Keep the original caption readable when flecks escape the artwork.
  if (!art_only) alpha *= 1.-(1.-smoothstep(38.,89.,abs(p.x)))*(1.-smoothstep(15.,33.,abs(p.y+174.)));
  vec2 edge = abs(p+vec2(0.,73.))-vec2(118.,87.);
  if (art_only) alpha *= 1.-smoothstep(-12.,-5.,max(edge.x,edge.y));
  if (frame_only) alpha *= smoothstep(6.,13.,max(edge.x,edge.y));
  float angle = i*1.34 + side*t*(4.+6.*a);
  vec2 unit = vec2(cos(angle),sin(angle));
  vec2 shape = vec2(.32+.61*abs(cos(i+t*9.)),1.);
  VERTEX = p + mat2(unit,vec2(-unit.y,unit.x))*VERTEX*shape*r*step(.004,alpha);
  ember = hot;
  seed = a;
  COLOR.a *= alpha;
}
void fragment() {
  vec2 p = UV*2.-1.;
  float shape = max(abs(p.x-.23*p.y)+.67*abs(p.y),abs(p.y)+.08*p.x);
  if (shape>1.) discard;
  vec3 cool = mix(vec3(.088,.062,.115),vec3(.59,.54,.57),.43*seed+.57*step(p.y-.38*p.x,-.06));
  vec3 lit = mix(vec3(.99,.205,.034),vec3(1.,.862,.385),1.-smoothstep(.12,.8,shape));
  COLOR.rgb *= mix(cool,lit,ember);
}
