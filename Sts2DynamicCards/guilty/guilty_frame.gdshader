shader_type canvas_item;
render_mode unshaded;

#include "res://Sts2DynamicCards/ascenders_bane/cloud.gdshaderinc"
#include "res://Sts2DynamicCards/guilty/vapour.gdshaderinc"
#include "res://Sts2DynamicCards/guilty/edge.gdshaderinc"
#include "res://Sts2DynamicCards/guilty/grip_fog.gdshaderinc"

uniform float cycle;
uniform float freedom;
uniform float nestled;
uniform float release;
uniform sampler2D silhouettes : filter_linear, repeat_disable;
varying vec2 local;
varying float stroke;
varying float along;
varying float depth;
varying float weight;

const float HEAD[6] = float[6](.067,.561,.845, .333,.864,.096);
const float SPAN[6] = float[6](.428,.359,.235, .438,.358,.257);
const float LAST[6] = float[6](.87,.47,.29, .71,.98,.38);

// Near arc crosses the foot of the painting / lower rail. The return
// travels behind the face, only showing where it clears the silhouette.
vec3 orbit(float turn, float a, bool upper, int strand) {
  float angle = turn*TAU;
  float x = sin(angle);
  float z = cos(angle);
  float wave = 6.*sin(4.*angle-a) + 3.2*sin(7.*angle-2.*a+.4);
  float radius = (upper ? 164. : 167.) + 7.*cos(3.*angle+a) - 9.*nestled;
  float y = upper ? -113.+108.*z-32.*x : 109.+104.*z+30.*x;
  // The lighter fold threads between the two main turns and passes
  // behind a different corner. Keep the same silhouette on the sides.
  if (strand==2) {
    y += upper ? 39.-21.*z : -40.+23.*z;
    radius -= 5.+3.*cos(angle*2.-a);
    wave += 4.*sin(angle*3.+a);
  }
  return vec3(x*radius,y+wave,z);
}

// Measured along the middle of the strip, so the current doesn't bunch
// up or jump phase when it turns the two bottom corners.
vec2 hem(float s, float across) {
  float arc = max(0.,abs(s)-116.);
  float bend = min(PI*.5,arc/44.);
  vec2 local_normal = vec2(sign(s)*sin(bend),cos(bend));
  vec2 center = vec2(clamp(s,-116.,116.),178.-max(0.,arc-22.*PI));
  return center + (44.+38.*across)*local_normal;
}

void vertex() {
  int id = int(floor(UV.x*.5));
  stroke = float(id);
  along = UV.x-stroke*2.;
  float a = cycle*TAU;
  if (id < 6) {
    bool upper = id < 3;
    int strand = id%3;
    float turn = cycle+HEAD[id]-SPAN[id]*along;
    vec3 pos = orbit(turn,a,upper,strand);
    vec2 tangent = normalize(orbit(turn+.002,a,upper,strand).xy-orbit(turn-.002,a,upper,strand).xy);
    vec2 normal = vec2(-tangent.y,tangent.x);
    float lift = 1.-along*.34;
    float edge = (strand==0 ? 15. : (strand==1 ? 11. : 9.))*lift;
    float flutter = 3.4*sin(along*14.+stroke*2.-a) + 2.4*sin(along*8.+a);
    VERTEX = pos.xy + normal*(UV.y*edge+flutter);
    depth = pos.z;
    weight = 1.-smoothstep(LAST[id]-.32,LAST[id],freedom);
  } else if (id == 6) {
    // Leave one small warm slip of ribbon beside the opening hand.
    float bend = along*PI;
    vec2 end = vec2(-78.-88.*along-17.*sin(bend),197.-58.*along*along);
    end += vec2(4.*sin(a+bend),5.*sin(9.*along+a));
    VERTEX = end + vec2(-along,1.-along)*UV.y*8. - vec2(0.,42.*release);
    depth = 1.;
    weight = .50*smoothstep(.63,1.,freedom);
  } else {
    VERTEX = hem((along-.5)*1060.,UV.y);
    depth = 1.;
    weight = 1.;
  }
  local = VERTEX;
}

