shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D rim : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D fold : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D throat : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D teeth : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D shut : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 size;
uniform vec2 centre;
uniform float snap;
uniform float phase;
uniform float strength;
varying vec2 face;

void vertex() {
  face = VERTEX;
  // Preserve the irregular outline in mouth 1. Perspective shifts the
  // recessed throat slightly downwards as the nearer lip rises.
  float depth = UV.x;
  vec2 position = face*size;
  position.y -= depth*size.y*(.67+.19*snap);
  position.x += depth*size.x*.10*sin(phase*2.8);
  VERTEX = centre+position;
}

vec4 over(vec4 base, vec4 ink) {
  return vec4(ink.rgb,1.)*ink.a + base*(1.-ink.a);
}

void fragment() {
  float r = length(face);
  float pulse = sin(phase*3.1);
  vec4 paint = vec4(.105,.018,.039,1.)*(1.-smoothstep(.80,.92,r));
  vec4 lining = texture(fold, face*.54+.5);
  lining.rgb *= vec3(.91,.79,.76);
  paint = over(paint,lining);
  vec2 deep = (face-vec2(.03*pulse,.05))/(1.32+.04*pulse)+.5;
  vec4 inside = texture(throat, deep);
  inside.rgb *= vec3(.69,.49,.48);
  inside.a *= 1.-smoothstep(.59,.71,r);
  paint = over(paint,inside);
  // The two poses are separate drawings in the original Spine atlas.
  // Slide the seven teeth in, then seat the rounded biting surfaces.
  vec4 open_teeth = texture(teeth, face/(1.59-.23*snap+.024*pulse)+.5);
  open_teeth.rgb *= vec3(.93,.81,.69)*(.92+.08*face.y);
  open_teeth.a *= smoothstep(.015,.25,snap)*(1.-smoothstep(.52,.85,snap));
  paint = over(paint,open_teeth);
  vec4 bite = texture(shut,face*.609+.5);
  // Start at the roots, then close the last gap at the centre.
  float seated = smoothstep(.36,.74,snap+.35*(r-.55));
  bite.a *= seated;
  bite.rgb *= vec3(.90,.77,.62)*(.97-.17*r+.10*face.y);
  paint = over(paint,bite);
  vec4 lip = texture(rim,vec2(-face.y,face.x)*.5+.5);
  lip.rgb *= vec3(.94,.84,.76)*(.95+.08*face.y);
  paint = over(paint,lip);
  float buried = smoothstep(.46,1.,face.y+.14*sin(face.x*6.+phase*1.7));
  paint.rgb = mix(paint.rgb,vec3(.76,.54,.32)*paint.a,buried*.66);
  COLOR = paint*vec4(COLOR.rgb,1.)*(COLOR.a*strength);
}
