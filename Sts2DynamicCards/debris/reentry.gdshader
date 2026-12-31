shader_type canvas_item;
render_mode unshaded;

uniform sampler2D painting : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 pose[18]; // center in card units, angle, radius
uniform bool gpu_idle = false;
uniform vec3 homes[18];
uniform float idle_variant;
uniform vec2 idle_drift;
uniform float idle_tumble;
uniform bool frame;
uniform vec2 state; // x = phase, y = heat
uniform float entry;
uniform float flight = -1.;
uniform vec2 heading;
uniform vec2 incoming;
uniform float tint;

varying flat float kind;
varying flat float wear;
varying flat float metal;
varying flat float light;
varying flat float plume;
varying vec2 point;
varying vec2 coord;
varying vec2 local;
varying vec2 surface;

float hash(vec2 p) {
  vec3 h = fract(p.xyx * vec3(.109, .1031, .0973));
  h += dot(h, h.yzx + 33.33);
  return fract((h.x + h.y) * h.z);
}

float noise(vec2 p) {
  vec2 f = fract(p);
  f = f*f*(3.-2.*f);
  vec2 i = floor(p);
  return mix(mix(hash(i), hash(i+vec2(1.,0.)),f.x),
             mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}

void vertex() {
  int idx = int(floor(UV.x * .5));
  float id = float(idx);
  vec4 body;
  if (gpu_idle && flight < .0) {
    vec3 base = homes[idx];
    float p_i = id * 4.13 + idle_variant;
    float sp = sin(p_i);
    float angle = state.x * (.82 + .26 * sp) + p_i + idle_tumble;
    bool speck = idx >= 8;
    float amp = speck ? 3.7 : 1.924;
    vec2 pos = base.xy + vec2(cos(angle), sin(angle * .81)) * amp + idle_drift * (speck ? 2.8 : 1.072);
    float b_spin;
    if (idx == 7) {
      b_spin = .105 * sin((state.x + idle_variant) * .93 + idle_tumble);
    } else if (speck) {
      b_spin = p_i + state.x * (.46 + .36 * sp) + idle_tumble * sp;
    } else {
      b_spin = .058 * sin(angle);
    }
    body = vec4(pos, b_spin, base.z);
  } else {
    body = pose[idx];
  }
  float seed = fract(id*.61803+.26);
  coord = UV - vec2(2.*id,0.);
  kind = coord.y < 1.5 ? 0. : (coord.y < 3.5 ? 1. : 2.);
  metal = !frame && idx == 7 ? 1. : 0.;
  bool chunk = !frame && idx < 8;
  float delay = metal>.5 ? .49 : (chunk ? .15+seed*.14 : .025+seed*.12);
  float finish = metal>.5 ? .89 : (chunk ? .49+seed*.17 : .20+seed*.19);
  wear = smoothstep(delay,finish,flight);
  float move = max(flight,0.);
  float ignite = smoothstep(.0,.16,move);
  vec2 dir = flight < 0. ? incoming : heading;
  vec2 side = vec2(-dir.y,dir.x);
  float initial_angle = body.z;
  if (move>0.) {
    if (metal>.5) {
      // The head comes towards the viewer before the last thread burns off.
      body.xy = mix(body.xy,vec2(-8.,21.),smoothstep(.0,.42,move));
      body.xy += dir*(8.*move+734.*pow(max(0.,move-.293),2.));
      body.z += move*(1.55+12.*move);
      body.w *= 1.+1.45*smoothstep(.02,.49,move);
    } else {
      float shear = smoothstep(.02,.68,move);
      float lag = smoothstep(.16,.68,move);
      vec2 wake = -dir*(104.+seed*255.)+side*(seed-.5)*84.;
      body.xy = mix(body.xy,wake,lag*.85)+side*(seed-.5)*move*24.;
      body.w *= 1.-.44*shear;
      body.z += (seed-.5)*14.*move;
    }
  }
  mat2 spin = mat2(vec2(cos(body.z),sin(body.z)),vec2(-sin(body.z),cos(body.z)));
  // Slightly stagger the pitch of the different faces under the top light.
  float pitch = sin(id*3.3+state.x*.91+body.z*.84);
  vec2 lean = vec2(1.,1.-(.027+.05*metal+.16*ignite)*pitch*pitch);
  local = spin * (VERTEX*lean);
  // Keep the erosion mask on the rotating surface. A hole cannot grow
  // closed just because the face turns away from the leading edge.
  float at_ignition = initial_angle;
  if (metal>.5) at_ignition += delay*(1.55+12.*delay);
  else at_ignition += (seed-.5)*14.*delay;
  vec2 axis = vec2(cos(at_ignition),sin(at_ignition));
  surface = mat2(axis,vec2(-axis.y,axis.x))*VERTEX;
  point = body.xy + local*body.w;
  light = .0;
  plume = max(entry*.75,ignite) * (1.-smoothstep(.32,.76,wear));
  if (coord.y>7.5) {
    kind = 4.;
    coord = 2.*VERTEX-1.;
    light = smoothstep(.24,.51,move) * (1.-smoothstep(.48,.96,wear));
    float width = body.w*1.73;
    point = body.xy+side*coord.x*width+dir*coord.y*width;
    if (light < .001) point = body.xy;
  } else if (kind == 1. && frame && flight<.0) {
    // Warm reflection on the rim nearest the passing screw or rock.
    kind = 3.;
    coord = 2.*VERTEX-1.;
    point = body.xy + coord*(body.w*2.+13.);
    light = clamp(body.w*.07,.0,1.);
  } else if (kind > 1.5) {
    float edge = step(6.,coord.y);
    vec2 normal = spin*normalize(coord-vec2(.5,4.5+edge*2.));
    light = max(.0,dot(normal,mix(vec2(.37,-.93),dir,ignite)));
    // A fine hot lip on the leading edge, never a uniform outline.
    point += normal*(edge-.66)*clamp(.074*body.w,.58,2.35)*(1.+state.y*.6);
    coord = vec2(edge,0.);
  } else if (kind > .5) {
    coord = VERTEX;
    float width = body.w*(metal>.5 ? .66 : .72);
    float len = (1.8+seed*1.6+1.7*ignite)*min(56.,body.w);
    point = body.xy + side*(coord.x-.5)*2.45*width + dir*(.35*width-coord.y*len);
    if (plume < .001) point = body.xy;
  }
  if (wear >= 1. || body.w < .001) point = vec2(0.);
  VERTEX = point;
}

void fragment() {
  if (!frame && flight < 0. && (abs(point.x)>125. || abs(point.y+73.)>95.)) discard;
  vec4 ink = vec4(0.);
  float phase = state.x;
  float heat = state.y;
  float hot = heat + .18*tint;
  vec3 fire = vec3(1.,.295+.23*hot,.038);
  if (kind > 3.5) {
    // A bow of compressed air hugs the tumbling head. Its sides stream
    // backwards and cool, leaving a soft envelope around the last metal.
    float shock = coord.y-.37+1.67*coord.x*coord.x;
    float bow = abs(shock+.03*noise(vec2(coord.x*21.,phase*32.)));
    float gleam = exp(-39.*bow);
    float power = .78*exp(-8.*bow)+.6*exp(-3.8*dot(coord,coord));
    float fade = 1.-smoothstep(.29,1.,length(coord));
    vec3 plasma = mix(vec3(1.,.158,.01),vec3(1.,.96,.45),gleam);
    ink = vec4(plasma,power*fade*light*.91);
  } else if (kind > 2.5) {
    vec2 edge = abs(point)-vec2(140.,201.);
    float d = max(edge.x,edge.y);
    float bounce = (1.-smoothstep(.0,9.,abs(d)))*.65+exp(-.12*abs(d))*.33;
    ink = vec4(fire,light*bounce*exp(-3.5*dot(coord,coord))*(.36+.56*heat));
  } else if (kind < .5) {
    vec3 base = texture(painting,coord).rgb;
    // Pick up the painted orange ledges without tinting the dark facets.
    float lip = smoothstep(.66,.97,base.r)*smoothstep(.29,.65,base.r-base.b);
    base += vec3(.10,.37,.12)*lip*heat;
    float spec = 1.-smoothstep(.015,.15,abs(local.x+.35*local.y-.95*sin(phase*1.6)));
    base += vec3(.36,.30,.16)*metal*spec*smoothstep(.28,.84,base.g);
    base += vec3(.13,.032,.002)*hot*max(.0,.5-local.y);
    if (frame) base = mix(base,vec3(.19,.102,.103),.43);
    ink = vec4(base,1.);
  } else if (kind > 1.5) {
    float bright = light * (1.-.58*coord.x);
    ink = vec4(mix(vec3(.95,.175,.02),vec3(1.,.93,.57),bright*hot),bright*(.46+.72*heat));
  } else {
    // Flame tongues are convected down the wake, away from the hot face.
    float t = coord.y;
    float x = coord.x*2.-1.;
    vec2 q = vec2(x*4.,t*5.-phase*18.);
    float flicker = noise(q)+.42*noise(2.9*q);
    float plume_width = (1.-t)*(.54+.36*flicker);
    float f = abs(x+.11*sin(q.y+t*6.)*t);
    float a = 1.-smoothstep(.0,plume_width+.015,f);
    a *= .64+.56*smoothstep(.18,.98,flicker);
    float white = clamp(a*1.4+.31*flicker-t-.11,.0,1.);
    vec3 flame = mix(vec3(.91,.047,.003),fire,white);
    flame = mix(flame,vec3(1.,.97,.66),smoothstep(.67,1.,white));
    ink = vec4(flame,plume*a*(1.-t)*(.52+.57*flicker)*smoothstep(.0,.15,t));
  }
  if (flight >= .0 && (kind < .5 || kind == 2.)) {
    float front = dot(surface,heading)*.36 + .50;
    vec2 n = surface * 5.;
    float chips = .30*noise(n)+.115*hash(floor(n*8.))+.13*noise(n*10.);
    float edge = front + chips - .30 + wear*1.56 - 1.23;
    if (edge>.0) discard;
    float glow = smoothstep(-.41,.0,edge)*smoothstep(.0,.17,wear);
    float lit = smoothstep(.0,.18,flight)*.17+wear*.51;
    float molten = metal*smoothstep(.21,.59,flight);
    lit += molten*(.18+.064*sin(phase*44.));
    ink.rgb = mix(ink.rgb,vec3(1.,.12,.0),lit+glow*.34);
    ink.rgb += metal*smoothstep(.29,.62,flight)*vec3(.19,.052,.0);
    ink.rgb += molten*vec3(.33,.26,.054)*smoothstep(.31,.63,front);
    ink.rgb = mix(ink.rgb,vec3(1.,.68,.06),glow);
    ink.rgb = mix(ink.rgb,vec3(1.,1.,.85),smoothstep(-.12,.0,edge)*glow);
  }
  COLOR = vec4(ink.rgb,ink.a*COLOR.a);
}
