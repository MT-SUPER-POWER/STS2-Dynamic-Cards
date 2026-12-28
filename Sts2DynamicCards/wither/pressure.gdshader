shader_type canvas_item;
render_mode unshaded;

uniform sampler2D card : hint_screen_texture, repeat_disable, filter_linear;
uniform float phase; // start of the squeeze, held at the same time for both hands
uniform float focus;
uniform float strike;
uniform int form_index;
uniform bool frame_only;
const float draw_age = .96;
const float upgrade = 2.;
const int previous = 0;
#include "clasp_pose.gdshaderinc"

varying vec2 paper;
varying flat vec4 upper;
varying flat vec4 lower;
varying flat vec2 inward;
varying flat vec2 down;
varying flat float side;

void vertex() {
  side = sign(VERTEX.x);
  // The inner edge of each margin is positive on both hands.
  paper = vec2(145.-abs(VERTEX.x),VERTEX.y);
  mat4 screen_basis = CANVAS_MATRIX * MODEL_MATRIX;
  inward = -side * screen_basis[0].xy;
  down = screen_basis[1].xy;
  float beat = form_index == 1 ? .417 : .451;
  float t = phase + beat;
  Grasp held = grasp_at(side,t,beat);
  upper = vec4(impact_point(held,side,0,t,beat), impact_point(held,side,1,t,beat));
  lower = vec4(impact_point(held,side,2,t,beat), impact_point(held,side,3,t,beat));
}

// A tapering fault runs through a sequence of uneven bends. Its dark
// opening and the cut face catch different amounts of light.
vec3 split_line(vec2 p, vec2 end, float kink, float opening, float progress, float aa) {
  float u = dot(p,end) / dot(end,end);
  vec2 axis = normalize(end);
  float v = dot(p,vec2(-axis.y,axis.x));
  float zig = 5.*u - 11.*max(.0,u-.19) + 16.*max(.0,u-.41)
    - 21.*max(.0,u-.53) + 14.*max(.0,u-.72);
  float d = v - kink*zig;
  float extent = (1.-smoothstep(progress-.15,progress,u))*smoothstep(-.08,.04,u)*smoothstep(.0,.1,progress);
  float width = opening*(1.1-.81*clamp(u,.0,1.));
  float cut = 1.-smoothstep(.1*width,width+aa,abs(d));
  float edge = 1.-smoothstep(.0,.69*width+aa,abs(d-width));
  return vec3(cut,edge,sign(d)*max(.0,1.-abs(d)*.16))*extent;
}

