#include "res://Sts2DynamicCards/wither/wither_grip.gdshaderinc"
#include "timing.gdshaderinc"

// In local hand coordinates x=0 is the rail. Positive x reaches onto
// the card. The wrist turns behind the bevel and the thumb stays hidden.
struct Grasp {
  float y;
  float arrival;
  float step;
  float form;
  float wind;
  float squeeze;
  float heat;
  vec2 wrist;
};

struct Finger {
  vec2 base;
  vec2 knuckle;
  vec2 middle;
  vec2 distal;
  vec2 tip;
  float contact;
  float form;
};

float wear(float offset) {
  return mix(float(previous),float(form_index),smoothstep(offset-.09,offset+.09,upgrade));
}

Grasp grasp_at(float side, float time, float beat) {
  Grasp g;
  g.form = wear(.4);
  float at = draw_age - (side > 0. ? .135 : .0);
  g.arrival = smoothstep(0.,.29,at);
  // The hands creep in staggered steps. Loosen, move, close. On hover
  // both stop changing position while individual joints still flex.
  float freeze = clamp(beat-.26,.0,.48)*(1.-smoothstep(.74,1.12,beat));
  float clock = (time-freeze) * .34 + (side < .0 ? .46 : .93);
  float tick = floor(clock);
  float shift = smoothstep(.132,.346,fract(clock));
  float plant = mix(sin(2.31*tick),sin(2.31*(tick+1.)),shift);
  g.step = envelope(fract(clock),.02,.125,.29,.46) * (1.-focus);
  g.wind = envelope(beat,.0,.282,.315,.424);
  g.squeeze = clench(beat,g.form);
  g.step *= 1.-max(g.wind,g.squeeze);
  float lift = 1.-smoothstep(.055,.46,at);
  float roll = 6.*sin(time*2.4+side) + 5.*breath(time,g.form);
  float settle = 20.*lift - 5.*envelope(at,.24,.32,.36,.59);
  g.y = side*(61.+(22.*plant + roll)*(1.-focus)) + settle;
  g.y += (9.+g.form*5.)*g.squeeze - 6.*g.wind + 3.*recoil(beat);
  g.heat = envelope(upgrade,.03,.38,.59,1.1) + .5*envelope(at,.14,.36,.48,.79);
  float spread = 4.*g.step + 6.*g.wind - 3.*g.squeeze - 2.*focus;
  g.wrist = vec2(-31.-spread,-1.+2.2*sin(time*2.6 + side) - 3.*g.squeeze);
  return g;
}

Finger finger_at(Grasp g, float side, int digit, float time, float beat) {
  Finger f;
  float i = float(digit);
  float length_scale = WITHER_SIZES[digit];
  float delay = i*.032 + (side > .0 ? .135 : .0);
  float landed = smoothstep(.115,.35,draw_age-delay);
  // Echo the corresponding portrait finger just after it moves.
  float twitch = reflex(time - .075 - (side > .0 ? .046 : .0),digit,g.form);
  float squeeze = clench(beat-.012*abs(i-1.5),g.form);
  float loose = max(1.-landed, max(g.step,g.wind));
  float touch = min(1.,.42+.59*twitch + .28*focus)*(1.-loose);
  f.contact = mix(touch,1.,squeeze);
  f.form = wear(.49+i*.051);
  float fan = (i-1.5)*(17.6+1.85*f.form + 2.3*loose - 1.2*squeeze);
  float room = 1.-smoothstep(-36.,14.,g.y+fan);
  float lift = loose*(6.+1.8*i);
  float flex = sin(time*3.12 + side - i*1.68) * (1.-squeeze);
  f.base = g.wrist + vec2(.8,7.2)*i;
  f.knuckle = vec2(-18.5-abs(i-1.15)*2.5 + 5.4*room - 6.*loose + 3.*f.contact,
      fan + 1.9*flex - lift*.35);
  // Three projected phalanges. The last joint hooks down over the lip;
  // the skeletal nails get longer without gaining reach into the text.
  float angle = -.29 + (i-1.35)*(.115+.026*f.form) - .18*loose - .17*squeeze + .058*flex;
  float reach = .76 + .16*room + .09*f.contact - .095*g.step;
  f.middle = f.knuckle + turn(vec2(20.*length_scale*reach,0.), angle);
  float middle_angle = angle+.39+.12*twitch;
  f.distal = f.middle + turn(vec2(15.8*length_scale*reach,0.),middle_angle);
  // The nail hinges relative to the middle phalanx. Releasing the grip
  // can straighten that joint, but cannot lift the nail back over it.
  float flexion = .085+.12*twitch+.17*f.contact+.135*f.form+.30*squeeze;
  float nail_angle = clamp(middle_angle + mix(flexion,.065,loose),.055,1.27);
  float nail = mix(14.6,16.,min(1.,f.form)) + 8.7*max(.0,f.form-1.);
  f.tip = f.distal + turn(vec2(nail*length_scale,0.),nail_angle);
  // A single positive projection preserves the winding of both joints.
  // Independent per-joint offsets can turn a short distal segment inside out.
  float cap = 12.+room*(20.+7.*squeeze) - 5.*g.step;
  if (f.tip.x > cap) {
    float pivot = f.knuckle.x;
    f.knuckle.x -= (f.tip.x-cap)*.19;
    float projection = (cap-f.knuckle.x)/(f.tip.x-pivot);
    f.middle.x = f.knuckle.x + (f.middle.x-pivot)*projection;
    f.distal.x = f.knuckle.x + (f.distal.x-pivot)*projection;
    f.tip.x = cap;
  }
  return f;
}

Grasp grasp(float side) {
  return grasp_at(side,phase,strike);
}

Finger finger_pose(Grasp g, float side, int digit) {
  return finger_at(g,side,digit,phase,strike);
}

// Sample the pose at contact. Use this fixed point for the dent and the
// material it sheds, even after the fingers start sliding back up.
vec2 impact_point(Grasp planted, float side, int digit, float time, float beat) {
  Finger f = finger_at(planted,side,digit,time,beat);
  return vec2(f.tip.x,planted.y + f.tip.y);
}

vec2 rail(vec2 p, Grasp g, float side) {
  float unfold = g.arrival;
  p.x *= unfold;
  p.y = mix(p.y*.56,p.y,unfold);
  return wither_xform(p,side,g.y);
}

vec2 along_finger(Finger f, int row) {
  return wither_bone_sample(row,f.base,f.knuckle,f.middle,f.distal,f.tip);
}

vec2 finger_edge(Finger f, int digit, int row, float edge, bool shadow, out float width) {
  vec2 mid = along_finger(f,row);
  vec2 tangent = along_finger(f,min(12,row+1))-along_finger(f,max(0,row-1));
  vec2 n = vec2(tangent.y,-tangent.x)/max(.001,length(tangent));
  float form = wear(.21+.132*WITHER_PROFILE[row]+.047*float(digit));
  float radius = mix(wither_radius(0,row),wither_radius(1,row),min(1.,form));
  radius = mix(radius,wither_radius(2,row),max(0.,form-1.));
  width = radius*WITHER_SIZES[digit];
  float rim = (shadow ? 2. : 1.24) * min(1.,width);
  vec2 p = mid + n*edge*(width+rim);
  if (shadow) {
    p += vec2(3.,4.)*(1.3-.82*f.contact);
  }
  return p;
}
