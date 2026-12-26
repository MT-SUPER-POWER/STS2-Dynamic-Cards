shader_type canvas_item;
render_mode unshaded;

uniform float age;
uniform bool art_only;
varying float brightness;
varying float fade;
varying vec2 position;

void vertex() {
  // CUSTOM0: launch velocity, fraction of camera depth, delay.
  // CUSTOM1: starting size, rotation seed, lifetime, spin direction.
  float t = clamp((age - CUSTOM0.w) / CUSTOM1.z,0.,1.);
  float depth = CUSTOM0.z;
  float z = depth * t;
  float zoom = 1. / (1. - z);
  vec2 travel = CUSTOM0.xy * (1. - (1. - t) * (1. - t)) * zoom;
  travel.y += 40. * t * t;
  float angle = CUSTOM1.y + t * CUSTOM1.w * (5.8 + 2.1 * sin(CUSTOM1.y));
  vec2 axis = vec2(cos(angle),sin(angle));
  float roll = sin(CUSTOM1.y + 9. * t);
  vec2 facet = UV * vec2(1.25,.27 + .83 * abs(roll));
  float size = CUSTOM1.x * zoom * smoothstep(0.,.14,t);
  VERTEX += travel + mat2(axis,vec2(-axis.y,axis.x)) * facet * size;
  position = VERTEX;
  brightness = .59 + .41 * abs(roll);
  fade = (1. - smoothstep(.60,1.,t)) * smoothstep(.0,.065,t);
}

void fragment() {
  vec2 d = abs(position + vec2(0.,73.)) - vec2(118.,87.);
  if (art_only && max(d.x,d.y) > 0.) discard;
  // Avoid covering the name, type badge and rules text with large facets.
  float panel = (1. - smoothstep(110.,143.,abs(position.x))) *
    (smoothstep(-9.,17.,position.y) + 1. - smoothstep(-160.,-124.,position.y));
  vec3 ink = mix(vec3(.26,.36,.67),vec3(.64,.94,1.),step(UV.y,.1 * UV.x));
  ink = mix(ink,vec3(.87,1.,1.),step(.61,UV.x - UV.y * .6));
  COLOR *= vec4(ink * brightness,fade * (1. - panel));
}
