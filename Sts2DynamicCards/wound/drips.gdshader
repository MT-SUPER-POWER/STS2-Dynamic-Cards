shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/wound/cut.gdshaderinc"
#include "res://Sts2DynamicCards/wound/ink.gdshaderinc"

varying vec2 local;
varying flat vec4 hang;
varying flat float opacity;

void vertex() {
  vec2 start = INSTANCE_CUSTOM.xy;
  float index = float(INSTANCE_ID);
  float threshold = index < 4. ? .0 : (index < 8. ? .5 : 1.);
  float stage = pulse.x;
  float amount = smoothstep(threshold-.14,threshold,stage);
  float time = motion.x + contact.w*.52;
  float t = fract(time * (.22+.095*fract(index*.628)) + index*.31);
  float ripen = smoothstep(.0,.78,t);
  float loosen = smoothstep(.74,.93,t);
  float cycle = ripen * (1. - loosen);
  float scar = 1. - smoothstep(.0,.56,pulse.w);
  float arrival = smoothstep(.04, .36 + .018*index, motion.y);
  float impact_y = shock(start.x)*4.7 + pulse.y*1.3;
  float size = INSTANCE_CUSTOM.z * (.53 + ripen*.47) * (1.+.16*stage);
  float length_y = INSTANCE_CUSTOM.w * (.23 + .76*cycle);
  float swing = motion.z * (.76 - .32*fract(.37*index)) + sin(time*2.4 + index*2.)*1.6;
  float width = size * 2. + abs(swing) + 2.;
  float fall = max(.0, t - .78) * 17.;
  hang = vec4(max(.01,size*sqrt(scar)),(length_y + impact_y + motion.w*.61)*scar,fall*fall*scar,swing*scar);
  opacity = amount * arrival * scar * smoothstep(.0,.14,t) * (1.-smoothstep(.87,.99,t));
  local = vec2(VERTEX.x * width, UV.y * (INSTANCE_CUSTOM.w + size*7. + 18.));
  // Keep the stem rooted while a bead breaks free; vanish in place.
  VERTEX = start + local * min(1.,opacity*64.);
}

void fragment() {
  float aa = clamp(fwidth(local.x)*.57,.34,1.22);
  vec4 bead = pendant(local,hang.x,hang.y,hang.z,hang.w,impact(),aa);
  COLOR *= vec4(bead.rgb, bead.a * opacity);
}
