shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float upgrade;
uniform float draw_age;
uniform float strike;
uniform float focus;
uniform int form_index;
uniform int previous;
uniform sampler2D flesh_map : source_color, filter_linear, repeat_disable;
uniform sampler2D bone : source_color, filter_linear, repeat_disable;
uniform sampler2D talon : source_color, filter_linear, repeat_disable;

#include "clasp_pose.gdshaderinc"

// Paint order matches Part in Sts2DynamicCardsCode/wither/wither_grip.gd.
const int VEIN = 0;
const int CONTACT = 1;
const int SHADOW = 2;
const int WRIST = 3;
const int PALM = 4;
const int DIGIT = 5;
const int SPARK = 6;
const int CHIP = 7;
const int SHARD = 8;
const vec3 COLD = vec3(.49,.92,.87);
const vec3 HOT = vec3(.94,.038,.39);
varying flat int part;
varying vec4 surface; // signed edge, along, radius, form
varying vec4 ink;
varying vec4 maps;

// The abrasion opens on the rail before the tips land. Keep the groove
// behind the moving nail as it slides downward, then let it close.
vec2 contact_mark(Grasp g, Finger f, float side, vec2 strip, out vec4 color) {
  // A planted mark takes over from the travelling contact glimmer.
  float resting = 1.-envelope(strike,.26,.37,.93,1.10);
  float pin = clamp(f.contact,0.,1.) * (1.-g.step);
  float u = strip.y;
  vec2 p = f.tip + vec2(1.,2.);
  p.y -= u*6.;
  p.x += u*3.;
  p.x = min(p.x,16.+24.*(1.-smoothstep(-31.,7.,p.y+g.y)));
  p.x += strip.x*1.7*(1.-u*.82);
  float alpha = (.16 + .19*g.heat + .18*focus)*pin*resting;
  color = vec4(mix(COLD,HOT,.14+.36*g.form),alpha*(1.-u*u));
  return rail(p,g,side);
}

// Dust at arrival and upgrade. Turn-end debris comes from the dents below.
vec2 fleck(Grasp g, float side, int i, vec2 local, out vec4 color) {
  float index = float(i);
  float h = fract(index*.618+side*.13);
  float k = fract(index*.2741+.16);
  float t = -1.;
  if (draw_age < .94) {
    t = (draw_age-.19-.11*side-k*.13)/.42;
  } else if (upgrade < 1.28) {
    t = (upgrade-.24-k*.45)/.54;
  }
  if (t<=0. || t>=1. || index>10.+7.*g.form) {
    color = vec4(0.);
    return vec2(0.);
  }
  float digit = mod(index,4.)-1.5;
  vec2 p = vec2(145.,g.y+digit*18.);
  p += vec2(t*(19.+h*53.),t*(-55.*k-21.) + 89.*t*t);
  float size = (.9+2.1*k)*sin(PI*t);
  vec2 facet = vec2(local.x*.48*cos(t*5.+index),local.y*2.-1.);
  p += turn(facet*size, index + t*3.);
  color = vec4(mix(COLD,HOT,step(.47,h)),sin(t*PI));
  return p*vec2(side,1.);
}

// Chips from the gilded lip and the grey stock have a lit face and a dark
// underside. Launch from a fixed nail impression, never from the rising hand.
vec2 shard(float rail_side, int index, vec2 local, out vec4 color) {
  color = vec4(0.);
  if (form_index==0 || strike<.37 || strike>=1.1 || (form_index==1 && index>=5)) {
    return vec2(0.);
  }
  float i = float(index);
  float k = fract(i*.618034+.188*rail_side);
  float h = fract(i*.3073+.621*rail_side);
  float r = fract(i*.4321-.473*rail_side);
  float beat = form_index==1 ? .417 : .451;
  float dt = strike - .375 - .118*h;
  if (form_index==1 && index>=2) { dt -= .264; }
  float life = dt/(.29+.26*r);
  if (life<.0 || life>=1.) { return vec2(0.); }
  float time = phase - strike + beat;
  Grasp held = grasp_at(rail_side,time,beat);
  vec2 hit = impact_point(held,rail_side,index%4,time,beat);
  float direction = rail_side < .0 && k<.28 ? -.44 : 1.;
  vec2 p = vec2(145.-hit.x,hit.y);
  p += vec2(direction*(96.+157.*r),-55.-208.*k)*dt + vec2(0.,426.)*dt*dt;
  float size = (1.75+4.64*h) * (form_index==1 ? .55 : 1.);
  float spin = sin(life*8.+i);
  vec2 corner = vec2(local.x,local.y*2.-1.);
  corner.x *= (.29+.47*abs(spin))*(1.-.36*corner.y);
  corner.y += corner.x*(.55-r);
  float opacity = envelope(life,.0,.12,.58,1.) * (1.-smoothstep(188.,205.,p.x));
  // Leave room for the largest spinning corner before the description.
  opacity *= 1.-smoothstep(22.,33.,p.y)*(1.-smoothstep(124.,133.,p.x));
  float gold = step(hit.y>36. ? .67 : .21,k);
  vec3 pigment = mix(vec3(.45,.42,.475),vec3(.85,.698,.435),gold);
  color = vec4(pigment*(.77+.42*spin),opacity);
  p += turn(corner*size, i + life*(3.+k*6.));
  return vec2(p.x*rail_side,p.y);
}

