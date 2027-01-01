shader_type canvas_item;
render_mode unshaded;

uniform sampler2D source : source_color, filter_linear, repeat_disable;
uniform float phase;
uniform float tension;
uniform float kick;
uniform float push;
uniform float flight;
uniform float dispersion;
uniform float release_age;
uniform vec4 stones[7];
uniform vec4 stride_cue; // heel beat, arrival, lateral pull, wind strength
varying vec4 tint;

#include "res://Sts2DynamicCards/frantic_escape/shale.gdshaderinc"

void vertex() {
  tint = COLOR;
}

float hash(vec2 p) {
  vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
  q += dot(q, q.yzx + 33.33);
  return fract((q.x+q.y)*q.z);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
  return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
    mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}

// Broken, tapered facets stream parallel to the slope. Perspective makes
// the ground run faster and steeper towards the lower edge of the picture.
float stratum(vec2 p, float speed, float size, float time) {
  vec2 cell = vec2((p.x - time * speed) / (size * 11.), p.y / size);
  cell.x += hash(vec2(floor(cell.y),size));
  vec2 uv = fract(cell);
  float seed = hash(floor(cell));
  float band = max(0.,1. - abs(uv.x - .48) * (2.2 + 2.3*seed));
  float width = (.095 + .34 * seed) * band;
  float d = abs(uv.y - .5 - (uv.x - .5) * seed*.46) - width;
  float aa = max(.045,fwidth(cell.y));
  return (1. - smoothstep(-aa,aa,d)) * (seed - .36) * smoothstep(.0,.22,band);
}

vec3 slipstream(vec3 ink, vec2 p) {
  float red = (1.-smoothstep(.026,.058,ink.g)) * smoothstep(.065,.18,ink.r);
  float k = (p.y - 335.) / (p.x + 630.);
  float floor_mask = smoothstep(.026,.067,k);
  float layer = smoothstep(.02,.38,k);
  vec2 floor_uv = vec2(p.x, k * 985.);
  float streak = stratum(floor_uv, 122., 35., phase);
  float grains = stratum(floor_uv, 203., 12., phase + 3.4);
  float close = stratum(floor_uv, 355., 57., phase + 7.);
  float ruts = noise(vec2(p.x*.005 - 1.22*phase, floor_uv.y*.049));
  float slide = streak * (1.-layer) + .46*grains + close * layer;
  slide += .47*(ruts - .51) + .24*smoothstep(.72,.77,ruts);
  vec3 ground = ink + vec3(.232,.029,.007) * slide;
  float breeze = noise(vec2(p.x*.0035 - phase*.14, p.y*.029));
  vec2 shear = vec2(p.x, p.y+p.x*.115+9.*breeze);
  float drift = stratum(shear, 46., 15., phase);
  vec3 sky = ink + vec3(.082,.023,.009) * (drift + 1.5*(breeze-.5));
  return mix(ink,mix(sky,ground,floor_mask),red);
}

// Curl the dust from the two painted contact marks back along the ground.
// Distance from the heel determines its travel, height and dissipation.
vec3 wake(vec3 ink, vec2 p, float time, float span) {
  float x = p.x / span;
  if (x < 0. || x > 1.) return ink;
  float y = p.y + span * (.32 * sin(2.6*x) - .21*x);
  vec2 q = vec2(p.x*.013-time*1.18, y*.033);
  float cloud = noise(q);
  float detail = noise(q * 2.6 + cloud);
  float dust = .64 * cloud + .36 * detail;
  float h = abs(y) / (16. + 80.*x);
  float density = dust - .46*h;
  float amount = smoothstep(.035,.68,density) + .34*smoothstep(.43,.47,density);
  amount *= smoothstep(0.,.14,x) * (1.-smoothstep(.18,1.,x));
  vec3 warm = mix(vec3(.64,.046,.013),vec3(1.,.42,.06),detail*.84);
  // Fine grains briefly catch light above the wake.
  vec2 grid = vec2((p.x - time*138.)/37., y/24.);
  grid.x += hash(vec2(floor(grid.y),12.));
  vec2 cell = floor(grid);
  float seed = hash(cell);
  vec2 at = (fract(grid) - vec2(.22 + .56*seed,.22+.56*hash(cell+1.))) * vec2(37.,24.);
  float speck = 1.-smoothstep(.5,3.2,abs(at.x*.63)+abs(at.y));
  float halo = smoothstep(0.,.13,x)*(1.-smoothstep(.39,1.,x));
  float grit = halo * speck * smoothstep(.21,.85,seed) * (1.-smoothstep(.55,1.45,h));
  vec3 cloud_ink = mix(ink, warm, .54*amount);
  return mix(cloud_ink,vec3(1.,.60,.12),grit*.94);
}

