shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://preview/frantic_escape/sandfront.gdshaderinc"

void vertex() {
  VERTEX = card_at((UV-.5)*bounds,age);
}

void fragment() {
  vec2 p=(UV-.5)*bounds;
  vec4 ink=texture(TEXTURE,UV);
  vec3 original=ink.rgb/max(.002,ink.a);
  float metal=tread(p,original);
  float grit=hash21(floor(p*1.46));
  float d=loose_at(p,metal)-age+.043*(grit-.5);
  float dust=1.-smoothstep(.006,.063,d);
  float edge=1.-smoothstep(.0,.035,abs(d));
  float alpha=ink.a*smoothstep(-.012,.012,d);
  vec3 sand=mineral(.12+.72*grit+.13*noise(p*.19));
  vec3 col=mix(original,sand,dust);
  col+=vec3(.22,.18,.079)*edge;
  col+=vec3(.22,.10,.00)*metal*smoothstep(.32,.49,age);
  COLOR=vec4(col*alpha,alpha);
}
