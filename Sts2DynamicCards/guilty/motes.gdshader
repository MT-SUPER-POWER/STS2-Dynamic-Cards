shader_type canvas_item;
render_mode unshaded, blend_add;

#include "res://Sts2DynamicCards/guilty/edge.gdshaderinc"
uniform float cycle;
uniform float strength;
uniform float seconds;
varying float intensity;
varying float glint;
varying vec2 local;

float noise1(float id) {
  float p = fract(id*.1031);
  p *= p+33.33;
  return fract(p*(p+p));
}

void vertex() {
  float i = float(INSTANCE_ID);
  float u = noise1(i+1.4);
  float v = noise1(i+9.3);
  float w = noise1(i+18.1);
  vec2 p;
  float life;
  float angle = 0.;
  float size = .48 + .72*w;
  glint = step(.82,w);
  if (i < 40.) {
    // Idle motes rise through the shaft and along the last wrist.
    life = fract(cycle*(2.+floor(3.*w))+v);
    p = vec2((u-.5)*115.-36.*life,-54.-220.*life);
    if (i < 13.) p = vec2(-156.+(u-.5)*63.,170.-life*126.);
    p.x += 5.*sin(life*5.+i*3.);
    intensity = strength*(1.-smoothstep(.22,.73,seconds));
  } else {
    // Flecks lift from the same wavefront as the lettering. A smaller
    // second flight follows the departing gold fingertips.
    float x = (u-.5)*290.;
    float y = (v-.5)*408.;
    float slope = 34.*sin(.017*x+.6)+.0017*x*x;
    float start = .50+.40*(276.-y-slope)/628.;
    float scatter = noise1(i+41.2);
    if (i < 71.) {
      x = -154.+49.*(u-.5)-9.*v;
      y = 145.-124.*v;
      start = .055+.41*(.52*v+.48*scatter);
    } else if (i > 210.) {
      start = .79+.52*scatter;
      float drift = smoothstep(.77,1.69,start);
      x = x*.21-33.*drift;
      y = -82.-79.*v-94.*drift;
    }
    life = clamp((seconds-start)/(.54+.56*w),0.,1.);
    float lift = life*(.43+.57*life);
    p = vec2(x,y) - vec2(23.+.4*x,62.+128.*w)*lift;
    p.x += (21.*sin(5.*life+14.*u)-17.*cos(i))*life;
    p.y -= 16.*w*life;
    angle = (u-.5)*2. + life*(v-.5)*7.;
    size *= (1.1+.7*v)*(1.-.36*life);
    intensity = .64+.36*scatter;
  }
  intensity *= smoothstep(0.,.11,life)*(1.-smoothstep(.46,1.,life));
  intensity *= (.69+.31*cos(life*TAU*2.+i));
  vec2 quad = VERTEX*size*6.5;
  if (i >= 40. && glint < .5) quad *= vec2(.73,1.76);
  local = p + mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle))) * quad;
  VERTEX = local;
}

void fragment() {
  vec2 q = abs(UV-.5)*13.;
  float d = length(q);
  float spark = 1.-smoothstep(.52,1.52,d);
  spark += glint*(exp(-q.x*3.1-q.y*.47)+exp(-q.y*3.1-q.x*.47));
  float halo = exp(-d*.68)*(1.-smoothstep(4.,6.5,d));
  vec3 color = vec3(1.,.89,.58)*spark + vec3(.82,.41,.11)*halo;
  COLOR = vec4(color,intensity*room(local,bezel(local)));
}
