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
    // A fast outer splash falls back under gravity. The slower inner
    // grains curl back over the lip as the head draws sand down with it.
    float lag = .5+.5*sin(seed*5.31);
    float kick = clamp((elapsed-.074-.043*lag)/(.18+.11*lag),0.,1.);
    flash = 4.*kick*(1.-kick);
    vec2 direction = vec2(cos(angle),sin(angle));
    vec2 spray = direction*radius*(.12+.47*sin(seed*3.))*(1.-(1.-kick)*(1.-kick));
    spray.y -= flash*(14.+26.*u+12.*cos(seed*15.));
    p += spray;
    float draw_in = smoothstep(.176+.063*lag,.397+.067*lag,elapsed);
    float turn = 1.34*draw_in;
    vec2 q = p/radius;
    q = mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)))*q;
    p = q*radius*(1.-.86*draw_in);
  }
  rad = INSTANCE_CUSTOM.z*(.76+.39*flash);
  local = VERTEX * rad;
  VERTEX = p + local;
  shade = vec4(mix(COLOR.rgb,vec3(1.,.88,.52),flash), COLOR.a * strength * sin(PI * u) * (.81+.11*flash));
}

void fragment() {
  if (dot(local, local) > rad * rad) discard;
  COLOR = shade;
}
