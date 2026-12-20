shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float surge;
uniform float flow;
uniform float tilt;
uniform float bob;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

// Fold each painted butterfly about its wing roots, fading into the sky
// before the displacement can reach the neighbouring horn or ribbon.
vec2 flutter(vec2 p, vec2 root, vec2 reach, float beat) {
  vec2 d = p - root;
  float mask = 1. - smoothstep(.6,1.35,length(d / reach));
  return vec2(d.x * (.29 + .31 * sin(beat)), 6. * cos(beat * .5)) * mask;
}

void fragment() {
  vec2 size = vec2(1000.,760.);
  vec2 p = UV * size;
  // A pendulum at the neck. Anchor the shoulders and leave the frame still.
  vec2 neck = vec2(555.,566.);
  vec2 d = p - neck;
  float angle = tilt * (1. - smoothstep(489.,625.,p.y));
  angle *= smoothstep(0.,121.,p.x) * (1. - smoothstep(865.,1000.,p.x));
  p = neck + mat2(vec2(cos(angle),-sin(angle)),vec2(sin(angle),cos(angle))) * d;
  p.y += 4. * bob * (1. - smoothstep(420.,630.,p.y));
  p += flutter(p,vec2(156.,369.),vec2(52.,54.),phase * 17.);
  p += flutter(p,vec2(845.,299.),vec2(73.,76.),phase * 15. + 2.);
  p += flutter(p,vec2(460.,166.),vec2(45.,54.),phase * 18. + 4.);
  vec2 uv = p / size;
  vec2 dx = dFdx(uv) * .25;
  vec2 dy = dFdy(uv) * .25;
  vec3 ink = .25 * (texture(TEXTURE,uv + dx + dy).rgb + texture(TEXTURE,uv - dx - dy).rgb
    + texture(TEXTURE,uv + dx - dy).rgb + texture(TEXTURE,uv - dx + dy).rgb);
  float blue = smoothstep(.43,.72,ink.g) * smoothstep(.42,.77,ink.b);
  vec2 ray = p - vec2(488.,364.);
  float light = .5 + .5 * sin((atan(ray.y * 2.,ray.x) - flow) * 3.);
  float visor = exp(-dot(ray,ray) * .00014);
  ink += vec3(.32,.34,.48) * blue * (light * light + .26 * surge);
  ink += vec3(.04,.73,1.) * visor * (.18 + .09 * sin(phase * 4.) + .44 * surge);
  COLOR = vec4(ink,1.) * tint;
}
