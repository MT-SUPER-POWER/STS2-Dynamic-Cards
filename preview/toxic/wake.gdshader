shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float heat;
uniform float drain;

// Follow the four moving crests of the normal rim. The short bright head
// and longer taper let the eye track direction, even on the straight edges.
void fragment() {
  vec2 p = (UV - 0.5) * vec2(416, 544);
  vec2 q = abs(p) - vec2(122, 183);
  float d = length(max(q, vec2(0))) + min(max(q.x, q.y), 0.0) - 23.0;
  if ((heat <= 0.0 && drain <= 0.0) || abs(d) > 15.0) {
    discard;
  }
  float run = atan(p.y * 0.71, p.x) + phase * 0.39;
  float t = mod(run - 0.29, PI * 0.5) - 0.10;
  float width = smoothstep(-0.050, 0.0, t) * (1.0 - smoothstep(0.0, 0.55, t));
  float line = d - 1.6 - 1.9 * sin(6.0 * run);
  float body = 1.0 - smoothstep(1.9 * width, 1.0 + 4.1 * width, abs(line));
  float head = 1.0 - smoothstep(0.45, 1.0, length(vec2(t * 19.0, line * 0.20)));
  float glint = 1.0 - smoothstep(0.35, 1.6, abs(line - 1.4));
  float safe = smoothstep(35.0, 46.0, length(p - vec2(-133, -178)));
  safe *= smoothstep(8.0, 23.0, abs(p.y + 149.0));
  vec3 ink = mix(vec3(0.32, 0.81, 0.045), vec3(0.98, 1.0, 0.58), max(head, glint));
  float alpha = heat * max(body * width, head);
  if (drain > 0.0) {
    // Retreat from the crown and foot together. Fold left and right
    // onto the same arc, meeting at the height of the printed symbol.
    float angle = atan(p.y * 0.71, abs(p.x)) + 0.345;
    float path = abs(angle) / (angle < 0.0 ? 1.226 : 1.916);
    float front = path - (1.0 - smoothstep(0.0,0.77,drain));
    float flow = d - 0.85 - 1.35 * sin(14.0 * path + phase * 2.3);
    float taper = smoothstep(0.0,0.11,drain) * (1.0 - smoothstep(0.0,0.045,front));
    float drop = 1.0 - smoothstep(0.23,1.0,length(vec2(front * 21.0, flow * 0.17)));
    float wet = 1.0 - smoothstep(1.4,3.2,abs(flow));
    ink = mix(vec3(0.24,0.78,0.035), vec3(0.97,1.0,0.48), max(drop, 0.53 * wet));
    alpha = max(taper * (0.31 * exp(-abs(flow) * 0.15) + 0.55 * wet), drop);
  }
  COLOR *= vec4(ink, safe * alpha);
}
