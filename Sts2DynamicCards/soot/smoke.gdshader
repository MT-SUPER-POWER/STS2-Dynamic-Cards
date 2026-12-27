shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/soot/powder.gdshaderinc"
#include "res://Sts2DynamicCards/soot/scorch.gdshaderinc"

uniform bool frame_only;
uniform bool burning;

void fragment() {
  vec2 p = (UV-.5)*vec2(416.,544.);
  vec2 v = abs(p) - vec2(123.,182.);
  float d = length(max(v,vec2(0.))) + min(max(v.x,v.y),0.) - 22.;
  if (d < -30. || d > 56.) discard;
  float grit = grain(p);
  // Firm charcoal on the bevel, lighter, loosely packed powder on top.
  // Leave part of the metal exposed, especially around the text panel.
  float n = banks(p+vec2(54.,177.));
  float fleck = banks(p*2.9);
  float upper = 1.-smoothstep(-85.,93.,p.y);
  float corner = smoothstep(80.,145.,abs(p.x))*smoothstep(95.,201.,abs(p.y));
  float crust = d+6.+(fleck-.5)*5.;
  float width = 5.+3.*upper+6.*corner+17.*(n-.45)-air.x*2.7;
  float edge = abs(crust)-width+(grit-.5)*2.4;
  float solid = 1.-smoothstep(-2.1,1.5,edge);
  float dust = (1.-smoothstep(-1.,7.,edge))*(.35+.45*grit);
  float flake = smoothstep(.18,.85,fleck*.65+n*.48-.038*crust);
  float silver = smoothstep(-5.,-.3,edge)*smoothstep(.3,.63,n);
  vec3 coal = charcoal(.045+.57*flake+silver*.29,grit);
  float pulse = .44+.27*sin(p.y*.069+phase*2.6)+.26*sin(p.x*.051-phase*1.7);
  float veins = 1.-smoothstep(.15,1.6,abs(crust+1.7+5.6*(n-.5)));
  float patches = texture(cloud,p*.0046+vec2(.55,.1)).r;
  float hot = smoothstep(.47,.67, n*.28+fleck*.33+pulse*.15+patches*.20+air.x*.058);
  float strength = (.40+.39*air.x+.83*air.y+1.5*air.z)*(.51+.49*upper);
  // A short wave climbs the two blackened shoulders as the card lands.
  float wave_y = p.y+42.+380.*(arrival.x-.12);
  float hit = arrival.y * exp(-abs(wave_y)*.015);
  strength += 1.8*hit;
  coal += vec3(1.,.24,.029)*strength*hot*(1.26*veins+.46*exp(-abs(crust)*.24));
  coal += vec3(.63,.44,.094)*strength*hot*smoothstep(.88,.99,grit)*veins;
  float alpha = max(solid,dust);
  float pocket = exp(-coal_distance(p) * .108);
  coal += vec3(1.,.249,.015)*pocket*(.34+.31*pulse+(1.45+pulse)*air.z);
  coal += vec3(1.,.29,.03)*hit*(.21+.68*veins+2.2*pocket);
  alpha = max(alpha,pocket*.86);
  // Gusts peel away in two rising curls just outside the upper corners.
  // Keep the title and the type plaque clear, including in frame-only mode.
  float wind = .18+.42*air.x+.79*air.y+air.z+.60*arrival.y;
  float high = smoothstep(-17.,-1.,-p.y)*(1.-smoothstep(190.,258.,-p.y));
  if (high>0. && abs(p.x)>109.) {
    float h = (-p.y+18.)/254.;
    float wave = sin(11.*h+phase*2.4+sign(p.x)*1.56);
    float dist = abs(p.x) - 146. - wind*(9.+16.*h+8.*wave);
    vec2 q = vec2(dist*.83,p.y+phase*26.+air.x*34.);
    float smoke = banks(q+vec2(sign(p.x)*86.,9.));
    float veil = 1.-smoothstep(2.,9.+14.*wind,abs(dist+wind*(smoke-.5)*27.));
    veil *= high*smoothstep(.21,.73,smoke)*smoothstep(124.,148.,abs(p.x));
    float mist = veil*(.39+.52*wind);
    vec3 vapour = charcoal(.2+.46*smoke,grit)+vec3(.115,.054,.033)*air.y;
    coal = mix(coal,vapour,mist/(.001+alpha+mist));
    alpha = max(alpha,mist);
  }
  if (frame_only) alpha *= smoothstep(-21.,-14.,d);
  COLOR *= vec4(coal,alpha*(burning ? 1. : 1.-smoothstep(.72,1.,surge)));
}
