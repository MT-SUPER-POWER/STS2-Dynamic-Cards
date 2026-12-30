shader_type canvas_item;
render_mode unshaded;

uniform sampler2D surface : source_color, filter_linear, repeat_disable;
uniform float side = 1.;
varying vec4 tint;

void vertex() { tint = COLOR; }

void fragment() {
  vec2 p = UV-.5;
  float r = length(p);
  vec2 centre = vec2(125.*side,-74.);
  vec4 sample_ink = texture(surface,(centre+p*80.)/vec2(336.,428.)+.5);
  vec3 field = mix(vec3(.031,.07,.10),sample_ink.rgb,sample_ink.a);
  field *= 1.-.32*smoothstep(.42,.49,r);
  float ring = 1.-smoothstep(.0006,.0035,abs(r-.494));
  vec3 metal = mix(vec3(.18,.34,.38),vec3(.81,.95,.96),.56-p.y);
  COLOR = vec4(mix(field,metal,ring),1.-smoothstep(.495,.50,r))*tint;
}
