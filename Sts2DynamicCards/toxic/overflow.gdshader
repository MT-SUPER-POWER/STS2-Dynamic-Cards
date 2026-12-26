shader_type canvas_item;
render_mode unshaded;

// Only the turn-end cue draws this layer. Coordinates are relative to the
// whole 300 x 422 card, independent of the clipped 250 x 190 portrait.
uniform float age;
uniform bool frame_only;
varying vec2 point;
varying vec2 local;
varying float pressure;
varying float pop;
varying float seed;
varying float wobble;

void vertex() {
  float group = floor(float(INSTANCE_ID) * 0.25);
  float child = mod(float(INSTANCE_ID), 4.0);
  vec4 stream = INSTANCE_CUSTOM;
  seed = group * 2.39996 + child * 1.91;
  float life = (age - stream.y - child * 0.008) / stream.w;
  float rise = smoothstep(-0.16, 1.05, min(life, 0.90));
  float side = sign(stream.x);
  bool outside = abs(stream.x) < 1.5;
  float bend = group * 4.3 + rise * 7.7;
  vec2 center;
  if (outside) {
    // Sweep out of the foot, roll around the sides and curl over the crown.
    float arc = pow(max(0.0, sin(PI * rise)), 0.54);
    center.x = side * (48.0 + 121.0 * arc + 19.0 * sin(bend));
    center.y = 211.0 - (392.0 + 42.0 * cos(group * 5.0)) * rise;
  } else {
    center.x = stream.x + 34.0 * sin(bend);
    center.y = 195.0 - (256.0 + 93.0 * cos(group * 3.1)) * rise;
  }
  float satellite = step(0.5, child);
  float orbit = seed + side * rise * 4.8 + child * 0.52;
  center += satellite * stream.z * (0.94 + child * 0.23) * vec2(cos(orbit), sin(orbit));
  float radius = stream.z * mix(1.0, 0.53 - child * 0.112, satellite);
  radius *= 0.34 + 0.67 * smoothstep(0.0, 0.27, life) + 0.12 * smoothstep(0.50, 0.76, life);
  if (life <= 0.0 || life >= 1.0) {
    radius = 0.0;
  }
  pressure = smoothstep(0.0, 0.105, life) * (outside ? 1.0 : 0.94);
  pop = smoothstep(0.74, 1.0, life);
  wobble = sin(seed + life * 11.0);
  local = (UV - 0.5) * (3.05 + 1.4 * pop);
  vec2 axis = vec2(1.0 + 0.085 * wobble, 1.05 - 0.08 * wobble);
  point = center + local * radius * axis;
  VERTEX = point;
}

void fragment() {
  vec2 p = local;
  p.x += 0.08 * p.y * (wobble + p.y);
  float r = length(p);
  float aa = clamp(fwidth(r), 0.018, 0.20);
  float fill = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
  float light = smoothstep(-0.45, 0.84, p.x - p.y);
  float shell = smoothstep(0.845 - aa, 0.845 + aa, r);
  float under = smoothstep(0.65 - aa, 0.71 + aa, length(p - vec2(0.13,-0.21)));
  float band = 1.0 - smoothstep(0.02, 0.07 + aa, abs(r - 0.88));
  float spec = 1.0 - smoothstep(0.10, 0.18 + aa, length((p - vec2(0.28,-0.57))*vec2(1.0,1.65)));
  spec += 1.0 - smoothstep(0.045, 0.088 + aa, length(p - vec2(-0.055,-0.68)));
  float gleam = max(spec, band * light * smoothstep(-0.1,0.7,-p.y));
  vec3 color = mix(vec3(0.20,0.77,0.15), vec3(0.67,0.98,0.055), light);
  color = mix(color, vec3(0.0,0.26,0.21), under);
  color = mix(color, mix(vec3(0.11,0.63,0.20), vec3(0.81,1.0,0.10), light), shell);
  float bounce = (1.0 - smoothstep(0.03, 0.093 + aa, abs(r - 0.74))) * smoothstep(0.45,0.88,p.y-0.35*p.x);
  color = mix(color, vec3(0.76,1.0,0.14), 0.89 * bounce);
  color = mix(color, vec3(0.99,1.0,0.79), gleam);
  float alpha = fill * (0.33 + 0.65 * max(gleam,max(under, shell)));
  alpha += 0.22 * exp(-7.5 * abs(r - 1.0));
  if (pop > 0.0) {
    float split = smoothstep(0.0,0.23,pop);
    vec2 q = vec2(p.x, 1.25 * p.y);
    float ring = abs(length(q) - (1.0 + 0.54 * pop));
    float lip = (1.0 - smoothstep(0.03,0.10 + aa,ring)) * smoothstep(-0.2,0.8,q.y + 0.4 * wobble);
    float drops = 0.0;
    for (int i = 0; i < 3; i++) {
      float a = seed + float(i) * 2.094;
      vec2 d = vec2(cos(a), sin(a)) * (0.87 + 0.89 * pop);
      d.y -= 1.52 * pop * (1.0 - pop);
      drops += 1.0 - smoothstep(0.055,0.17 + aa,length(local - d));
    }
    color = mix(color,vec3(0.87,1.0,0.36),split);
    alpha = mix(alpha, max(lip,drops), split) * (1.0 - pop * pop);
  }
  // The large shells can cross the rules; keep their centres transparent.
  float x = abs(point.x);
  float rules = (1.0 - smoothstep(90.0,136.0,x)) * smoothstep(32.0,55.0,point.y) * (1.0 - smoothstep(151.0,181.0,point.y));
  float mark = 1.0 - smoothstep(53.0,96.0,length(point + vec2(0,76)));
  float title = (1.0 - smoothstep(51.0,119.0,x)) * (1.0 - smoothstep(18.0,36.0,abs(point.y + 172.0)));
  float plaque = 1.0 - smoothstep(0.8,1.3,length((point - vec2(0,29)) / vec2(28,14)));
  float text = rules * (0.55 + 0.15 * (1.0 - smoothstep(42.0,85.0,x)));
  float safe = 1.0 - max(max(text, plaque * 0.56), max(mark * 0.72, title * 0.84));
  safe *= smoothstep(30.0,47.0,length(point - vec2(-133,-178)));
  safe *= smoothstep(-247.0,-229.0,point.y) * (1.0 - smoothstep(208.0,226.0,point.y));
  if (frame_only) {
    safe *= smoothstep(0.0,4.0,max(x - 125.0, abs(point.y + 73.0) - 95.0));
  }
  COLOR *= vec4(color, min(alpha, 1.0) * safe * pressure);
}
