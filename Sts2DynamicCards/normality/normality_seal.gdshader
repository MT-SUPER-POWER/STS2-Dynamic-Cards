shader_type canvas_item;
render_mode unshaded;

// The same seal sits on Normality and the cards it has caught. Work in
// NCard's local units so the effect follows hand layout, focus and scale.
uniform sampler2D seal_art : filter_linear, repeat_disable;
uniform float phase;
uniform float spin_seed;
uniform vec3 catch_amount;
uniform float flash;
uniform bool companion = false;
uniform bool art = true;
uniform bool rim = false;
uniform bool soulbound = false;
uniform bool taut = false;
uniform vec4 drive;
uniform bool shatter = false;
uniform float release_time = -1.0;
varying vec2 card_pos;
varying vec2 coord;
varying vec4 tint;
varying flat float piece;
varying flat float side;
varying flat float amount;
varying flat float fade;

mat2 turn(float angle) {
  vec2 a = vec2(cos(angle), sin(angle));
  return mat2(a, vec2(-a.y, a.x));
}

void vertex() {
  tint = COLOR;
  piece = CUSTOM0.x;
  float index = CUSTOM0.y;
  float count = CUSTOM0.z;
  side = CUSTOM0.w;
  float seed = index * 4.71 + piece * 7.37 + spin_seed;
  float t = max(release_time, 0.);
  float z = catch_amount.z;
  bool badge = soulbound && rim && !art;
  vec2 center = vec2(0., -67.);
  vec2 point = center;
  amount = z;
  fade = 1. - smoothstep(shatter ? .21 : .31, shatter ? .42 : .54, t);
  coord = UV;
  if (piece < 4.) {
    bool edge = piece >= 2.;
    float flip = mod(piece, 2.) == 0. ? 1. : -1.;
    amount = piece == 1. ? catch_amount.y : catch_amount.x;
    // Corner chains are drawn by the frame until the moment they detach.
    if (edge) amount = rim && !soulbound && release_time >= 0. ? (companion ? catch_amount.x : 1.) : 0.;
    if (!edge && !art && !badge) amount = 0.;
    float half_span = edge ? 108. : 147.;
    float step_len = 2. * half_span / count;
    float along = (index + .5) * step_len;
    float dist = along - half_span;
    vec2 axis = normalize(vec2(flip * 258.,141.));
    vec2 origin = center;
    vec2 local = UV * vec2(step_len * .5, edge ? 12. : 17.);
    coord = vec2(along, 0.) + local;
    if (badge && !edge) {
      axis = vec2(flip, 0.);
      origin -= axis * half_span;
    }
    if (edge) {
      // Use four pairs on the longer run instead of elongating two.
      // Scale length and thickness together, including during release.
      bool top = index < 2.;
      float pitch = top ? 57. : 52.5;
      local = UV * pitch * vec2(.5, 12. / (.30 * 108.));
      if (top) {
        origin = vec2(flip * 110., -162.);
        axis = normalize(vec2(flip * 72., 92.));
        dist = (index - .5) * pitch;
      } else {
        origin = vec2(flip * 124., 0.);
        axis = normalize(vec2(flip * .10, 1.));
        dist = pitch * .5;
        if (index > 2.) {
          origin += axis * pitch;
          axis = normalize(vec2(-flip * .32, 1.));
          dist = (index - 2.5) * pitch;
        }
      }
    }
    vec2 pivot = origin + axis * dist;
    if (shatter && t > 0.) {
      // Each broken joint takes its own tangential impulse, with a brief
      // upward kick before gravity and a roll around the long axis.
      vec2 velocity = (pivot - center) * (1.1 + .8 * sin(seed));
      velocity += vec2(145. * cos(seed), -230. + 135. * sin(seed * 1.47));
      pivot += velocity * t + vec2(0., 1010.) * t * t;
      axis = turn(t * (8. + 9. * cos(seed)) * side) * axis;
      local *= .78 + .22 * abs(cos(t * (9. + sin(seed) * 6.)));
    } else if (t > 0. && edge) {
      // Side chains have no central clasp. Let them slip in one length.
      float fall = max(0., t - .04);
      vec2 hook = index < 2. ? origin : vec2(flip * 124., 0.);
      mat2 swing = turn(-flip * .13 * sin(11. * fall));
      pivot = hook + swing * (pivot - hook) + vec2(flip * 32., 1340. * fall) * fall;
      axis = swing * axis;
    } else if (t > 0.) {
      // Open at the clasp. The four lengths swing from their outer hooks
      // before the hooks slip. Integrate from the anchor to keep joints joined.
      float link = min(index, count - index - 1.);
      vec2 anchor = origin + axis * half_span * side;
      float fall = max(0., t - .105);
      pivot = anchor + vec2(sign(anchor.x) * 63., -30. + 1490. * fall) * fall;
      vec2 inward = -axis * side;
      float swing = atan(inward.x, inward.y);
      for (int i = 0; i < 4; i++) {
        if (float(i) > link) break;
        float bend = smoothstep(.065 - .018 * float(i), .34 - .024 * float(i), t);
        vec2 tangent = turn(bend * swing) * inward;
        pivot += tangent * step_len * (float(i) == link ? .5 : 1.);
        axis = -tangent * side;
      }
    }
    point = pivot + mat2(axis,vec2(-axis.y,axis.x)) * local;
    if (amount <= .001) point = center;
  } else if (piece == 4.) {
    // Two matching halves, coincident until an exhaust splits the keyhole.
    vec2 offset = UV * vec2(58.,46.);
    coord = offset / vec2(258.,152.) + .5;
    float size = 1.04 + flash * .14;
    if (shatter) {
      point += vec2(side * 310., -211. + side * 60. + 64. * cos(seed) + 1030. * t) * t;
      offset = turn(side * t * (6. + sin(seed))) * offset;
    } else {
      point += vec2(27., -94. + 1470. * t) * t;
      offset = turn(-1.84 * t) * offset;
    }
    point += offset * size * (1. + .48 * (1. - z));
    if ((!art && !badge) || z < .001) point = center;
  } else {
    // Sparks originate on the clasp. Use a fixed spread, never the game's RNG.
    float age = release_time >= 0. ? t : max(0., phase - .12);
    vec2 direction = turn(index * 2.4 + spin_seed) * vec2(1.,0.);
    float speed = shatter ? 384. : 202.;
    float scale = 1. - smoothstep(.035,.29,age);
    float radius = 22. + age * speed * (1. + .43 * cos(seed));
    point += direction * radius + vec2(0.,545.) * age * age;
    point += mat2(direction,vec2(-direction.y,direction.x)) * (UV * vec2(9.,2.8) * scale);
    fade *= scale;
    if (!art || z < .01 || (release_time < 0. && (!companion || phase < .12))
        || (release_time >= 0. && !shatter && mod(index, 3.) != 0.)) point = center;
  }
  // Leave the Queen's green corner chains readable. Frame-only users get
  // a little hasp above the title, never a lock over a replacement portrait.
  if (badge) {
    vec2 scale = piece == 4. ? vec2(.50) : vec2(.27,.50);
    point = vec2(0., -216.) + (point - center) * scale;
  } else if (soulbound) {
    point = center + (point - center) * .87;
  }
  VERTEX = point;
  card_pos = point;
}

