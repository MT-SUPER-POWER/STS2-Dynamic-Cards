#include "res://Sts2DynamicCards/frantic_escape/arm.gdshaderinc"

uniform sampler2D forearm : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D finger : source_color, filter_linear_mipmap, repeat_disable;

// One forearm emerges from behind the card. Its last joint rotates
// over the front bevel, casting a short shadow only at the contact.
vec2 clasp_vertex(vec2 uv, float side, int part, float t, out vec4 color) {
  bool left = side < 0.;
  float hold = left ? grasp.x : grasp.y;
  float fling = left ? grasp.z : grasp.w;
  float catch_s = left ? LEFT_CATCH : RIGHT_CATCH;
  float breath = sin(t*2.57+side*1.3);
  float brace = passing_crest(catch_s);
  float tension = pull.x * (.76 - .24*side*pull.y);
  float curl = smoothstep(.24,.97,hold);
  float slide = grip_slide(side,t);
  float dir = left ? 1. : -1.;
  float y = left ? 42. : -101.;
  vec2 root = vec2(side*135.,y+dir*77.+slide);
  vec2 elbow = vec2(side*(139.+47.*hold+21.*fling+3.*breath-3.*tension),y+slide+14.*fling);
  elbow.x -= pull.y*7.;
  vec2 end = vec2(side*mix(181.,130.-3.*tension,curl),grip_height(side,t));
  end.x += side*fling*23.;
  end.y += fling*dir*26.;
  bool rear = part == 0;
  bool shadow = part == 1;
  float u = rear ? (267.*uv.y-14.)/231. : (192.*uv.x-19.)/166.;
  float bend = sin(PI*clamp(u,0.,1.));
  float width = rear ? 1.48 : (1.53-.78*u);
  vec2 p = arm_point(uv, rear ? 0. : 1., rear ? root : elbow,
                     rear ? elbow : end, side*dir, width);
  // Loop the hidden segment out around the blowing sand. The tip
  // curls the other way across the bevel and straightens as it slips.
  if (rear) {
    p.x += side*bend*(15.+4.*breath+4.*tension);
  } else {
    p += vec2(side*7.,-dir*(15.+4.*tension+3.*brace))*bend*curl;
  }
  if (shadow) p += vec2(-side*1.8,3.);
  color = vec4(1.,1.,1.,smoothstep(.015,.48,hold));
  color.a *= smoothstep(125.,130.,abs(p.x));
  color.rgb *= (rear ? .90 : 1.16) + .18*brace;
  if (shadow) color.a *= .54*curl*(1.-smoothstep(147.,162.,abs(p.x)));
  return p;
}

vec4 clasp_ink(vec2 uv, float part, vec4 ink) {
  vec4 art = part < .5 ? texture(forearm,uv) : texture(finger,uv);
  if (part > .5 && part < 1.5) return vec4(.14,.061,.041,ink.a*art.a);
  return ink*art;
}
