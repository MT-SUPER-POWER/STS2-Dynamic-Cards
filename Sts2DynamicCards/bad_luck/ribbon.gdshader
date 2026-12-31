shader_type canvas_item;
render_mode unshaded;
uniform vec2 look;
varying vec2 at;

void vertex() {
  at = VERTEX/vec2(327.,83.);
}

void fragment() {
  vec4 raw = texture(TEXTURE, UV);
  float shade = max(raw.g,max(raw.r,raw.b));
  vec3 dusk = vec3(.067,.071,.175);
  vec3 lavender = vec3(.465,.407,.654);
  vec3 c = mix(dusk,lavender,smoothstep(.12,1.,shade));
  float width = abs(at.x-.5);
  float sweep = abs(at.x-.53 + at.y*.12 - look.x*.34);
  float glint = 1.-smoothstep(.0,.162,sweep);
  c *= .71+width*.73;
  c += vec3(.62,.86,1.)*(.32*glint+.22*smoothstep(.29,.46,width))*shade;
  c += vec3(.49,.65,.92)*smoothstep(.917,1.,min(raw.r,raw.b));
  float seam = texture(TEXTURE, UV+vec2(0.,3.)*TEXTURE_PIXEL_SIZE).a;
  c += vec3(.58,.68,.86)*(1.-seam)*(.48+.5*glint);
  COLOR = vec4(c,raw.a);
}
