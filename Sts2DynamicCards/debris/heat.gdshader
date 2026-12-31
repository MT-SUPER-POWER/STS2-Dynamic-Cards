shader_type canvas_item;
render_mode unshaded, blend_add;

// The air lights up just outside the original 300 x 422 rounded frame.
// No fill over the paper, and no pulse travelling around the perimeter.
uniform float heat;
uniform float gust;
uniform float phase;
uniform vec2 flow;

void fragment() {
  vec2 p = (UV-.5)*vec2(336.,458.);
  vec2 q = abs(p)-vec2(127.,188.);
  vec2 corner = max(q,vec2(.0));
  float d = length(corner)+min(max(q.x,q.y),.0)-21.;
  vec2 n = sign(p)*(length(corner)>.001 ? normalize(corner) :
    (q.x>q.y ? vec2(1.,.0) : vec2(.0,1.)));
  float hot = smoothstep(.26,1.35,heat);
  float face = max(.0,dot(n,flow));
  float side = smoothstep(.06,.94,abs(n.x));
  float patch = .54+.29*sin(p.y*.024-p.x*.012+.23*sin(phase))+
    .17*cos(p.x*.034+p.y*.019);
  float pressure = smoothstep(.07,1.22,patch+.29*face+.16*side);
  float energy = (.29+.29*hot)*pressure + .14*hot*face + (.08+.26*face)*gust;
  float lip = 1.-smoothstep(.08,1.08+.39*hot,abs(d+.54));
  float scatter = exp(-abs(d)*(.34-.13*hot))*(1.-smoothstep(8.,16.,d));
  vec3 ember = vec3(1.,.123,.007)*(.57+.20*hot)*scatter;
  ember += mix(vec3(1.,.224,.018),vec3(1.,.52,.092),hot*face)*lip;
  COLOR = vec4(ember,energy*smoothstep(-7.,-2.,d)*COLOR.a);
}