vec4 chain() {
  bool edge = piece >= 2.;
  float span = edge ? 216. : 294.;
  float along = coord.x;
  float across = coord.y;
  float slack = 1. - catch_amount.z;
  if (!edge && !taut) across -= slack * (6. * (1. - amount) + 3. * sin(.043 * along - phase * 4. + piece));
  float lead = companion ? amount * (.5 * span + 9.) - abs(along - span * .5) : amount * 321. - along;
  if (taut && !companion && !edge) lead = amount * (.5 * span + 9.) - min(along,span-along);
  float coverage = smoothstep(0., 10., lead) * smoothstep(0., 11., min(along, span - along));
  // The two links on the lower-left Bound strand have matching ends.
  float period = span / (edge ? 6. : 8.);
  float travel = 148. * (1. - amount);
  if (taut && !edge) {
    float feed = piece == 0. ? drive.x : drive.y;
    float kick = piece == 0. ? drive.z : drive.w;
    across -= kick * .55;
    travel = catch_amount.z >= .99 ? 0. : -feed;
  }
  float dist = mod((along + travel) * (108. / period), 108.);
  vec2 uv = (vec2(229.,645.) + vec2(.45,1.) * dist + vec2(1.,-.45) * across / (edge ? .30 : .39)) / 1024.;
  vec4 link = texture(seal_art, uv);
  float bevel = texture(seal_art, uv + vec2(.003,.002)).a - texture(seal_art, uv - vec2(.003,.002)).a;
  float shadow = texture(seal_art, uv - vec2(.006,0.)).a;
  float sheen = pow(.5 + .5 * sin(phase * 4.2 - .043 * along + piece + spin_seed), 5.);
  float hot = exp(-.003 * lead * lead);
  vec3 metal = mix(vec3(.95,.62,.24), vec3(.98,.37,.14), catch_amount.z);
  vec3 paint = mix(vec3(.11,.042,.20),metal, smoothstep(.50, 1.02, link.r));
  paint += (bevel * .42 + sheen * .37 + flash * .39 + hot) * vec3(1.,.89,.60);
  if (release_time > 0.) {
    float joint = abs(along - span * .5);
    if (shatter) joint = abs(mod(along + period * .5, period) - period * .5);
    if (!edge || shatter) {
      float cut = joint + 1.4 * sin(across * 1.1) + .5 * cos(across * 2.5);
      coverage *= smoothstep(.7, 3.2, cut);
      paint += vec3(1.,.78,.31) * (1. - smoothstep(2., 6., cut));
    }
  }
  vec3 low = mix(vec3(.15,.03,.23), vec3(.09,.03,.12), shadow);
  return vec4(mix(low, paint, smoothstep(.54,.83,link.a)), max(link.a, shadow * .83) * coverage);
}

