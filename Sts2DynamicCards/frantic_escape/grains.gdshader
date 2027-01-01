shader_type canvas_item;
render_mode unshaded;

#include "res://Sts2DynamicCards/frantic_escape/current.gdshaderinc"

#include "res://Sts2DynamicCards/frantic_escape/edge.gdshaderinc"

uniform bool join_art;
const float FILTER = .68;
varying vec2 local;
varying float size_px;

void vertex() {
  float seed = INSTANCE_CUSTOM.x;
  float s = INSTANCE_CUSTOM.y + travel * INSTANCE_CUSTOM.z + bed_shift;
  float grain = INSTANCE_CUSTOM.w;
  float seam = sin(s*TAU/1380.);
  s -= 112.*pull.x*seam;
  float arc = s * TAU / 1380.;
  float impact = pressure_wave(s);
  float sweep = passing_crest(s);
  vec2 grip = contact_at(s);
  float lower = foot(s);
  vec2 layer = layer_at(s);
  // Fine grains are carried higher and stay airborne behind the front.
  float lag = 53.*(1.-grain);
  float gust = min(1.35,gust_at(front,s+sign(front.w)*lag) + gust_at(eddy,s+sign(eddy.w)*lag));
  float spray = smoothstep(.25,1.,grain) * (.53 + .47*sin(travel*1.8 + 4.*arc + seed));
  float lift = gust * (9.+34.*(1.-grain)) * (.78+.22*cos(3.*seed+phase*6.));
  float spread = (.36 + 1.20*layer.x)*(16.+13.*danger);
  float stream = -1.+5.*layer.y+8.*grain+spray*spread+lift;
  stream += 6.*sweep + 5.*pull.y*seam + impact*(10.+19.*grain);
  stream += grip.x*(5.-11.*grain) + grip.y*(17.+25.*grain);
  vec2 p = edge_point(s,stream*(1.-.62*lower));
  p.y += pull.x*lower*13.*grain;
  COLOR.rgb = mix(COLOR.rgb,vec3(1.,.89,.56),.77*max(impact,grip.y));
  // A few grains cross the gap between the painted tread and the
  // passing current. Keep third-party portraits clear in frame-only mode.
  if (join_art && INSTANCE_ID%11 == 0) {
    float contact = arc_distance(pulse.w,362.);
    float beat = (1.-smoothstep(0.,144.,contact))*(1.-pull.x);
    float u = fract(INSTANCE_CUSTOM.y+phase*1.86);
    float dir = sin(seed) > 0. ? 1. : -1.;
    vec2 exit_point = edge_point(362.+dir*(31.+41.*grain),8.);
    vec2 flight = mix(vec2(81.,-17.),exit_point,u);
    flight.y += sin(PI*u)*(dir*9.+7.*sin(seed*4.));
    float follow = max(beat,pressure_wave(362.));
    // Switch paths only at zero opacity, never across the rules text.
    if (follow > .16) {
      COLOR.a *= smoothstep(.16,.59,follow)*sin(PI*u);
      p = flight;
    } else {
      COLOR.a *= 1.-smoothstep(.0,.16,follow);
    }
  } else if (INSTANCE_ID%8 == 3) {
    // A pinch of sand slips past the tip and falls onto the next
    // passing wave. The kick flings it out along the opening joint.
    float side = INSTANCE_ID%16 == 3 ? -1. : 1.;
    vec2 hook = side < 0. ? grasp.xz : grasp.yw;
    float held = max(hook.x,hook.y);
    if (held > .13) {
      float u = fract(seed + phase*(1.62 + .95*grain));
      float jet = sin(u*PI);
      float y = grip_height(side,phase);
      float outflow = u*(13.+28.*grain)+jet*(6.+7.*cos(seed*4.));
      p.x = side*(137.+outflow + hook.y*(14.+24.*grain));
      p.y = y+39.*u*u-jet*(6.+11.*grain)+7.*cos(seed*2.);
      COLOR.a *= jet*smoothstep(.13,.72,held)*(.50+.45*sweep+.43*hook.y);
      COLOR.rgb = mix(COLOR.rgb,vec3(1.,.86,.51),.7);
    } else {
      COLOR.a *= 1.-smoothstep(0.,.13,held);
    }
  }
  float fade = clear_of_title(p) * smoothstep(30.,39.,length(p-medallion));
  fade *= 1.-smoothstep(205.,224.,abs(p.x));
  COLOR.a *= fade * (.68 + .32*cos(seed + phase*2.2));

  // Rotate the diamond into a square. Its half-width and the filter
  // margin are in screen pixels, including the card's zoom in the hand.
  float scale = max(.1,length((CANVAS_MATRIX * MODEL_MATRIX)[0].xy));
  size_px = (.63 + .97*grain + .55*sweep + .62*max(impact,grip.y)) * .707107 * scale;
  local = (UV*2.-1.) * (size_px + FILTER);
  vec2 q = vec2(local.x-local.y,local.x+local.y) * vec2(1.,1.16) * (.707107 / scale);
  float a = seed + travel;
  VERTEX = p + q.x * vec2(cos(a),sin(a)) + q.y * vec2(-sin(a),cos(a));
}

void fragment() {
  // Integrate coverage on each axis. Even a grain narrower than one
  // pixel shares its light between neighbours while crossing the grid.
  vec2 overlap = clamp(vec2(size_px+FILTER)-abs(local),0.,2.*min(FILTER,size_px));
  vec2 coverage = overlap / (2.*FILTER);
  float shade = .86 - .14*clamp(local.y/size_px,-1.,1.);
  COLOR *= vec4(vec3(shade),coverage.x*coverage.y);
}
