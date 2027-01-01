shader_type canvas_item;
render_mode unshaded;
#include "res://preview/frantic_escape/sandfront.gdshaderinc"

uniform vec2 grid;
uniform sampler2D print_tex : source_color, filter_linear, repeat_disable;
uniform vec2 target;
uniform float arc;
varying vec4 shade;
varying float mist;

// Follow the same quadratic bend as a discard. Age is local to each
// piece, so the last glints trace the leading edge into the pile.
void vertex() {
  float i=float(INSTANCE_ID);
  vec2 cell=vec2(mod(i,grid.x),floor(i/grid.x));
  vec3 dice=vec3(hash21(cell+.2),hash21(cell+3.1),hash21(cell+15.3));
  vec2 p=3.*(cell+dice.xy-grid*.5);
  vec4 sample_ink=textureLod(print_tex,p/bounds+.5,0.);
  vec3 color=sample_ink.rgb/max(sample_ink.a,.001);
  float metal=tread(p,color);
  float release=loose_at(p,metal);
  float life=age-release;
  float angle=6.283185*dice.z;
  vec2 dir=vec2(cos(angle),sin(angle));
  vec2 point=vec2(0.);
  shade=vec4(0.);
  mist=0.;
  if (sample_ink.a>.06 && life>-.016) {
    float dust=hash21(cell+38.);
    float size=hash21(cell+.903);
    float band=hash21(cell+66.6);
    // Grains first travel upstream in the wake of the impact. Wait for
    // that gust to lose speed before curving towards the discard pile.
    float lane=floor(band*3.)-1.;
    float launch=max(release+.165,.443+.162*dice.y)+.021*lane;
    float arrival=max(launch+.39,.901+.207*dice.y+.097*metal+.034*dice.x);
    float u=clamp((age-launch)/(arrival-launch),0.,1.);
    float pull=u*(.08+u*(1.96-1.04*u));
    float gust=sin(PI*u);
    float back=clamp(life/.253,0.,1.);
    float impulse=1.-pow(1.-back,2.);
    float fan=sin(PI*back*.83);
    vec2 sideways=vec2(-kick_axis.y,kick_axis.x);
    vec2 wind=-kick_axis*(128.+126.*dust)*impulse;
    wind+=sideways*(48.*(band-.5)-27.*size)*fan;
    wind+=dir*(8.+28.*size)*fan;
    vec2 start=card_at(p,release)+wind;
    // Keep the debris streak broad at first, then comb it into three
    // strands. They share the destination but enter at different times.
    float gather=smoothstep(.10,.42,life);
    vec2 turn_at=-kick_axis*(149.+62.*dust)+vec2(0.,-43.-41.*size);
    start=mix(start,turn_at,.83*gather);
    vec2 path=mix(start,target,pull)-vec2(0.,2.*arc*pull*(1.-pull));
    vec2 tangent=normalize(target-start-vec2(0.,2.*arc*(1.-2.*pull)));
    vec2 turn=vec2(-tangent.y,tangent.x);
    float halo=pow(dust,3.);
    float y=lane*49.+47.*sin(6.5*pull+lane*1.85)+(dice.x-.5)*(14.+139.*halo);
    y+=13.*sin(17.*pull+lane*2.+4.*dice.x);
    vec2 stream=turn*y*gust+tangent*(dice.z-.5)*(52.+106.*halo)*gust;
    vec2 v=normalize(mix(-kick_axis+.21*dir,tangent,smoothstep(0.,.24,u))+.001);
    float landing=smoothstep(.51,.95,pull);
    float r=(.54+1.09*size)*(1.-.35*pull+.71*landing);
    float stretch=1.+gust*(.62+1.68*dust)+1.52*landing+1.43*fan*(1.-back);
    float alpha=sample_ink.a*smoothstep(-.016,.018,life)*(1.-smoothstep(.976,1.,u));
    alpha*=1.-smoothstep(.07,.42,u)*(.47+.23*halo)*(1.-.89*landing);
    vec3 grain=mineral(.15+.77*hash21(cell+71.));
    grain=mix(grain,vec3(1.,.87,.48),.65*gust*(1.-abs(lane))*size);
    grain=mix(grain,vec3(1.,.92,.59),.72*metal);
    grain=mix(grain,vec3(1.,.935,.65),landing*(.14+.82*size));
    vec3 tint=mix(color,grain,smoothstep(-.015,.08,life));
    if(dust>.952) {
      mist=1.;
      r=11.+16.*size;
      stretch=1.72;
      tint=mix(vec3(.50,.258,.093),vec3(.93,.715,.40),band);
      alpha*=.128*max(gust,fan);
    } else if(size>.946) {
      tint=mix(tint,vec3(1.,.89,.49),.83);
      r*=1.21;
    }
    float spin=sin(i*2.53+life*13.);
    point=path+stream;
    point+=r*(v*VERTEX.x*stretch+vec2(-v.y,v.x)*VERTEX.y*(.66+.23*spin));
    // At the pile, a little grit bounces off the lip before falling in.
    if(age>=arrival && band<.024 && dust<.94 && metal < .5) {
      float hit=(age-arrival)/.20;
      vec2 puff=vec2(53.*cos(angle),-30.-47.*size);
      point=target+sin(PI*min(hit,1.))*puff + VERTEX*(1.+size);
      alpha=.92*(1.-smoothstep(.0,1.,hit))*sample_ink.a;
    }
    shade=vec4(tint,alpha);
  }
  VERTEX=point;
}

void fragment() {
  vec2 q=UV*2.-1.;
  float d=dot(q,q);
  float a=1.-smoothstep(.37,1.12,d);
  if(mist>.5) a=pow(max(0.,1.-d),2.);
  COLOR=vec4(shade.rgb,shade.a*a);
}
