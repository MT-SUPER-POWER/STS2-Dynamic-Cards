shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/wound/cut.gdshaderinc"

#include "res://Sts2DynamicCards/wound/ink.gdshaderinc"
instance uniform vec4 lift; // slide, lift, clockwise angle of inverse transform, pull
const vec2 HINGE = vec2(-116., -146.55);
varying vec4 tint;
varying vec2 point;
varying flat mat2 unroll;
varying flat vec2 offset;

void vertex() {
  tint = COLOR;
  point = VERTEX;
  float cs = cos(lift.z), sn = sin(lift.z);
  unroll = mat2(vec2(cs,sn), vec2(-sn,cs));
  offset = vec2(lift.x, .578 * lift.x - lift.y);
}

float edge_at(vec2 p) {
  // Nick the two rails, but keep the oblique stroke through the painting.
  float r = abs(p.x);
  float tooth = max(0., 1.-abs(r-129.)*.13) - .71*max(0.,1.-abs(r-144.)*.24);
  return distance_to_cut(p) + 3.5*(1.-smoothstep(31.,88.,r)) + tooth * (1.4 + 2.2*pulse.x);
}

// The largest pool clings to both lips. A shallow scallop on each face
// and a fine, off-centre neck keep the negative space asymmetrical.
vec4 bridge(vec2 p, vec2 top, float v, float gap, float heat, float aa) {
  float time = motion.x + contact.w;
  float x = mix(p.x,top.x,v);
  float left = 1.-v;
  float drag = 4.*v*left*(.7*sin(time*3.)+motion.z*.32);
  float root = x+18.-drag-7.*v;
  float size = 3.6 - 1.7 * lift.w + 31.*pow(left,4.) + 13.*pow(v,3.);
  float middle = abs(root)-size;
  float droop = 3.7*pow(left,6.) + 11.*pow(v,5.) + .65;
  float strand = abs(x+87.+drag*1.3+12.*v) - droop;
  strand = max(strand, (smoothstep(10.,21.,gap)*.51 - abs(v-.55))*gap);
  // The far side tears first, leaving a single heavy bead on the top face.
  float ripple = sin(time*2.6+x*.22) + .47*sin(x*.64);
  float scallop = min(left,v)*gap - 1.15 - .63*ripple;
  float d = fuse(min(strand,middle),scallop,1.5);
  float edge = abs(d+.89);
  float glint = 1.-smoothstep(.0,.44+aa,edge);
  float lit = .5+.5*sin(x*.28+v*4.1-time*2.6);
  vec3 colour = lacquer(.22+.21*lit+.46*exp(-edge*.38), glint*lit, heat);
  vec4 liquid = vec4(colour, 1.-smoothstep(-aa,aa,d));
  if (abs(top.x-69.) < 22. && gap>6.) {
    float hang = .56+.24*sin(time*2.52);
    vec2 local = vec2(top.x-69.,gap*(1.-v));
    float r = clamp(gap*.18,.0,5.);
    vec4 drop = pendant(local,r,hang*gap,.0,motion.z*.26+sin(time*2.7)*1.6,heat,aa);
    liquid = over(liquid, drop);
  }
  liquid.a *= 1.-smoothstep(141.,148.,abs(x));
  return liquid;
}

void fragment() {
  vec2 p = point;
  vec2 top = HINGE + unroll * (p - HINGE - offset);
  float below = edge_at(p);
  float above = edge_at(top);
  float gap = max(.0,above - below);
  float v = clamp(-below / max(.01,gap),0.,1.);
  float aa = clamp(fwidth(below)*.47,.3,1.55);
  vec2 q = above < -below ? top : p;
  vec2 uv = q / vec2(384.,512.) + .5;
  vec4 paint = textureLod(TEXTURE,clamp(uv,.001,.999),0.);
  paint.a *= float(max(abs(uv.x-.5),abs(uv.y-.5)) < .5);
  if (paint.a > .001) { paint.rgb /= paint.a; }

  float energy = 1. - smoothstep(.62,1.,pulse.w);
  float heat = impact() + .42*pulse.y + .72*shock(p.x);
  float width = min(1., gap*.34) * energy;
  float lower = smoothstep(-aa,aa,below);
  float upper = 1. - smoothstep(-aa,aa,above);
  float face = min(1.,lower + upper);
  // Cut through the live title ribbon and the coloured bevel, including
  // their shadows. Keep native alpha outside the two pieces.
  paint.a *= face;
  float r = min(abs(above),abs(below));
  if (width > .0 && r < 19. && abs(q.x) < 166.) {
    float bevel = smoothstep(88.,123.,abs(q.x));
    float rim = 1. - smoothstep(.0, 2.6+bevel*1.6+aa, r);
    float light = pow(.5+.5*sin(q.x*.19+motion.x*1.8),3.);
    vec3 colour = mix(INK, WINE, .33*light+.24*heat);
    colour += RED * exp(-r*.32) * (.75 + .21 * heat);
    colour += GOLD * (1.-smoothstep(.0,.58+aa,abs(r-.85))) * (.38+.52*light+.32*heat);
    paint.rgb = mix(paint.rgb,colour,rim*width);
    paint.rgb += RED * exp(-r*.28) * width * (.21 + .29*heat);
  }
  if (width > .0 && below < .0 && above > .0 && abs(p.x) < 172.) {
    float wall = min(above, -below);
    float x = mix(p.x,top.x,v);
    float limit = 1. - smoothstep(143.,148.,abs(x));
    float thickness = (1.4 + .64 * sin(x*.26) + .65*sin(x*.59)) * limit;
    float recess = (1.-smoothstep(thickness,thickness+aa,wall)) * limit;
    vec3 side = mix(WINE, INK, smoothstep(0.,max(.1,thickness),wall));
    vec4 wet = bridge(p,top,v,gap,heat,aa);
    vec4 join = over(vec4(side,recess),wet);
    join.a *= width;
    paint = over(paint,join);
  }
  COLOR = paint * tint;
}