#include "res://Sts2DynamicCards/frantic_escape/stride.gdshaderinc"

vec4 painting(vec2 p, vec2 dx, vec2 dy) {
  vec2 size = vec2(1000., 760.);
  vec2 uv = p / size;
  float end = smoothstep(625., 892., p.x);
  float tie = end * smoothstep(147., 179., p.y) * (1. - smoothstep(244., 264., p.y));
  float wave = sin(phase * 2.6 - p.x * .018) + .4 * sin(phase * 4.8 - p.x * .032);
  uv.y += tie * ((11.+5.*stride_cue.w)*wave + 12.*stride_cue.z + tension * 5. + kick * (9. + 3. * wave)) / size.y;
  // The packed painting has no mipmaps. Filter the footprint of a card
  // pixel when zoomed out, keeping the one-to-one preview unfiltered.
  vec4 ink;
  if (length(dx * size) > 1.5) {
    vec2 a = .375 * dx + .125 * dy;
    vec2 b = .375 * dy - .125 * dx;
    ink = .25 * (textureLod(source, uv-a, 0.) + textureLod(source, uv+a, 0.)
               + textureLod(source, uv-b, 0.) + textureLod(source, uv+b, 0.));
  } else {
    ink = textureLod(source, uv, 0.);
  }
  // Replace only the two groups of painted debris with their local
  // background. Follow the ridge behind the left group across the gap.
  if (p.x > 768. && p.x < 895. && p.y > 267. && p.y < (p.x < 840. ? 312. : 346.)) {
    vec3 clear = textureLod(source, vec2(905.,p.y) / size,0.).rgb;
    vec3 red = textureLod(source, vec2(766.,min(p.y,307.)) / size,0.).rgb;
    ink.rgb = mix(red,clear,smoothstep(766.,905.,p.x));
  }
  if ((p.x > 315. && p.x < 353. && p.y > 422. && p.y < min(459.,456.5-.53*(p.x-331.))) ||
      (p.x > 354. && p.x < 382. && p.y > 413. && p.y < 438.)) {
    ink.rgb = textureLod(source, vec2(315.,p.y - .074*(p.x-315.))/size, 0.).rgb;
  }
  return ink;
}

