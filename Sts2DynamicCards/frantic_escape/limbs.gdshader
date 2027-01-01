shader_type canvas_item;
render_mode unshaded;

uniform sampler2D forearm : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D finger : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 roots;
uniform vec4 elbows;
uniform vec4 wrists;
uniform bool near_side;
uniform float strength;
uniform float reach;
#include "res://Sts2DynamicCards/frantic_escape/arm.gdshaderinc"
varying vec2 atlas_uv;
varying float tip;

vec2 joint(vec4 pair, float side) {
  return side < 0. ? pair.xy : pair.zw;
}

void vertex() {
  float side = UV.x;
  tip = UV.y;
  atlas_uv = VERTEX;
  vec2 a = joint(tip > .5 ? elbows : roots,side);
  vec2 b = joint(tip > .5 ? wrists : elbows,side);
  float width = near_side ? 1.31 : 1.08;
  VERTEX = arm_point(atlas_uv,tip,a,b,side,width);
}

void fragment() {
  vec4 art = tip > .5 ? texture(finger,atlas_uv) : texture(forearm,atlas_uv);
  if (!near_side) art.rgb *= .81;
  art.a *= strength*smoothstep(.02,.46,reach);
  COLOR *= art;
}
