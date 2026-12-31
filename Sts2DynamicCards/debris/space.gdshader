shader_type canvas_item;
render_mode unshaded;

// The full-resolution local print is the base pass. Extra triangles cover
// only the original silhouettes of lifted pieces. Their UVs sample adjacent
// faces of the same rock or band of sky, never another copy of the object.
uniform sampler2D painting : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 state; // x = phase, y = heat
uniform float speed;
uniform vec2 drift;
varying flat int part;
varying vec2 px;
varying vec2 local;

void vertex() {
  part = int(floor(UV.x*.5))-1;
  px = (UV-vec2(2.*float(part+1),0.))*vec2(1000.,760.);
  vec2 center = vec2(0.,-73.);
  vec2 sway = vec2(sin(.44*state.x),cos(.39*state.x))*.51-drift*.52;
  local = center+(VERTEX-center)*1.014+sway;
  VERTEX = local;
}

vec2 under(vec2 p,int id) {
  if (id==7) { // Screw, on the large charcoal boulder.
    if (p.x<138. && p.y<432.) return vec2(81.,375.)+(p-vec2(114.,412.))*.42;
    return vec2(292.,618.)+(p-vec2(193.,480.))*.48;
  }
  if (id==6) { // Bent pipe. Its top crosses from the rocks to open space.
    if (p.x<369. && p.y<467.) return vec2(282.,405.)+(p-vec2(335.,443.))*.38;
    if (p.y<.48*p.x+269.) return vec2(473.,455.)+(p-vec2(427.,472.))*.15;
    return vec2(360.,635.)+(p-vec2(430.,547.))*.37;
  }
  if (id==5) return vec2(756.,355.)+(p-vec2(739.,445.))*vec2(.71,.56);
  if (id==4) {
    if (p.x>820. && p.y<641.) return vec2(924.,607.)+(p-vec2(845.,613.))*.5;
    if (p.x<820. && p.y<640.) return vec2(720.,603.)+(p-vec2(782.,598.))*.4;
    return vec2(843.,723.)+(p-vec2(825.,677.))*.53;
  }
  if (id==3) return vec2(516.,441.)+(p-vec2(547.,464.))*.19;
  if (id==2) return p-vec2(0.,57.);
  if (id==1) return vec2(778.,335.)+(p-vec2(922.,354.))*.66;
  if (id==0) return vec2(621.,534.)+(p-vec2(618.,586.))*.48;
  if (id==8) return p+vec2(-24.,-28.);
  if (id==9) return vec2(530.,606.)+(p-vec2(563.,575.))*.33;
  if (id==10) return p-vec2(22.,7.);
  if (id==11) return p-vec2(24.,26.);
  if (id==12) return p-vec2(0.,32.);
  if (id==13) return p-vec2(31.,0.);
  if (id==14) return p-vec2(23.,6.);
  if (id==15) return p+vec2(27.,18.);
  if (id==16) return p+vec2(-22.,18.);
  return p-vec2(37.,5.);
}

void fragment() {
  if (abs(local.x)>125. || abs(local.y+73.)>95.) discard;
  vec2 source = part<0 ? px : under(px,part);
  vec3 base = texture(painting,source/vec2(1000.,760.)).rgb;
  float rim = smoothstep(.66,.97,base.r)*smoothstep(.29,.68,base.r-base.b);
  base += vec3(.1,.39,.14)*rim*state.y;
  base += vec3(.058,.016,.003)*speed;
  COLOR = vec4(base,COLOR.a);
}