vec4 silk(float y, float a) {
  float t = along;
  float twist = sin(10.*t+a+stroke*2.);
  float billow = facets(vec2(t*7.+.65*cos(a),y*.84+stroke+sin(a)));
  float line = y + .13*sin(13.*t+stroke+a) + .33*billow;
  float body = smoothstep(0.,.16,t)*pow(max(0.,1.-t),.59);
  float width = body*(.22+.53*abs(twist)+.21*billow);
  if (stroke==6.) width *= .78;
  float aa = max(.025,fwidth(line)*.63);
  float core = 1.-smoothstep(width-aa,width+aa,abs(line));
  float notch = abs(line-.51*width-.16*billow);
  core *= 1.-smoothstep(.34,.93,t)*(1.-smoothstep(.015,.092,notch));
  float split = line-.46*sin(6.*t+stroke+a)-.25*billow;
  float thread = (1.-smoothstep(.0,.074+.143*body+aa*.45,abs(split)))*smoothstep(.18,.58,t);
  float bright = .38+.26*twist+.24*line/max(.1,width)+.28*billow;
  vec3 color = mix(vec3(.27,.055,.45),vec3(.76,.10,.85),smoothstep(.1,.59,bright));
  color *= .73+.27*smoothstep(-.09,.05,line*twist+.055*billow);
  color = mix(color,vec3(.87,.51,.98),.51*thread+.19*smoothstep(.64,.78,bright));
  vec3 gold = mix(vec3(.50,.28,.36),vec3(1.,.81,.52),smoothstep(.18,.78,bright));
  color = mix(color,gold,smoothstep(.65,1.,freedom));
  float alpha = (.85*core+.56*thread)*smoothstep(0.,.04,t)*(1.-smoothstep(.74,1.,t));
  return vec4(color,min(.89,alpha)*(1.-smoothstep(.83,1.,abs(y))));
}

// Smoke follows the card, independently of the fingers. Light catches
// one edge of a curl before the curl stretches out into a filament.
vec4 undertow(float d) {
  // Recover arc length from XY. Interpolated UV would kink the smoke
  // across every triangle of the wide strip as it turns a corner.
  vec2 q = vec2(abs(local.x)-116.,local.y-178.);
  float s = local.x;
  if (q.y<0.) s = sign(local.x)*(116.+22.*PI-q.y);
  else if (q.x>0.) s = sign(local.x)*(116.+44.*atan(q.x,q.y));
  float bottom = smoothstep(148.,221.,local.y);
  float a = cycle*TAU;
  float rise = smoothstep(-165.,-86.,local.y);
  float dusk = 1.-smoothstep(.05,.89,freedom);
  float last = (1.-smoothstep(-175.,-44.,s))*smoothstep(31.,92.,local.y);
  float remaining = mix(.26*last,1.,dusk);
  float wave = s*.051+a*2.;
  float bend = 5.6*sin(wave+.83*sin(.0306*s+a)) + 2.3*sin(.087*s+a*3.);
  vec2 flow = vec2(s*.0032+cycle,(d-bend)*.011);
  float swirl = cloud_at(flow);
  float fold = cloud_at(2.*flow + vec2(.25,.41)*swirl);
  float smoke_line = d - (10.+2.*bottom+bend+9.*swirl+4.*fold);
  float bank = smoothstep(-.31,.32,.76*swirl+.42*fold+.085*sin(s*.062+a));
  float spread = 8.+10.*bank+5.*bottom+1.6*dusk;
  float air = 1.-smoothstep(.02,1.,abs(smoke_line)/spread);
  float wash = 1.-smoothstep(.0,1.,abs(smoke_line)/(spread*1.65));
  float fine = cloud_at(vec2(s*.006+cycle*2.,smoke_line*.022)+vec2(fold*.12,swirl*.26));
  float ridge = smoke_line+2.6*fine+3.*sin(s*.085+3.*a+2.*fold);
  float strand = (1.-smoothstep(.1,1.4,abs(ridge)))*smoothstep(.43,.90,bank);
  float wisps = (1.-smoothstep(.0,5.,abs(ridge-5.*sin(.074*s+a))))*smoothstep(-.24,.32,fine+fold);
  float light = smoothstep(-.23,.37,swirl+.52*fine+.18*fold);
  vec3 violet = mix(vec3(.20,.105,.34),vec3(.52,.265,.76),light);
  vec3 lilac = mix(violet,vec3(.84,.54,.98),strand*.75+wisps*.29);
  // A thin outer fold drifts through gaps between ribbons, fading at dawn.
  float drift = smoke_line-10.-6.*sin(s*.036+a+fold)-8.*fine;
  float haze = (1.-smoothstep(0.,14.,abs(drift)))*smoothstep(-.32,.24,fold-.48*swirl);
  float alpha = wash*.09 + air*(.11+.20*bank) + strand*.33+wisps*.19 + .15*haze*dusk;
  // The lower shadow joins the two emerging palms. A thin illuminated
  // fold above it gives the bottom rail weight without an opaque border.
  float shadow = bottom*(1.-smoothstep(.08,1.,abs(smoke_line+5.)/22.));
  vec4 fog = over(vec4(.099,.036,.18,shadow*.82),vec4(lilac,min(alpha,.73)));
  fog.rgb = mix(fog.rgb,vec3(.82,.51,.41),smoothstep(.66,1.,freedom));
  float gap = smoothstep(.02,.95,.5+.5*sin(.043*s+2.*a+fold*.64));
  float floor_alpha = mix(.26+.09*dusk,.68,bottom);
  fog.a *= (.55-.16*bottom)*rise*remaining*mix(floor_alpha,1.,gap);
  fog.a *= smoothstep(-12.,.9,d)*(1.-smoothstep(31.,48.,d));
  return fog;
}

