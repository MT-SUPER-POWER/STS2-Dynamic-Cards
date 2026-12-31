shader_type canvas_item;
render_mode unshaded;
#include "res://preview/wound/stitches.gdshaderinc"

uniform sampler2D grain : repeat_enable, filter_linear;
varying flat vec4 type;
varying vec2 local;
varying float twist;

void vertex() {
  type = CUSTOM0;
  float id = type.x;
  float side = sign(VERTEX.x);
  float loose = type.z;
  float u = UV.x;
  float v = UV.y;
  float clock = motion.x;
  float force = side<.0 ? pressure.x : pressure.z;
  float tension = force*.68 + pressure.y*.29 + .46*motion.y;
  float phase = 2.67*clock-3.8*u+id*1.65;
  float wave = sin(phase) + .47*sin(phase*1.59-3.1*u);
  float slack = side < .0 ? parted.x : parted.z;
  float follow = u*u*loose;
  float pivot = side < .0 ? -74. : 24.;
  float turn = sin(u*5.2-1.2+1.27*id) + .34*sin(phase);
  twist = turn*loose;
  VERTEX.x += side * ((.63-tension)*2.55 + .63*sin(id+u*4.));
  VERTEX.x += loose * (u*u*5.2*slack*side);
  VERTEX.x += follow * (wave*(3.5+slack*2.) + motion.z*1.61 + v*turn*2.4);
  VERTEX.y += (pivot-VERTEX.y) * (.11*tension-.049*slack)*(1.-loose*.72);
  VERTEX.y += follow*(2.7*wave - 1.45*abs(motion.z) + 4.*slack);
  VERTEX.y += (1.-loose)*.74*sin(7.*u+id*2.71);
  VERTEX += type.w*vec2(1.7,2.6);
  local = VERTEX;
}

void fragment() {
  float id = type.x;
  float tail = type.z;
  float u = UV.x;
  float v = UV.y;
  float wet = motion.w;
  float aa = clamp(length(fwidth(local))*.41,.32,1.18);
  vec2 fiber = vec2(u*mix(47.,88.,tail),v*type.y);
  vec2 atlas = fiber * vec2(.019,.047) + vec2(1.38,.27)*id;
  float fluff = texture(grain,atlas).r;
  float dust = texture(grain,atlas*vec2(3.93,4.14)).r;
  float warp = sin(3.45*fiber.y+2.4*fluff+.83*sin(.19*fiber.x));
  float weft = sin(2.7*fiber.x+.21*fiber.y+dust*1.4);
  float rag = .71*(fluff-.5) + .46*(dust-.5) + .155*warp;
  float fringe = tail * (1.1 + 4.6*fluff + 2.2*warp + 1.2*sin(9.*fiber.y));
  float d = (abs(v)-1.)*type.y + 1.33*rag;
  float end = max(-u*50.,(u-1.)*mix(47.,88.,tail)+fringe);
  d = max(d,end);
  float shade = 1. - smoothstep(-aa,aa,d);
  vec4 color;
  if (type.w > .5) {
    float shadow = (1.-smoothstep(-1.,4.,d)) * .64;
    color = vec4(.045,.008,.04,shadow*(1.-.43*tail));
  } else {
    // Linen is warm on its turned edge, cool inside the fold. Two broken
    // fibres run along each selvedge, picked out by the light from above.
    float turn = sin(u*PI);
    float bright = .58 + .16*turn-.18*v + .22*(fluff-.5)+.082*(dust-.5);
    bright += .075*sin(id*1.47)+.11*hump(u,.52,.73,.93);
    bright -= (1.-tail)*.51*pow(abs(2.*u-1.),2.3);
    bright -= .075*hump(u,.03,.21,.33);
    bright += tail*twist*.23 + .025*warp + .024*weft;
    float diagonal = v + .34*cos(id*3.) + .49*sin(u*2.3+id*.9);
    float crease = exp(-abs(diagonal)*12.)*smoothstep(.28,.87,u);
    bright -= .37*crease;
    bright += .17*exp(-abs(diagonal+.105)*19.);
    float yarn = abs(abs(v)-.77+.021*sin(fiber.x*.62+id));
    bright += .17*(1.-smoothstep(.0,.07,yarn));
    vec3 linen = mix(vec3(.18,.094,.115),vec3(.695,.566,.439),smoothstep(.09,.66,bright));
    linen = mix(linen,vec3(.963,.871,.686),smoothstep(.54,1.04,bright));
    linen += step(1.06,bright)*vec3(.038,.043,.046);
    // A continuous stain wicks across adjacent turns through the weave.
    vec2 stain_p = local - (local.x < .0 ? vec2(-144.,-77.) : vec2(145.,23.));
    float wick = length(stain_p*vec2(1.06,.66)) + 16.*(.48-fluff) + 7.*(.5-dust);
    float spot = length((stain_p-vec2(-12.,22.))*vec2(1.,.7)) + 9.*(dust-.5);
    float spread = 4.2 + 14.9*wet + motion.y*1.26;
    float dye = 1. - smoothstep(1.2,6.,length(stain_p+vec2(6.,14.)) - 2.*wet + 11.*(fluff-.5));
    float speck = smoothstep(.73,.91,dust) * (1.-smoothstep(13.,37.,length(stain_p)));
    float pigment = min(wick-spread,spot-2.4-wet*9.);
    // Saturation starts at the knot, then follows the longer loose end.
    float wick_tail = (u+.15 - .8*wet)*28. + 11.*(.48-fluff) + 5.*(.53-dust);
    if (tail>.5) { pigment = min(pigment,wick_tail+1.8*abs(v)); }
    pigment += 38.*smoothstep(.19,.94,parted.w);
    float border = 1.-smoothstep(-1.,3.3,pigment);
    border = max(border, (.52*dye+.83*speck)*(1.-smoothstep(.23,.86,parted.w)));
    vec3 stain = mix(vec3(.205,.018,.057),vec3(.55,.044,.037),smoothstep(-8.,1.,pigment));
    stain *= .45 + .77*bright + .17*dust;
    linen = mix(linen, stain, border*.92);
    linen += vec3(.13,.114,.092)*(1.-smoothstep(.0,.7+aa,abs(d+1.8)))*step(v,.0)*(1.-border);
    float ink = smoothstep(-1.32-aa,-.26,d);
    linen = mix(linen,vec3(.091,.038,.063),ink*.91);
    color = vec4(linen,shade);
  }
  COLOR *= color;
}
