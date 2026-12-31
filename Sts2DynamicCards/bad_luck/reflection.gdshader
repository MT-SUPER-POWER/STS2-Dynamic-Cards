shader_type canvas_item;
render_mode unshaded;

// One-time pass. Continue nearby flat colours under the painted fissures
// before adding the new, much finer cracks on top of the silvering.
uniform sampler2D painting : source_color, filter_linear, repeat_disable;
uniform sampler2D guides : filter_linear, repeat_disable;
const vec2 px = vec2(1./1000.,1./760.);

bool paint_only(vec2 uv) {
  vec3 ink = textureLod(painting,uv,.0).rgb;
  vec2 tags = textureLod(guides,uv,.0).rg;
  return tags.x+tags.y < .01 && ink.r < .231 && ink.r < ink.g+.02;
}

vec3 fill(vec2 uv) {
  vec3 colour = textureLod(painting,uv,.0).rgb;
  if (paint_only(uv)) return colour;
  if (textureLod(guides,uv,.0).g > .5) {
    // The narrow area revealed by the lifted hand is in shadow.
    vec2 under = vec2(.585-(uv.x-.62)*.58,.72+uv.y*.23);
    vec3 cloth = textureLod(painting,under,.0).rgb;
    return min(cloth,vec3(.075,.23,.28));
  }
  vec2 step_dirs[8] = vec2[8](vec2(1,0), vec2(-1,0), vec2(0,1), vec2(0,-1),
    vec2(.707,.707), vec2(-.707,-.707), vec2(.707,-.707), vec2(-.707,.707));
  float closest = 90.;
  for (int i=0;i<8;i++) {
    vec2 dir = step_dirs[i]*px;
    float d = 2.;
    for (int k=0;k<6;k++) {
      if (d >= closest+2.) break;
      if (paint_only(uv+dir*d)) {
        float lo = d*.5;
        for (int j=0;j<4;j++) {
          float mid = .5*(lo+d);
          if (paint_only(uv+dir*mid)) d=mid;
          else lo=mid;
        }
        float farther = d+3.;
        if (d < closest && paint_only(uv+dir*farther)) {
          closest = d;
          colour = textureLod(painting,uv+dir*farther,.0).rgb;
        }
        break;
      }
      d *= 2.;
    }
  }
  return min(colour,vec3(.24,.89,.84));
}

void fragment() {
  COLOR = vec4(fill(UV),1.);
}
