shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float age;
uniform float variant;

void fragment() {
  vec2 p = (UV-.5)*vec2(430.,522.);
  vec2 q = abs(p)-vec2(121.,180.);
  float d = length(max(q,vec2(.0)))+min(max(q.x,q.y),.0)-24.;
  float u = age-.144;
  float flash = smoothstep(-.048,.0,u)*(1.-smoothstep(.0,.112,u));
  float sear = exp(-abs(d)*.032);
  float rim = exp(-abs(d)*.26);
  float front = p.x+.31*p.y-1280.*(u-.031);
  float flare = exp(-.013*abs(front)) * (1.-smoothstep(-1.,27.,d));
  float hot = sear*.59+rim+.68*flare;
  float cuts = sin(p.x*.16+p.y*.044+variant);
  vec3 light = vec3(1.,.27,.018)*hot + vec3(1.,.56,.28)*rim + vec3(.23,.13,.04)*flare*cuts*cuts;
  float edge = 1.-smoothstep(13.,52.,d);
  COLOR = vec4(light,flash*edge*(.61+.26*(1.-smoothstep(-135.,62.,p.y)))*COLOR.a);
}
