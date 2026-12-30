shader_type canvas_item;
render_mode unshaded;
#include "res://Sts2DynamicCards/wound/cut.gdshaderinc"

varying vec2 point;
void vertex() {
  point = VERTEX;
}

float segment(vec2 p, vec2 a, vec2 b) {
  vec2 v = b - a;
  return length(p - a - v * clamp(dot(p - a, v) / dot(v, v), 0., 1.));
}

// A broken facet running along the edge with two fine forks.
float fracture(vec2 p) {
  float seam = min(segment(p, vec2(0.), vec2(-8., 17.)),
                   segment(p, vec2(-8., 17.), vec2(-3., 23.)));
  seam = min(seam, segment(p, vec2(-3., 23.), vec2(-10., 44.)));
  seam = min(seam, segment(p, vec2(-10., 44.), vec2(-7., 52.)));
  seam = min(seam, segment(p, vec2(-7., 52.), vec2(-14., 71.)));
  float branch = min(segment(p, vec2(-8., 17.), vec2(-18., 22.)),
                     segment(p, vec2(-18., 22.), vec2(-20., 31.)));
  branch = min(branch, segment(p, vec2(-3., 23.), vec2(4., 35.)));
  return min(seam, branch + .64) + max(0., p.y) * .018;
}

void fragment() {
  vec2 p = point;
  float x = abs(p.x);
  float d = distance_to_cut(p);
  float stage = opening(p.x);
  float heat = pulse.y * (.32 + stage * .59) + impact();
  float scar = smoothstep(.0, 1., pulse.w);
  float t = motion.x;
  float depth = smoothstep(.52, 1., stage) * (1. - scar);
  vec4 ink = vec4(0.);

  // Warm seepage follows the lower bevel. No geometry over the rules text.
  if (p.y > 35. && depth > 0.) {
    vec2 q = abs(p) - vec2(115.,175.);
    float edge = length(max(q, 0.)) + min(max(q.x, q.y), 0.) - 29.;
    float along = p.x + clamp(p.x / 115., -1., 1.) * (202. - p.y);
    float flow = sin(along * .068 + t * 1.2) + .47 * sin(along * .17 - t * 2.);
    float pools = smoothstep(-.56, .95, flow + .41 * cos(along * .239 + t));
    float thick = .28 + 1.55 * pools + .45 * heat;
    float band = abs(edge + 3.2 - flow * .96 - pools);
    float glow = exp(-band * .14) * (.21 + thick * .31);
    float thread = (1. - smoothstep(0., 1.35, band - thick)) * (.27 + .73 * pools);
    float strength = depth * smoothstep(38., 196., p.y);
    vec3 hot = vec3(.42, .001, .022) + RED * (.32 + .31 * heat + .38 * thread);
    hot += GOLD * thread * (.25 + .34 * flow + heat * .39);
    hot *= .64 + .36 * pools;
    ink = vec4(hot, strength * min(1., glow + thread));
  }

  if (x > 84. && abs(d) < 96.) {
    float offset = p.y + 79.5 - sign(p.x) * 80.9;
    if (depth > 0. && x > 116.) {
      vec2 local = vec2(x - 140., offset);
      float crack = min(fracture(local), fracture(vec2(local.x - 2., -local.y * 1.94)) * 1.3);
      float line = 1. - smoothstep(.45, 1.84, crack);
      float fringe = exp(-abs(crack - 1.48) * .75);
      vec3 crack_color = mix(RED * (.85 + heat * .42), vec3(.09, .002, .01), line);
      float a = depth * min(1., line + fringe * .66);
      ink = vec4(mix(ink.rgb, crack_color, a), max(ink.a, a));
    }

    // Both cut tips taper into the original black line, then flare out at
    // the rim. Keep the heat concentrated on the lower torn lip.
    float across = smoothstep(86., 140., x);
    float tip = 1. - smoothstep(145., 155. + 8. * stage * (1. - scar), x);
    float width = (.8 + 2.2 * across + stage * (3.8 + 4.1 * across) + heat * 2.7) * tip;
    float barb = max(0., 1. - abs(x - 131.) * .19) + max(0., 1. - abs(x - 144.) * .26);
    float edge = abs(d) - mix(width + barb * stage * 3.2, .9, scar);
    float core = 1. - smoothstep(-.6, .65, edge);
    float glint = 1. - smoothstep(.0, 2.4, abs(edge - .9));
    float glow = exp(-abs(edge) * .16) * (.35 + heat * .35 + stage * .34);
    vec3 lip = RED * (.83 + .52 * heat) + GOLD * glint * (.15 + .52 * step(0., d) + heat * .41);
    vec3 black = mix(vec3(.019,.003,.012), vec3(.24,.038,.054), scar);
    vec3 color = mix(lip, black, core);
    float fresh = smoothstep(-.025,.035, motion.y - (p.x + 174.) * .00048);
    float opacity = min(1., core + (glow + glint) * (1. - scar));
    opacity *= smoothstep(85., 103., x) * tip * max(fresh, step(.5, pulse.x));
    ink = vec4(mix(ink.rgb, color, opacity), max(ink.a, opacity));
    vec3 flash = blade(p, d) * smoothstep(85., 112., x);
    ink.rgb += flash;
    ink.a = max(ink.a, min(1., flash.r));
  }
  COLOR *= ink;
}
