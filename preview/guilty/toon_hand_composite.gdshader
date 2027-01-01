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
uniform vec4 drag;
uniform bool illustrated;

// A hand resolves from the fingertips back. Let the wind pass through the
// broad wrist, but preserve flat, readable cuts on the loaded knuckles.
vec4 ink(vec4 hand, vec2 p, vec4 root, vec2 wake, float dawn, bool lower, float under) {
  float along = dot(p-root.xy,root.zw);
  float air = wandering ? wake.x : 1.;
  vec2 flow = p/vec2(168.,233.) + vec2(.08*sin(TAU*cycle),cycle);
  float eddy = cloud_at(flow);
  float edge = 22.*eddy + 13.*cloud_at(2.*flow+.33*eddy);
  // A moving, ragged edge eats the cuff before the palm. On the way
  // back only the fingertips clear the dark layer at first.
  float depth = under*(lower ? 49. : 67.);
  float mist = along+edge*(1.+under*.4)-mix(52.,lower ? 12. : 8.,air)-depth;
  float tips = smoothstep(11.,41.,along);
  float fade = smoothstep(-14.,26.,mist)*mix(.19,1.,smoothstep(.0,.72,air));
  vec3 col = mix(vec3(.33,.17,.52),hand.rgb,mix(.46,1.,smoothstep(-8.,26.,mist)));
  vec3 warm = col*vec3(1.09,1.04,.86)+vec3(.084,.086,.022)*tips;
  hand.rgb = mix(col,warm,dawn*.9);
  hand.rgb = mix(hand.rgb,vec3(.14,.065,.24),under*(1.-.74*smoothstep(-9.,16.,mist)));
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
  if (opacity[i] <= .001 || (illustrated && length(p-root.xy)>104.)) discard;
  vec4 fg = texture(TEXTURE, UV);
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
  vec4 hand = vec4(fg.rgb/max(.001,fg.a),fg.a);
  float under = immersion[i];
  if (illustrated) hand = ink(hand,p,root,wake,dawn,i>=2,under);
  else if (wandering) hand = surface(hand,p,root,wake,dawn);

  // Like Wither's grip, each digit has its own landing time. A hovering
  // fingertip throws a soft detached shadow. A planted pad also darkens
  // the paper right under its edge, with a sliver of reflected light.
  float shade = 0.;
  float contact = 0.;
  float strain = 0.;
  float pad_shadow = 0.;
  float impression = 0.;
  vec2 light = i<2 ? vec2(-sign(p.x)*.69,1.) : vec2(.48,1.);
  if (illustrated && d<.5) {
    for (int digit=0;digit<4;digit++) {
      vec4 pad = pads[i*4+digit];
      vec2 q = p-pad.xy;
      float local = 1.-smoothstep(4.,13.,length(q));
      contact = max(contact,local*pad.z);
      strain = max(strain,local*pad.w);
      float spot = length((q-light*1.6)*vec2(.92,1.19));
      pad_shadow = max(pad_shadow,(1.-smoothstep(1.2,6.4,spot))*pad.z*(.49+.24*pad.w));
      // A brief vertical pressure mark trails each slipping pad. Keep
      // it narrow and fade it immediately when the grip holds again.
      if (drag[i]>.001) {
        float u = clamp(-q.y/(8.*drag[i]),0.,1.);
        float width = length(q+vec2(0.,u*8.*drag[i]));
        float mark = 1.-smoothstep(.18,1.65-.64*u,width);
        impression = max(impression,mark*(1.-u)*drag[i]*pad.z);
      }
    }
    float grounded = max(contact,.56*wake.y);
    vec2 cast = light*mix(7.4,3.3,grounded);
    // Soft projection of the real silhouette, independent of the ink alpha.
    vec2 uv = UV-cast/field.zw;
    vec2 radius = mix(2.55,1.08,grounded)/field.zw;
    vec2 x = vec2(radius.x,0.);
    vec2 y = vec2(0.,radius.y);
    float ring = texture(TEXTURE,uv+x).a + texture(TEXTURE,uv-x).a
               + texture(TEXTURE,uv+y).a + texture(TEXTURE,uv-y).a;
    float corners = texture(TEXTURE,uv+x+y).a + texture(TEXTURE,uv+x-y).a
                  + texture(TEXTURE,uv-x+y).a + texture(TEXTURE,uv-x-y).a;
    float blurred = (4.*texture(TEXTURE,uv).a+2.*ring+corners)*.0625;
    float tight = texture(TEXTURE,UV-light*1.75/field.zw).a;
    float ambient = max(tight*contact*.42,pad_shadow);
    float penumbra = blurred*(.45+.18*grounded);
    float plane = 1.-smoothstep(-2.5,.3,d);
    float along = dot(p-cast-root.xy,root.zw);
    float visible_palm = smoothstep(1.,30.,along-mix(6.,0.,wake.x)-under*(i>=2 ? 49. : 67.));
    visible_palm *= 1.-smoothstep(.08,.67,under)*(1.-contact);
    shade = (penumbra + ambient*(1.-penumbra))*plane*wake.x*visible_palm*(1.-.36*dawn);
    hand.rgb += vec3(.095,.073,.13)*strain;
    impression *= plane*(1.-dawn)*(1.-hand.a);
  }
  float shadow = shade*(1.-hand.a);
  float mark = .25*impression;
  float alpha = hand.a+shadow+mark*(1.-hand.a-shadow);
  if (alpha < .004) discard;
  vec3 rgb = mix(hand.rgb*hand.a+vec3(.025,.009,.047)*shadow,vec3(.91,.70,1.),mark)/alpha;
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
  COLOR = vec4(rgb,alpha*fade*weight*(1.-.08*dawn));
}
