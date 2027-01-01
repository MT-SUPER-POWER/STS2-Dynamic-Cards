// The same atlas joints drive both the mouth and the grasp on the frame.
vec2 arm_point(vec2 atlas_uv, float tip, vec2 a, vec2 b, float side, float width) {
  // Joint landmarks are in the packed, quarter-turned atlas regions.
  vec2 extent = tip > .5 ? vec2(192.,106.) : vec2(76.,267.);
  vec2 pivot = tip > .5 ? vec2(19.,94.) : vec2(12.,14.);
  vec2 end = tip > .5 ? vec2(185.,6.) : vec2(62.,245.);
  vec2 local = atlas_uv*extent-pivot;
  vec2 bone = end-pivot;
  vec2 ratio = vec2(dot(local,bone),dot(local,vec2(-bone.y,bone.x)))/dot(bone,bone);
  vec2 span = b-a;
  return a+span*ratio.x+vec2(-span.y,span.x)*side*ratio.y*width;
}
