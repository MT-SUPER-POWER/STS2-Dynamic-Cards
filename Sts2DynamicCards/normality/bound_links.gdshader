shader_type canvas_item;
render_mode unshaded;

// The mounted Bound texture has the chain relief in R, a moving light map in G,
// and a feathered silhouette in A. Keep the original four corner strands.
uniform float phase;
uniform float hand_phase = -1.;
uniform vec3 catch_amount;
uniform float hit;
uniform float sealed;
uniform bool frame_only = false;
uniform bool split_body = false;
instance uniform bool body_pass = false;
uniform bool taut = false;
uniform vec4 drive;
varying vec4 tint;
void vertex() {
  tint = COLOR;
}

// The left strand runs straight, around a short bend, then diagonally.
// Measure travel along that path, not vertically down the card. One repeat
// runs between the two matching joints at (225,639) and (273,744).
vec2 roll_lower(vec2 pixel, float feed) {
  vec2 axis = normalize(vec2(48.,105.));
  vec2 normal = vec2(axis.y,-axis.x);
  const float radius = 216.;
  vec2 center = vec2(431.,571.);
  vec2 end = center - normal * radius;
  float arc = radius * atan(48./105.);
  float along = dot(pixel - end,axis);
  float across = dot(pixel - end,normal);
  if (along < 0.) {
    if (pixel.y < center.y) {
      along = pixel.y - center.y - arc;
      across = pixel.x - 215.;
    } else {
      vec2 d = pixel - center;
      along = radius * atan(d.y,-d.x) - arc;
      across = radius - length(d);
    }
  }
  vec2 joint = vec2(225.,639.);
  float offset = along + dot(end - joint,axis) - feed;
  return joint + axis * mod(offset,length(vec2(48.,105.))) + normal * across;
}

vec2 rolling_uv(vec2 uv, float distance, bool lower, inout float mask) {
  vec2 pixel = uv * 1024.;
  float feed = distance * (1024. / 506.4);
  if (lower) {
    mask *= smoothstep(537.,565.,pixel.y) * (1. - smoothstep(923.,946.,pixel.y));
    return roll_lower(pixel,feed) / 1024.;
  }
  bool left = pixel.x < 512.;
  vec4 ends = left ? vec4(325.,97.,221.,245.) : vec4(676.,125.,740.,216.);
  vec2 extent = left ? vec2(65.,284.) : vec2(64.,326.);
  float pitch = ends.w - ends.y;
  float slope = (ends.z - ends.x) / pitch;
  float y = pixel.y;
  float shifted = ends.y + mod(y - ends.y - feed * inversesqrt(1. + slope*slope), pitch);
  float envelope = smoothstep(extent.x,extent.x+28.,y) * (1.-smoothstep(extent.y-23.,extent.y,y));
  mask *= envelope;
  return vec2(pixel.x + slope * (shifted-y), shifted) / 1024.;
}

void fragment() {
  vec2 v = UV - 0.5;
  // The description is drawn below OverlayContainer. Draw the lower run
  // behind its letters without cutting the join at the portrait border.
  if (split_body && (v.y * 506.4 > 33.) != body_pass) discard;
  // Bound's square is 422 units wide at 1.2x. Keep the corner links but
  // fade them out before they cross the artwork on a replacement portrait.
  float mask = 1.;
  if (frame_only) {
    vec2 local = v * 506.4;
    float outside = max(abs(local.x) - 123., abs(local.y + 77.) - 96.);
    mask = smoothstep(0., 12., outside);
    if (mask <= 0.) discard;
  }
  bool lower = v.y > -.12;
  vec2 side = vec2(sign(v.x), lower ? 1. : -1.);
  vec2 p = abs(v);
  // Pull the two ends feeding this diagonal, then let the other one follow.
  float engaged = side.x * side.y > 0.0 ? catch_amount.x : catch_amount.y;
  float tension = engaged * 0.66 + catch_amount.z * 0.34;
  float lag = dot(side, vec2(1.42, 0.79));
  float track = p.y - p.x;
  // The original three travelling waves move the head, belly and tail at
  // different times. Lock the joint but let the loose ends keep drifting.
  float drift = lower ? smoothstep(.0, .28, v.y) * (taut ? .42 : .62) : 0.;
  float loose = mix(1., drift, smoothstep(.35, .88, catch_amount.z));
  float clock = lower && hand_phase >= 0. ? TIME + hand_phase : phase;
  float free_play = (1. - tension * .64) * loose * (taut && !lower ? .06 : 1.);
  float bow = sin(clock * 3.7 + lag + 9. * track) * .018 * free_play;
  float shake = .007 * sin(clock * 6.6 - 20. * track + lag) * free_play;
  float wave = sin(clock * 2.8 - 12. * track + lag) * loose * (taut && !lower ? .05 : 1.);
  vec2 motion = vec2(.79,.61) * (bow + shake) + vec2(.91,-.7) * wave * .013;
  vec2 uv = UV + side * motion;
  uv += v * (hit * (taut ? .012 : .055) + .032 * tension);
  if (lower) {
    if (p.x < .06 || p.x > .39 || v.y < -.06) discard;
    float pin = 1. - smoothstep(0., .40, v.y);
    uv += vec2(side.x * .047, .027) * pin * engaged;
    // The right-hand source ends early. Reflect the full left run only
    // after evaluating the waves so the two sides never move in unison.
    if (side.x > 0.) uv.x = 1. - uv.x;
  }
  if (taut) {
    bool first = side.x * side.y > 0.;
    float kick = first ? drive.z : drive.w;
    uv.x += side.x * kick * .002;
    if (catch_amount.z < .99) {
      uv = rolling_uv(uv, first ? drive.x : drive.y, lower, mask);
      if (mask <= .001) discard;
    }
  }
  vec4 strand = texture(TEXTURE, uv);
  float high = texture(TEXTURE, uv - vec2(0.002, 0.003)).a;
  if (strand.a <= 0.001 && high <= 0.001) {
    discard;
  }
  float pixels = texture(TEXTURE, uv + vec2(0.003, 0.004)).a;
  float metal = clamp((strand.r - 0.38) * 1.6, 0., 1.);
  float glint = texture(TEXTURE, uv * vec2(0.42,0.7) + vec2(phase * 0.44, -phase * 0.12)).g;
  float chase = pow(0.5 + 0.5 * cos(phase * 4.7 + lag + 27. * track), 4.);
  vec3 dark = vec3(0.135, 0.056, 0.255);
  vec3 gold = mix(vec3(0.97, 0.68, 0.26), vec3(1., 0.24, 0.19), sealed);
  vec3 rim = mix(vec3(0.46, 0.21, 0.9), vec3(1.0, 0.13, 0.36), sealed);
  vec3 paint = mix(dark, gold, metal * (0.52 + 0.52 * glint));
  paint = mix(paint, vec3(1.0, 0.95, 0.67), metal * smoothstep(0.65,1.,glint) * 0.69);
  paint += vec3(0.8,0.64,0.41) * (0.74 * chase + max(0.,hit) * 1.1) * metal;
  paint += (pixels - high) * vec3(0.48, 0.4, 0.31);
  float line = smoothstep(0.46, 0.88, strand.a);
  paint = mix(rim * (0.74 + chase + hit), paint, line);
  float a = max(strand.a, high * 0.74);
  COLOR = vec4(paint, mask * a * (0.85 + tension * 0.12)) * tint;
}
