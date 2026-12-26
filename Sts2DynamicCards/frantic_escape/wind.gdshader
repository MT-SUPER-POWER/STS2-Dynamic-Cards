shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float tension;
uniform float kick;
uniform float flight;
varying vec4 tint;

void vertex() {
  tint = COLOR;
}

// The yellow spur touches y=314 on the left of the last two stones.
// The highest point of the red slope is at y=354 below them.
bool sky(vec2 p) {
  return p.x > 768. && p.x < 905. && p.y > 252. && p.y < (p.x < 840. ? 312. : 346.);
}

void fragment() {
  // Coordinates in the full-resolution portrait. Only the loose end of the
  // tie moves at rest. The thigh, foot, ground and contact shadows stay put.
  vec2 size = vec2(1000., 760.);
  vec2 p = UV * size;
  vec2 uv = UV;
  float end = smoothstep(625., 892., p.x);
  float tie = end * smoothstep(147., 179., p.y) * (1. - smoothstep(244., 264., p.y));
  float wave = sin(phase * 2.6 - p.x * .018) + .4 * sin(phase * 4.8 - p.x * .032);
  uv.y += tie * (3.4 * wave + tension * 5. + kick * (9. + 3. * wave)) / size.y;

  // These two clusters are painted against an open patch of red sky.
  // Sweep them up into the wake on release, leaving the leg silhouette intact.
  if (sky(p) && tension + flight > 0.) {
    vec2 q = p - vec2(9. * kick, -7. * tension - 12. * flight);
    // Exposed slivers take their colour from the clear sky between chips.
    uv = (sky(q) ? q : vec2(820., 300.)) / size;
  }
  // The packed painting has no mipmaps. Filter the footprint of a card
  // pixel when zoomed out, keeping the one-to-one preview unfiltered.
  vec2 dx = dFdx(UV);
  vec2 dy = dFdy(UV);
  vec4 ink;
  if (length(dx * size) > 1.5) {
    vec2 a = .375 * dx + .125 * dy;
    vec2 b = .375 * dy - .125 * dx;
    ink = .25 * (textureLod(TEXTURE, uv-a, 0.) + textureLod(TEXTURE, uv+a, 0.)
               + textureLod(TEXTURE, uv-b, 0.) + textureLod(TEXTURE, uv+b, 0.));
  } else {
    ink = textureLod(TEXTURE, uv, 0.);
  }
  // A single glint passes over existing ochre highlights at push-off.
  float gold = smoothstep(.22, .55, ink.g - ink.b) * smoothstep(.58, .92, ink.r);
  float band = 1. - smoothstep(0., 92., abs(p.x + .36 * p.y - (720. + 460. * flight)));
  ink.rgb = mix(ink.rgb, vec3(1., .93, .53), gold * band * kick * .76);
  COLOR = ink * tint;
}