void fragment() {
  vec2 size = vec2(1000.,760.);
  vec2 p = UV * size;
  vec2 dx = dFdx(UV);
  vec2 dy = dFdy(UV);
  vec4 ink = painting(p,dx,dy);
  float entry = stride_cue.y;
  float gust = smoothstep(.0,.23,entry)*(1.-smoothstep(.46,.95,entry));
  float footfall = stride_cue.x;
  float action = smoothstep(0.,.06,tension+push+flight+footfall+gust);
  if (action > 0. && p.x > 316. && p.y > 35.) {
    vec2 q = clamp(stride(p),vec2(2.),size-vec2(4.));
    vec3 moving = painting(q,dx,dy).rgb;
    float body = runner(q,moving);
    vec3 plate = mix(ink.rgb, slope(p), plate_mask(p));
    ink.rgb = mix(ink.rgb,mix(plate,moving,body),action);
  }
  float soil = (1.-smoothstep(.027,.063,ink.g)) * smoothstep(.03,.16,ink.r);
  ink.rgb = slipstream(ink.rgb,p);
  if (p.y > 351.) {
    vec3 dust = wake(ink.rgb,p - vec2(244.,548.),phase,393.);
    dust = wake(dust,p - vec2(780.,612.),phase+1.84,309.);
    ink.rgb = mix(ink.rgb,dust,soil);
  }
  // Sand thrown up on entry catches the light beneath the heel.
  if (gust > .0) {
    float line = p.y-.24*p.x+20.*sin(p.x*.009+phase*2.);
    float band_y = mix(652.,-180.,entry);
    float flecks = noise(p*vec2(.012,.059)+vec2(-5.,7.)*entry);
    float sheet = 1.-smoothstep(0.,52.+139.*flecks,abs(line-band_y));
    ink.rgb = mix(ink.rgb,vec3(.99,.60,.205),sheet*soil*gust*(.21+.55*flecks));
  }
  if (footfall > 0. && p.x > 628. && p.y > 490.) {
    float wake_y = p.y-605.-(p.x-820.)*.28;
    float scuff = 1.-smoothstep(.0,39.,abs(wake_y));
    scuff *= smoothstep(647.,821.,p.x)*soil;
    ink.rgb = mix(ink.rgb,vec3(1.,.57,.09),scuff*footfall*(.63+.31*stride_cue.w));
  }
  // Let a narrow glint run down the lit tread between gusts.
  float glint = (p.y + .45*p.x) - (608.+mod(phase - 2.5,7.2)*376.);
  float enamel = smoothstep(.48,.68,ink.g-ink.b) * smoothstep(.8,.97,ink.r);
  float sole = smoothstep(723.,761.,p.x) * smoothstep(350.,404.,p.y);
  float gleam = 1.-smoothstep(2.,36.,abs(glint));
  ink.rgb = mix(ink.rgb,vec3(1.,.95,.64),.40*enamel*sole*gleam*max(0.,1.-max(tension,flight)));
  if (action > 0.) ink.rgb = push_off(ink.rgb,p,soil);
  // The tread lights from heel to toe as it strikes, before the sand flies.
  float gold = smoothstep(.22, .55, ink.g - ink.b) * smoothstep(.58, .92, ink.r);
  float band = 1. - smoothstep(0., 131., abs(p.y + .45*p.x - (704. + 339. * smoothstep(.023,.145,release_age))));
  ink.rgb = mix(ink.rgb, vec3(1., .96, .71), gold * sole * (.18*tension + .33*footfall + .91*band*kick));
  float aa = max(.95, length(dx*size)*.73);
  vec3 base = ink.rgb;
  if (release_age > .045 && release_age < .77) {
    for (int i=0;i<6;i++) ink.rgb = chip(ink.rgb,p,stones[i],float(i),aa,false);
    ink.rgb = mix(ink.rgb,base,dispersion);
  } else if (p.y < 485. && p.y > 185.) {
    if (p.x > 263. && p.x < 437.) {
      ink.rgb = chip(ink.rgb,p,stones[0],0.,aa,false);
      ink.rgb = chip(ink.rgb,p,stones[1],1.,aa,false);
    } else if (p.x > 720.) {
      for (int i=2;i<6;i++) ink.rgb = chip(ink.rgb,p,stones[i],float(i),aa,false);
    }
  }
  float cover = max(smoothstep(.12,.54,tension),1.-smoothstep(.46,.75,release_age));
  ink.rgb = mix(ink.rgb,flyby(ink.rgb,p,stones[6]),1.-cover);
  // Warm the painted red ground towards the room's rust and yellow ochre.
  // The blue cloth, dark outlines and gold tread keep their painted values.
  float red = smoothstep(.11,.56,ink.r-max(ink.g,ink.b));
  vec3 clay = vec3(.73*ink.r,.302*ink.r+.77*ink.g,.113*ink.r+.82*ink.b);
  ink.rgb = mix(ink.rgb,clay,red*.64);
  COLOR = ink * tint;
}
