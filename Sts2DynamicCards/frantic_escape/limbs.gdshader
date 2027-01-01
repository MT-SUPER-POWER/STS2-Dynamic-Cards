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
  // Joint landmarks are in the packed, quarter-turned atlas regions.
  vec2 extent = tip > .5 ? vec2(192.,106.) : vec2(76.,267.);
  vec2 pivot = tip > .5 ? vec2(19.,94.) : vec2(12.,14.);
  vec2 end = tip > .5 ? vec2(185.,6.) : vec2(62.,245.);
  vec2 local = atlas_uv*extent-pivot;
  vec2 bone = end-pivot;
  vec2 ratio = vec2(dot(local,bone),dot(local,vec2(-bone.y,bone.x)))/dot(bone,bone);
  vec2 span = b-a;
  float width = near_side ? 1.31 : 1.08;
  VERTEX = a+span*ratio.x+vec2(-span.y,span.x)*side*ratio.y*width;
}

void fragment() {
  vec4 art = tip > .5 ? texture(finger,atlas_uv) : texture(forearm,atlas_uv);
  if (!near_side) art.rgb *= .81;
  art.a *= strength*smoothstep(.02,.46,reach);
  COLOR *= art;
}
