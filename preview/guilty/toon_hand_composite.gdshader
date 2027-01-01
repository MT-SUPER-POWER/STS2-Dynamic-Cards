shader_type canvas_item;
render_mode unshaded;

#include "res://preview/guilty/vapour.gdshaderinc"
#include "res://preview/guilty/edge.gdshaderinc"
#include "res://preview/guilty/grip_fog.gdshaderinc"

uniform float freedom;
uniform vec4 opacity;
uniform vec2 cuffs;
uniform float cycle;
uniform vec4 pads[16];
uniform bool illustrated;

// A hand resolves from the fingertips back. Let the wind pass through the
// broad wrist, but preserve flat, readable cuts on the loaded knuckles.
vec4 ink(vec4 hand, vec2 p, vec4 root, vec2 wake, float dawn, bool lower) {
  float along = dot(p-root.xy,root.zw);
  float air = wandering ? wake.x : 1.;
  vec2 flow = p/vec2(168.,233.) + vec2(.08*sin(TAU*cycle),cycle);
  float eddy = cloud_at(flow);
  float edge = 22.*eddy + 13.*cloud_at(2.*flow+.33*eddy);
  float mist = along + edge - mix(52.,lower ? 12. : 8.,air);
  float tips = smoothstep(11.,41.,along);
  float fade = smoothstep(-14.,26.,mist)*mix(.19,1.,smoothstep(.0,.72,air));
  vec3 col = mix(vec3(.33,.17,.52),hand.rgb,mix(.46,1.,smoothstep(-8.,26.,mist)));
  vec3 warm = col*vec3(1.09,1.04,.86)+vec3(.084,.086,.022)*tips;
  hand.rgb = mix(col,warm,dawn*.9);
  hand.a *= fade*(.53+.20*tips+.07*wake.y)*(lower ? .83 : 1.);
  return hand;
}

// The vapour drifts in card space. A moving grip passes through this mask
// without carrying an extra streak or a copy of its silhouette along.
vec4 surface(vec4 hand, vec2 p, vec4 root, vec2 wake, float dawn) {
  float along = dot(p-root.xy,root.zw);
  vec2 wind = p/vec2(218.,292.) + vec2(.04*sin(cycle*TAU),cycle);
  float billow = cloud_at(wind);
  float curl = cloud_at(wind*2.+billow*.18);
  float h = emergence(p,root,wake)+31.*billow+12.*curl;
  float above = smoothstep(-19.,21.,h);
  float tips = smoothstep(7.,56.,along);
  float air = smoothstep(.05,.68,wake.x);
  float glimmer = smoothstep(-.21,.28,billow+.36*curl);
  vec3 veil = mix(vec3(.53,.39,.77),vec3(.89,.67,.65),dawn);
  hand.rgb = mix(veil,hand.rgb,.38+.49*above);
  float light = .19+.24*tips+.14*glimmer+.09*wake.y;
  hand.a *= mix(.05,light,above)*(.22+.78*air);
  return hand;
}

void fragment() {
  vec2 p = UV*field.zw+field.xy;
  float d = bezel(p);
  float dawn = smoothstep(.23,1.,freedom);
  int i = grip_at(p);
  vec4 root = roots[i];
  vec2 wake = wakes[i];
  vec4 fg = texture(TEXTURE, UV);
  if (opacity[i] <= .001 || (wandering && length(p-root.xy)>95.)) discard;
  if (illustrated) {
    vec2 dx = vec2(.91/field.z,0.);
    vec2 dy = vec2(0.,.91/field.w);
    float outline = max(max(texture(TEXTURE,UV+dx).a,texture(TEXTURE,UV-dx).a),
                        max(texture(TEXTURE,UV+dy).a,texture(TEXTURE,UV-dy).a));
    float border = outline*(1.-fg.a);
    float glint = smoothstep(.12,.91,texture(TEXTURE,UV+dx+dy).a);
    vec3 rim = mix(vec3(.31,.20,.33),vec3(1.,.84,.53),glint);
    fg.rgb += mix(vec3(.083,.035,.144),rim,dawn)*border;
    fg.a += border;
  }
  // As in Wither, a hovering nail casts a separated shadow. Its own
  // shadow closes up as the pad lands, even if its neighbour lifts.
  float touch = 0.;
  float press = 0.;
  float groove = 0.;
  for (int digit=0;digit<4;digit++) {
    vec4 pad = pads[i*4+digit];
    vec2 q = p-pad.xy;
    float near = 1.-smoothstep(2.,10.,length(q));
    touch = max(touch,near*pad.z);
    press = max(press,near*pad.w);
    q.x += .24*q.y;
    float mark = (1.-smoothstep(.0,1.25,abs(q.x)))*(1.-smoothstep(2.,6.,abs(q.y+2.)));
    groove = max(groove,mark*pad.w);
  }
  vec2 offset = mix(vec2(-sign(p.x)*2.5,4.7),vec2(.3,1.),touch);
  float sh = texture(TEXTURE,UV-offset/field.zw).a;
  float inside = 1.-smoothstep(-3.,2.,d);
  float shadow = sh*inside*mix(.42,.16,dawn);
  if (wandering) shadow *= wake.x*(.30+.62*touch);
  float alpha = fg.a + shadow*(1.-fg.a);
  vec3 rgb = fg.rgb + vec3(.047,.02,.086)*shadow*(1.-fg.a);
  vec4 hand = vec4(rgb/max(.001,alpha),alpha);
  if (alpha < .004) discard;
  if (illustrated) hand = ink(hand,p,root,wake,dawn,i>=2);
  else if (wandering) hand = surface(hand,p,root,wake,dawn);
  hand.rgb += vec3(.14,.11,.16)*press + vec3(.30,.24,.31)*groove*inside;
  vec2 pair = p.x < 0. ? opacity.xz : opacity.yw;
  float weight = mix(pair.x,pair.y,smoothstep(126.,152.,p.y));
  float fade = room(p,d)*(1.-smoothstep(225.,254.,p.y));
  float cuff = p.x < 0. ? cuffs.x : cuffs.y;
  fade *= mix(1.-smoothstep(cuff+21.,cuff+49.,p.y),1.,smoothstep(132.,155.,p.y));
  if (wandering) {
    fade *= 1.-smoothstep(202.,219.,abs(p.x));
    float rules = smoothstep(28.,50.,p.y)*(1.-smoothstep(145.,159.,p.y));
    fade *= 1.-rules*(1.-smoothstep(98.,114.,abs(p.x)));
  }
  COLOR = vec4(hand.rgb,hand.a*fade*weight*(1.-.08*dawn));
}