void fragment() {
  if (weight < .002 || release >= 1.) discard;
  float d = bezel(local);
  float front = smoothstep(-.17,.20,depth);
  float clear = mix(smoothstep(-2.,1.5,d),1.,front)*room(local,d);
  if (clear < .001) discard;
  vec4 color;
  if (stroke < 7.) {
    color = silk(UV.y,cycle*TAU);
    color.rgb *= mix(.83,1.,front);
    color.a *= mix(.77,1.,front);
    // Keep the rules and golden wrist legible on the near arc.
    float text = smoothstep(28.,51.,local.y)*(1.-smoothstep(149.,174.,local.y));
    float art = (1.-smoothstep(-10.,26.,local.y))*(1.-smoothstep(13.,32.,d));
    clear *= 1.-max(text,.75*art)*(1.-smoothstep(79.,125.,abs(local.x)));
  } else {
    color = undertow(d);
  }
  if (wandering) {
    int i = grip_at(local);
    float dive = immersion[i];
    float mask = texture(silhouettes,(local-field.xy)/field.zw).a;
    float along_arm = dot(local-roots[i].xy,roots[i].zw);
    float above = smoothstep(3.,29.,along_arm-46.*(1.-wakes[i].x));
    float visible_ink = mask*above*smoothstep(.07,.78,wakes[i].x)*(1.-smoothstep(.10,.65,dive));
    clear *= 1.-(stroke<7. ? .67 : .91)*visible_ink;
    if (stroke>=7. && dive>.0) {
      // Brief folds of ink at the rail. The underlying vapour and its
      // silk stay in card space, even when the hand changes location.
      float offset = i<2 ? local.y-roots[i].y+19. : local.x-roots[i].x;
      float veil = smoothstep(.0,.48,dive)*(1.-smoothstep(.62,.97,dive));
      float curl = cloud_at(local/vec2(104.,148.)+vec2(.0,cycle));
      float fold = d-7.+curl*19.+4.*sin(offset*.13+cycle*TAU);
      float rim = 1.-smoothstep(0.,5.,abs(fold-7.));
      float bank = (1.-smoothstep(3.,26.,abs(fold)))*(1.-smoothstep(8.,56.,abs(offset)));
      vec3 smoke_ink = mix(vec3(.035,.015,.075),vec3(.30,.15,.43),smoothstep(.06,.32,curl+.13*rim));
      color = over(color,vec4(smoke_ink,.77*bank*veil));
    }
  }
  COLOR = vec4(color.rgb,color.a*clear*weight*(1.-.42*nestled)*(1.-release));
}