void vertex() {
  part = int(CUSTOM0.x);
  float side = CUSTOM0.y;
  int digit = int(CUSTOM0.z);
  int row = int(CUSTOM0.w);
  vec2 local = VERTEX;
  maps = CUSTOM1;
  Grasp g = grasp(side);
  float heat = g.heat*.63 + g.squeeze + .27*focus;
  surface = vec4(local,1.,g.form);
  vec4 color = vec4(1.);
  if (part == VEIN) {
    float rank = CUSTOM1.z;
    float hook = float(digit);
    float depth = .17 + wear(.26+UV.y*.50)*.57 + .048*heat;
    float grow = smoothstep(.0,.18,depth-rank-UV.y*(.18+.20*hook));
    float current = pow(max(.0,cos(phase*2.92+UV.y*5.+rank*5.+side)),6.);
    float swell = .83+.067*current + .11*g.squeeze;
    float spark = envelope(upgrade-UV.y*.57,.0,.12,.2,.45);
    vec2 outward = vec2(smoothstep(90.,150.,local.x),sign(local.y)*smoothstep(160.,214.,abs(local.y)));
    float curl = sin(phase*2.17+rank*9.+side)*1.56 + 5.*g.wind - 4.5*g.squeeze;
    local += outward*hook*curl*UV.y*UV.y;
    VERTEX = (local+CUSTOM1.xy*grow*swell) * vec2(side,1.);
    surface = vec4(UV,CUSTOM1.w,hook);
    color = vec4(vec3(.12+.26*current+.49*spark+.33*g.squeeze),g.arrival*grow);
  } else if (part == CHIP) {
    VERTEX = fleck(g,side,digit,local,color);
  } else if (part == SHARD) {
    VERTEX = shard(side,digit,local,color);
  } else {
    float light = .89 + .18*heat;
    float opacity = g.arrival;
    if (part == WRIST) {
      int slot = row*2 + int(local.x>.0);
      vec2 p = wither_wrist_raw(slot,g.wrist);
      p.x += (g.wrist.x+29.) * (1.-smoothstep(1.,4.,float(row))) * step(1.,float(row));
      VERTEX = rail(p,g,side);
      opacity *= 1. - smoothstep(.69,1.03,local.y);
      surface.w = wear(.12+.12*(1.-local.y));
      light *= .76+.26*(1.-local.y);
    } else {
      int which = part == PALM ? row : digit;
      Finger f = finger_pose(g,side,which);
      if (part == PALM) {
        VERTEX = rail(local.x<.0 ? f.base : f.knuckle,g,side);
        surface.w = wear(.25);
        opacity *= 1.-smoothstep(.35,1.7,surface.w);
        light *= .82;
      } else if (part == CONTACT) {
        VERTEX = contact_mark(g,f,side,local,color);
      } else if (part == SPARK) {
        float delay = .021*float(digit) + (side>.0 ? .015 : .0);
        float flash = envelope(strike-delay,.34,.39,.412,.51)*(.35+.23*g.form);
        flash += (1.-abs(g.form-1.))*.61*envelope(strike-delay,.603,.65,.67,.745);
        flash += envelope(draw_age-delay-(side>.0 ? .135 : .0),.18,.31,.33,.46);
        flash += .59*envelope(upgrade-.045*float(digit),.56,.72,.73,.91);
        float radius = (5.+2.7*g.form)*flash;
        vec2 offset = vec2(local.x,local.y*2.-1.);
        VERTEX = rail(f.tip + turn(offset*vec2(.62,1.12),.33)*radius,g,side);
        color = vec4(mix(COLD,HOT,g.form*.5),flash);
      } else {
        float width;
        vec2 p = finger_edge(f,digit,row,local.x,part==SHADOW,width);
        VERTEX = rail(p,g,side);
        surface.z = width;
        surface.w = wear(.21+.132*WITHER_PROFILE[row]+.047*float(digit));
        if (part == SHADOW) {
          color = vec4(WITHER_SHADE, (.37+.34*f.contact)*g.arrival * smoothstep(-9.,4.,p.x));
        } else {
          light *= .82 + .30*smoothstep(.02,.43,local.y);
          light += .17*f.contact*smoothstep(.65,.98,local.y);
        }
      }
    }
    if (part == DIGIT || part == WRIST || part == PALM) {
      color = vec4(vec3(light) + heat*vec3(.115,.032,.038),opacity);
    }
  }
  ink = color * COLOR;
}

