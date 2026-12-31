shader_type canvas_item;
render_mode unshaded;

#include "res://Sts2DynamicCards/bad_luck/hand.gdshaderinc"

uniform vec4 motion;
varying vec4 tint;

void vertex() { tint = COLOR; }

void fragment() {
  // Hand rect covers exact integer sub-rect (95..250) x (42..190) of the 250x190 portrait.
  vec2 full_uv = mix(vec2(95.0 / 250.0, 42.0 / 190.0), vec2(1.0), UV);
  // A rotation at the wrist leads the continuation of the existing recoil.
  // This plane sits outside the texture from which falling panes are cut.
  float lift = smoothstep(.073,.424,motion.z);
  float swing = .14*sin(PI*lift);
  vec2 p = full_uv*vec2(1000.,760.) - lift*lift*vec2(524.,282.);
  vec2 wrist = vec2(898.,565.);
  p = wrist + mat2(vec2(cos(swing),sin(swing)),vec2(-sin(swing),cos(swing)))*(p-wrist);
  vec4 ink = sample_hand(p/vec2(1000.,760.),motion);
  vec2 at = full_uv*vec2(250.,190.)-vec2(125.,168.);
  float edge = min(124.-at.x,19.-at.y);
  float plaque = max(at.x-30.,1.-at.y);
  ink.a *= smoothstep(.0,.57,min(edge,plaque));
  COLOR = ink*tint;
}
