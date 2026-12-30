shader_type canvas_item;
render_mode unshaded;

// At hand size the viewport ends inside the window. Let departing shards
// disappear gradually before the offscreen render target would clip them.
void fragment() {
  vec2 span = abs(UV-.5)*2.;
  COLOR.a *= 1.-smoothstep(.77,.99,max(span.x,span.y));
}
