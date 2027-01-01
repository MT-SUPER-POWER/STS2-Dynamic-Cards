shader_type canvas_item;
render_mode unshaded, blend_add;

#include "res://Sts2DynamicCards/guilty/edge.gdshaderinc"
uniform float cycle;
uniform float strength;
uniform float release;
uniform vec4 field;

float band(float x, float width, float soft) {
  return 1.-smoothstep(width-soft,width+soft,abs(x));
}

void fragment() {
  vec2 p = field.xy + UV*field.zw;
  float d = bezel(p);
  float space = room(p,d);
  if (space < .001) discard;

  // A broad diagonal shaft flanked by narrow slivers of light. Let the
  // outside rays fall away before they reach the rules text.
  float height = p.y+252.;
  float drift = 5.*sin(cycle*TAU) + 1.6*cos(cycle*TAU*3.);
  float x = p.x+51. - height*.32 - drift;
  float spread = max(2.,21.+.151*height);
  float rays = .112*band(x,spread,1.4) + .054*band(x,spread+11.,1.);
  rays += .081*band(x+spread+13.,3.,.9);
  rays += .085*band(x-spread-21.-.04*height,5.5,1.);
  rays += .026*band(x,spread+7.,29.);
  float air = smoothstep(-298.,-171.,p.y)*(1.-smoothstep(-91.,132.,p.y));
  float title = 1.-smoothstep(24.,40.,abs(p.y+175.));
  float sunlight = rays*air*(1.-.63*title);
  float fingertip = length((p-vec2(-6.,-125.))/vec2(48.,81.));
  sunlight += (.07+.23*release)*exp(-fingertip*fingertip);
  vec3 color = vec3(1.,.81,.52)*sunlight;
  // Warm the actual rounded bevel, including the short curve on either side.
  float crown = 1.-smoothstep(-207.,-167.,p.y);
  float rim = (.58*exp(-abs(d)*.98)+.16*exp(-abs(d)*.13))*crown;
  float sweep = band(p.x-95.*sin(cycle*TAU),23.,25.);
  color += vec3(1.,.59,.22)*rim*(.79+.63*sweep);
  vec2 glow = (p-vec2(-42.,-215.))/vec2(58.,43.);
  color += vec3(1.,.60,.24)*.13*exp(-dot(glow,glow));
  float wrist = length((p-vec2(-153.,84.))/vec2(32.,51.));
  color += vec3(1.,.62,.31)*.085*exp(-wrist*wrist)*strength;
  COLOR = vec4(color,space*strength);
}