void fragment() {
  float grade = float(form_index);
  float bone_stage = min(1.,grade);
  float broken = max(.0,grade-1.);
  // Keep the title, central illustration and text out of the displacement.
  float limit = frame_only ? 19.5 : mix(72.,22.5,smoothstep(-3.,40.,paper.y));
  float bounds = envelope(paper.x,-17.,-9.,limit-5.,limit)
               * envelope(paper.y,-152.,-138.,170.,193.);
  if (bounds < .001) { discard; }
  float aa = clamp(length(fwidth(paper))*.48,.34,1.2);
  float release = 1.-smoothstep(.875,1.10,strike);
  float repeat_hit = (bone_stage-broken)*envelope(strike,.59,.686,.706,.85);
  float bite = envelope(strike,.328,.442,.526,.715);
  float load = (.81+.19*bite+.32*repeat_hit)*release;
  float dent = .0;
  float core = .0;
  float ridge = .0;
  float groove = .0;
  float nick = .0;
  float split = .0;
  float lip = .0;
  float shear = .0;
  float trough = .0;
  float facet = .0;
  vec2 pull = vec2(.0);
  for (int i = 0; i<4; ++i) {
    vec2 tip = i == 0 ? upper.xy : (i == 1 ? upper.zw : (i == 2 ? lower.xy : lower.zw));
    // With custom art disabled, leave the reskinned illustration untouched
    // and keep the impression where the nail crosses the bevel.
    if (frame_only) { tip.x = min(tip.x,12.); }
    float j = float(i);
    float age = strike - .323 - abs(j-1.4)*.019;
    float pressure = smoothstep(.0,.103,age);
    vec2 q = paper - tip;
    float tilt = .22 + .084*j;
    // Leave a short, bevelled scratch even when the print is shallow.
    float len = 11.+grade*4.+j*.83;
    float line = q.x-2.7 + tilt*q.y + .49*abs(q.y*.33);
    float edge = envelope(q.y,-len,-.55*len,2.,6.+grade)*pressure;
    float w = (1.15+.53*grade)*(.54+.46*smoothstep(-len,.0,q.y));
    groove = max(groove,edge*(1.-smoothstep(.11*w,w+aa,abs(line))));
    nick = max(nick,edge*(1.-smoothstep(.0,w*.7+aa,abs(line-w))));
    if (form_index == 0) { continue; }

    // The paper buckles into a shallow angular bowl under each nail.
    // Its lower wall catches light while the upper wall and floor darken.
    vec2 v = q - vec2(2.4,3.1);
    float sway = (i==0 || i==3 ? -.28 : .23)*side;
    vec2 n = turn(v, sway-.09*j) / vec2(12.1+broken*6.7,8.6+broken*3.6);
    n.x += .19*n.y;
    n.y += .23*abs(n.x+.11*j);
    float near_wall = n.x*.93+n.y*.44;
    float far_wall = n.x*.75-n.y*.69;
    float r = max(abs(n.y),max(abs(near_wall),abs(far_wall)));
    float basin = (1.-smoothstep(.31,1.29,r))*pressure;
    float pushed = (1.-smoothstep(.0,1.97,r))*pressure;
    if (pushed>dent) {
      dent = pushed;
      pull = (v*.30 - vec2(2.9+broken*2.6,2.1+1.2*broken))*pushed;
      float face = abs(n.y) >= max(abs(near_wall),abs(far_wall)) ? sign(n.y) :
        (abs(near_wall)>abs(far_wall) ? .56*sign(near_wall) : -.74*sign(far_wall));
      facet = face * envelope(r,.29,.52,.88,1.18) * pressure;
    }
    core = max(core,basin * (.78-.33*clamp(n.y-.33*n.x,-1.,1.)));
    trough = max(trough,pressure*(1.-smoothstep(.31,.65,r)));
    float rim = 1.-smoothstep(.0,.115+aa*.06,abs(r-.92));
    ridge = max(ridge,rim*pressure*clamp(n.y+.54*n.x,.0,1.));

    // The middle tier opens just a few hairlines on the second squeeze.
    // At +2 cracks cross the rail and fork off the original pressure points.
    float reach = smoothstep(.042,.225,age);
    float sign_y = mod(j,2.)<.5 ? -1. : 1.;
    float scale = (.47+.53*broken)*(.87+.09*mod(j*3.,4.));
    float spread = i==0 || i==3 ? 29. : 9.;
    vec2 axis = side<.0 ? vec2(35.-j*2.,sign_y*spread) : vec2(6.-j*3.,sign_y*(36.+j*3.));
    float width = .71+broken*1.16;
    vec3 fault = split_line(q,axis*scale,sign_y*(1.38+1.04*broken),width,reach,aa);
    fault *= form_index==1 ? (.30+.52*smoothstep(.24,.385,age)) : 1.;
    if (form_index == 2) {
      vec2 fork = axis*scale*.41 + normalize(vec2(-axis.y,axis.x))*sign_y*(-.90);
      vec2 spur = side<.0 ? vec2(22.-j*3.,-sign_y*15.) : vec2(-15.,sign_y*13.);
      vec3 branch = split_line(q-fork,spur,-sign_y*2.,1.04,smoothstep(.105,.28,age),aa);
      vec3 outwards = split_line(q,vec2(-23.,-sign_y*17.),-1.83,1.44,reach,aa);
      fault.xy = max(fault.xy,max(branch.xy,outwards.xy));
      fault.z += branch.z*.65 + outwards.z;
      // Each tray of chips breaks free along a connecting fault between
      // two nails. Its timing lags the radial fractures.
      if (i<3) {
        vec2 next = i==0 ? upper.zw : (i==1 ? lower.xy : lower.zw);
        vec3 seam = split_line(q-vec2(6.,0.),next-tip,sign_y*3.9,2.25,
          smoothstep(.125,.304,age),aa);
        fault.xy = max(fault.xy,seam.xy);
        fault.z += seam.z;
      }
    }
    split = max(split,fault.x);
    lip = max(lip,fault.y);
    shear += fault.z;
  }
  // Displace the entire bevel into the card as well as the smaller pits.
  // The two bent edges give the depression a silhouette at hand scale.
  float center = (upper.y+lower.w)*.5;
  float fold = 1.-smoothstep(.0,59.+broken*13.,abs(paper.y-center));
  fold *= envelope(paper.x,-16.,.0,12.,43.) * bone_stage * smoothstep(.339,.453,strike);
  pull.x -= fold*(5.6+5.2*broken);
  float value = max(max(groove,nick),max(max(dent,fold),max(split,lip)));
  if (value < .001) { discard; }
  vec2 offset = (pull + vec2(.96,-1.54)*shear)*load*bounds;
  vec2 shift = (inward*offset.x + down*offset.y)*SCREEN_PIXEL_SIZE;
  vec3 original = texture(card,SCREEN_UV + shift).rgb;
  vec3 c = original * (1.-clamp((core+.21*dent+.22*fold)*load,.0,.93));
  c = mix(c,vec3(.047,.013,.052),trough*.71);
  c += vec3(.44,.36,.26)*(ridge + .47*facet)*load;
  c += vec3(.12,.095,.078)*shear*load;
  c += vec3(.69,.534,.36)*max(lip*.92,nick)*release;
  float fissure = max(split,groove);
  c = mix(c,vec3(.036,.011,.048),fissure*.96);
  c += vec3(.49,.016,.142)*fissure*(bite+repeat_hit)*(.15+.28*grade);
  COLOR = vec4(c, bounds*release);
}
