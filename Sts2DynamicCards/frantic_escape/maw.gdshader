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
uniform float collapse;
uniform float phase;
uniform float strength;
varying vec2 face;

void vertex() {
  face = VERTEX;
  // Preserve the irregular outline in mouth 1. Perspective shifts the
  // recessed throat slightly downwards as the nearer lip rises.
  float depth = UV.x;
  vec2 position = face*size;
  position.y -= depth*size.y*(.60-.40*snap);
  position.y += (1.-face.x*face.x)*size.y*(.08+.21*snap);
  position.y += face.x*size.y*.044*sin(phase*2.1);
  position.x += depth*size.x*.10*sin(phase*2.8);
  VERTEX = centre+position;
}

vec4 over(vec4 base, vec4 ink) {
  return vec4(ink.rgb,1.)*ink.a + base*(1.-ink.a);
}

void fragment() {
  float r = length(face);
  float pulse = sin(phase*3.1);
  vec4 paint = vec4(.109,.018,.045,1.)*(1.-smoothstep(.80,.92,r));
  vec4 lining = texture(fold, face*.54+.5);
  lining.rgb *= vec3(.82,.64,.55)*(.78+.22*smoothstep(.39,.82,r));
  paint = over(paint,lining);
  // The atlas recess is off centre. Seat it behind the near lip and
  // soften its boundary so that it reads as a hollow rather than a spot.
  vec2 deep = (face+vec2(.18+.018*pulse,-.023))/vec2(1.65+.04*pulse,1.32)+.5;
  vec4 inside = texture(throat, deep);
  inside.rgb *= vec3(.62,.49,.46);
  inside.a *= 1.-smoothstep(.56,.69,r);
  paint = over(paint,inside);
  float recess = length((face-vec2(-.026+.015*pulse,.03))*vec2(.95,1.23));
  paint.rgb = mix(vec3(.092,.012,.049),paint.rgb,.33+.67*smoothstep(.27,.55,recess));
  // The two poses are separate drawings in the original Spine atlas.
  // Slide the seven teeth in, then seat the rounded biting surfaces.
  vec4 open_teeth = texture(teeth, face/(1.75-.45*snap+.027*pulse)+.5);
  float reveal = smoothstep(.14,.57,r+.31*snap);
  open_teeth.rgb *= vec3(.91,.74,.60)*(.82+.11*face.y);
  open_teeth.a *= reveal*(.64+.36*smoothstep(.02,.38,snap))*(1.-smoothstep(.56,.90,snap));
  paint = over(paint,open_teeth);
  vec4 bite = texture(shut,face*.609+.5);
  // Start at the roots, then close the last gap at the centre.
  float seated = smoothstep(.36,.74,snap+.35*(r-.55));
  bite.a *= seated*(.97-.16*snap);
  bite.rgb *= vec3(.89,.75,.63)*(.89-.16*r+.06*face.y);
  bite.rgb *= .46+.54*smoothstep(.01,.44,abs(face.y+.04));
  paint = over(paint,bite);
  vec4 lip = texture(rim,vec2(-face.y,face.x)*.5+.5);
  lip.rgb *= vec3(.92,.78,.67)*(.92-.13*face.y);
  paint = over(paint,lip);
  float bank = face.y+.10*sin(face.x*7.+phase*1.3)+.044*sin(face.x*19.-phase);
  float buried = smoothstep(.47,.95,bank);
  paint.rgb = mix(paint.rgb,vec3(.61,.39,.18)*paint.a,buried*.54);
  paint *= 1.-smoothstep(.78,1.02,bank)*.88;
  // The two sand banks fold in over the teeth after contact.
  float soil = abs(bank) + .26*abs(face.x) + 1.64*collapse;
  paint *= 1.-smoothstep(.86,1.29,soil)*snap;
  COLOR = paint*vec4(COLOR.rgb,1.)*(COLOR.a*strength);
}
