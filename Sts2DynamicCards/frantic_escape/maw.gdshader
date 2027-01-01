shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

#include "res://Sts2DynamicCards/frantic_escape/bank.gdshaderinc"

uniform sampler2D body_art : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D rim : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D fold : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D throat : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D teeth : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D shut : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 size;
uniform vec2 centre;
uniform float snap;
varying vec2 face;
varying vec2 pit_position;
varying float mantle;

void vertex() {
  face = VERTEX;
  // The Blender profiles meet at the rolled rim. The viewer sees the
  // same radius from a slightly steeper angle as the worm lunges.
  float z = mix(UV.x,UV.y,snap);
  float cos_pitch = sqrt(max(0.,1.-pow(size.y/size.x,2.)));
  vec2 position = face*size;
  position.y -= z*size.x*cos_pitch;
  position.y += face.x*size.y*.044*sin(phase*2.1);
  position.x += z*size.x*(.065*sin(phase*2.8)+.30*snap);
  position.y -= face.x*size.y*.18*snap;
  mantle = max(0., -UV.y);
  pit_position = centre+position;
  VERTEX = pit_position;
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
  bite.a *= seated;
  bite.rgb *= vec3(.92,.80,.65)*(.99-.17*r+.07*face.y);
  paint = over(paint,bite);
  vec4 lip = texture(rim,vec2(-face.y,face.x)*.5+.5);
  lip.rgb *= vec3(.96,.85,.75)*(.96+.08*face.y);
  // Underpaint the edge where the hand-drawn lip turns into the wall.
  paint = mix(paint,vec4(.59,.307,.135,1.),smoothstep(.86,.96,r));
  paint = over(paint,lip);

  // Wrap the original mantle around the visible half of the collar.
  float side = clamp(face.x/(1.-.21*smoothstep(0.,.34,mantle)),-1.,1.);
  vec2 uv = vec2(.53+.42*side,.32+1.21*mantle);
  vec4 body = texture(body_art,uv);
  vec3 hide = mix(vec3(.56,.40,.22),vec3(.29,.41,.49),smoothstep(.12,.82,side));
  vec3 skin = mix(hide,body.rgb,body.a);
  skin *= (.90-.24*side*side)*(1.-.41*smoothstep(.07,.47,mantle));
  vec3 roll = mix(vec3(.59,.32,.13),skin,smoothstep(.00,.080,mantle));
  paint = mix(paint,vec4(roll,1.),smoothstep(.0,.016,mantle));
  paint = mix(paint,vec4(.60,.33,.14,1.),smoothstep(.974,1.,r)*(1.-smoothstep(0.,.018,mantle)));

  // This is a world-space occluder. The sand stays in place while
  // the near lip, the teeth and finally the far lip pass behind it.
  float shore = near_bank(pit_position);
  vec2 cell = floor(pit_position*1.5);
  float grit = fract(52.982*fract(dot(cell,vec2(.06711,.00584))))-.5;
  // A tongue of sand sweeps across the contact edge, with a softer
  // veil of dust ahead of it. Keep the face opaque above that line.
  float wash = smoothstep(.0,.45,collapse);
  float drift = 1.45*sin(pit_position.x*.22+phase*5.)+.47*sin(pit_position.x*.6-phase*11.);
  shore += (drift+grit*3.1)*wash;
  float shadow = 1.-smoothstep(.0,18.,shore);
  paint.rgb = mix(paint.rgb,vec3(.58,.365,.19)*paint.a,.73*shadow);
  float veil = (1.-smoothstep(1.,13.+wash*8.,shore))*wash;
  paint.rgb = mix(paint.rgb,paint.a*vec3(.88,.65,.40),veil*(.67+.26*grit));
  paint *= smoothstep(-2.,6.+5.*wash,shore+grit);
  paint *= 1.-.86*smoothstep(.86,1.01,abs(side))*smoothstep(.054,.19,mantle);
  COLOR = paint*vec4(COLOR.rgb,1.)*(COLOR.a*strength);
}