vec3 sample_ink(sampler2D art, vec2 uv) {
  vec2 dx = dFdx(uv)*.25;
  vec2 dy = dFdy(uv)*.25;
  return .25*(texture(art,uv-dx-dy).rgb+texture(art,uv-dx+dy).rgb
    +texture(art,uv+dx-dy).rgb+texture(art,uv+dx+dy).rgb);
}

void fragment() {
  vec4 color = ink;
  float edge = surface.x;
  if (part == VEIN) {
    float pulse = ink.r;
    float t = surface.y;
    float joint = surface.z;
    float hook = surface.w;
    float plane = edge + .56*(1.-joint) - .16*sin(t*16.);
    float bevel = smoothstep(.08,.16,plane);
    vec3 ridge = mix(vec3(.047,.036,.096),vec3(.124,.26,.33),bevel);
    ridge += step(.52,plane)*vec3(.17,.26,.23);
    ridge *= (.87 + .53*pulse) * (.52 + .48*hook);
    float split = (1.-smoothstep(.0,.09,abs(joint-.915+edge*.053)))*(1.-smoothstep(.57,.83,t));
    ridge *= 1.-.69*split;
    ridge = mix(ridge,vec3(.04,.055,.082),smoothstep(.74,.92,edge));
    ridge = mix(ridge,HOT*(.49+.46*pulse),1.-smoothstep(-.93,-.58,edge));
    color.rgb = ridge + COLD*pulse*step(.27,plane)*(.38+.41*joint);
    color.a *= .54 + .41*hook;
  } else if (part == CONTACT) {
    color.rgb = mix(vec3(.12,.015,.067),color.rgb,smoothstep(-.24,.17,edge));
    color.rgb += vec3(.62,.58,.29)*(1.-smoothstep(.0,.34,abs(edge-.23)));
    color.a *= 1.-smoothstep(.59,1.,abs(edge));
  } else if (part == SHADOW) {
    color.a *= (1.-smoothstep(.52,1.,abs(edge))) * (1.-smoothstep(.89,1.,surface.y));
  } else if (part == SHARD) {
    vec2 uv = vec2(edge,surface.y*2.-1.);
    float chip = abs(uv.x-.25*uv.y) + .53*abs(uv.y);
    color.a *= 1.-smoothstep(.94,1.14,chip);
    color.rgb *= .48+.63*step(.14,uv.x-uv.y*.76);
    color.rgb += vec3(.39,.325,.20)*step(.76,chip)*step(uv.y,.1);
    color.rgb = mix(color.rgb,vec3(.105,.039,.104),smoothstep(.68,.97,uv.y));
  } else if (part == SPARK) {
    vec2 uv = vec2(edge,surface.y*2.-1.);
    float reach = length(uv);
    float glint = 1.-smoothstep(.0,.29,abs(uv.x)+abs(uv.y)*.37);
    color.rgb += vec3(.81,.64,.58)*glint;
    color.a *= (1.-smoothstep(.0,1.,reach))*(.68+.64*glint);
  } else if (part == WRIST || part == DIGIT || part == PALM) {
    float form = surface.w;
    vec2 mid = part == DIGIT ? maps.xy : UV;
    vec2 tip = part == DIGIT ? maps.zw : UV;
    vec3 skin;
    if (form <= .0) {
      skin = sample_ink(flesh_map,UV);
    } else if (form >= 2.) {
      skin = sample_ink(talon,tip);
    } else {
      skin = sample_ink(bone,mid);
      if (form < 1.) {
        skin = mix(sample_ink(flesh_map,UV),skin,form);
      } else if (form > 1.) {
        skin = mix(skin,sample_ink(talon,tip),form-1.);
      }
      skin += vec3(.7,.29,.43)*sin(fract(form)*PI);
    }
    if (part != PALM) {
      float w = part == WRIST ? 9. : surface.z;
      float d = (1.-abs(edge))*(w+1.2);
      vec3 rim = edge<.0 ? WITHER_SHADE : WITHER_RIM;
      if (part == WRIST) {
        rim = edge<.0 ? WITHER_RIM : WITHER_SHADE;
      }
      skin = mix(rim,skin,smoothstep(.39,1.46,d));
    }
    color.rgb *= skin;
  }
  COLOR = color;
}
