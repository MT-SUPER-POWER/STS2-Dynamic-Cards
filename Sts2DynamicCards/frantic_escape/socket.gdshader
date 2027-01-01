shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D rim : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D fold : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D throat : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D teeth : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 warning; // radius, opening, exposed, time

void vertex() {
  VERTEX *= warning.x;
}

vec4 over(vec4 base, vec4 ink, float alpha) {
  float coverage = ink.a*alpha;
  return vec4(ink.rgb,1.)*coverage + base*(1.-coverage);
}

void fragment() {
  vec2 p = UV*2.-1.;
  float r = length(p);
  float t = warning.w;
  float open = warning.y;
  float danger = warning.z;
  vec4 base = vec4(.078,.027,.082,1.)*(1.-smoothstep(.90,.93,r))*open;
  // A slow eddy winds into the throat. The teeth contract faster than
  // the rim on the last count, without ever rotating the cost glyph.
  float a = .16*sin(2.*t) + .66*(1.-r)*open;
  mat2 turn = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
  vec2 spiral = turn*p;
  base = over(base,texture(fold,p*.535+.5),open);
  vec4 deep = texture(throat,spiral/(1.28+.07*sin(3.*t))+.5);
  deep.rgb *= vec3(.39,.11,.17);
  base = over(base,deep,open*(1.-smoothstep(.56,.68,r)));
  float bite = .94-danger*(.13+.042*pow(.5+.5*sin(t*4.2),3.));
  base = over(base,texture(teeth,p/(2.*bite)+.5),danger*open);
  base = over(base,texture(rim,UV),.48+.52*open);
  COLOR = base*vec4(COLOR.rgb,1.)*COLOR.a;
}
