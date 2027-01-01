shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float strength;
uniform vec2 radius;
uniform float elapsed;

varying vec2 local;
varying float rad;
varying vec4 shade;

void vertex() {
  float seed = INSTANCE_CUSTOM.x;
  float u = fract(INSTANCE_CUSTOM.y + phase * 0.43);
  float angle = seed + u * 1.7;
  vec2 p = radius * vec2(cos(angle), sin(angle)) * (1.72 - u * 0.82);
  p.y -= min(4.0, radius.y * 0.2) * sin(PI * u);
  float flash = 0.;
  // The bite throws an expanding low sheet off the bank. The front
  // of the sheet clears the teeth first, its fine crest falls last.
  if (elapsed < 1.) {
    float kick = clamp((elapsed-.095)/.31,0.,1.);
    flash = sin(PI*kick);
    float speed = 1.-pow(1.-kick,2.);
    float reach = .58+speed*(.91+.33*sin(seed*3.)) + .23*cos(seed*13.);
    vec2 thrown = vec2(cos(seed)*121.,sin(seed)*31.)*reach;
    thrown.y -= flash*(9.+36.*u + 13.*cos(seed*15.));
    p = mix(p,thrown,smoothstep(.0,.17,kick));
  }
  rad = INSTANCE_CUSTOM.z*(.84+.16*flash);
  local = VERTEX * rad;
  VERTEX = p + local;
  shade = vec4(mix(COLOR.rgb,vec3(1.,.88,.52),flash), COLOR.a * strength * sin(PI * u) * (.78-.19*flash));
}

void fragment() {
  if (dot(local, local) > rad * rad) discard;
  COLOR = shade;
}