void fragment() {
  vec4 paint;
  if (piece < 4.) {
    paint = chain();
  } else if (piece == 4.) {
    vec2 p = coord - .5;
    float seam = p.x + .019 * sin(45. * p.y) + .012 * sin(92. * p.y);
    if ((seam > 0.) != (side > 0.)) discard;
    vec4 eye = texture(TEXTURE,coord);
    float medallion = 1. - smoothstep(.96, 1.09, length(p * vec2(5.05,3.85)));
    float gap = length((p + vec2(0.,.032)) * vec2(8.,5.));
    float blink = .5 + .5 * sin(phase * 3.9);
    vec3 seal = (eye.rgb - .50) * 1.23 + vec3(.40,.29,.14);
    seal += vec3(.73, .24, .05) * (.25 + blink * .38 + flash) * (1. - smoothstep(0.,1.,gap));
    seal += vec3(1.,.79,.36) * (.47 * flash + .33 * smoothstep(.58,.85,eye.g));
    if (shatter) seal += vec3(1.,.75,.25) * (1. - smoothstep(0.,.027,abs(seam)));
    paint = vec4(seal,medallion * eye.a * amount);
  } else {
    float spark = abs(coord.x) + abs(coord.y);
    paint = vec4(mix(vec3(1.,.99,.78),vec3(1.,.29,.06),spark), 1. - smoothstep(.56,1.,spark));
  }
  // Keep the title, cost and rules legible even while pieces are falling.
  float outside = smoothstep(116.,130.,abs(card_pos.x));
  float panel = smoothstep(-157.,-125.,card_pos.y) * (1. - smoothstep(7.,43.,card_pos.y));
  float mask = art ? max(panel, rim ? outside : 0.) : smoothstep(124.,130.,abs(card_pos.x));
  if (release_time >= 0. && !companion && rim) {
    mask = art ? 1. : max(outside, smoothstep(12., 32., card_pos.y));
  }
  if (companion) mask *= 1. - smoothstep(147., 178., abs(card_pos.x));
  if (!rim) mask *= 1. - smoothstep(119.,127.,abs(card_pos.x));
  if (companion || release_time < 0.) mask *= smoothstep(-156.,-125.,card_pos.y);
  if (soulbound) {
    mask = art ? panel * (1. - smoothstep(102.,118.,abs(card_pos.x)))
               : 1. - smoothstep(-198.,-187.,card_pos.y);
  }
  COLOR = tint * vec4(paint.rgb, paint.a * mask * fade);
}
