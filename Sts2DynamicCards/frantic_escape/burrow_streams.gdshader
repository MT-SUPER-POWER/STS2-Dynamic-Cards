shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float strength;
uniform float elapsed;
uniform vec2 bottom;
uniform vec2 foot_axis;
uniform float rise;

varying vec4 shade;
varying vec2 chip;

void vertex() {
  float seed = INSTANCE_CUSTOM.x;
  float track = INSTANCE_CUSTOM.z;
  float lane = INSTANCE_CUSTOM.w;
  bool rock = INSTANCE_ID % 29 == 0;
  float f = fract(INSTANCE_CUSTOM.y + phase*(rock ? .92+.18*cos(seed) : 1.87+.48*sin(seed*4.6)));
  float y = f*f;
  vec2 start = bottom + track*foot_axis;
  vec2 end = vec2(.39*track,-rise+3.);
  // The two outer streams bow out before curling back under the hooks.
  // The lighter grains spiral longer. A slanted card sheds sand from
  // its actual corners, including when the cursor is pulled sideways.
  float curl = sin(phase*3.7 + lane - f*4.);
  float bend = (track*.26+curl*15.)*(rock ? .47 : 1.);
  vec2 p = mix(start,end,y);
  p.x += bend*sin(PI*y) + (4.+9.*y)*sin(seed) + 4.*cos(phase*3.+lane);
  float fade = smoothstep(.0,.17,f)*(1.-smoothstep(.65,1.,f));
  if (elapsed < 1.) fade *= smoothstep(elapsed*5.,elapsed*5.+.24,y);
  shade = vec4(COLOR.rgb,COLOR.a*strength*fade);
  chip = vec2(-3.);
  if (rock) {
    float a = seed+phase*4.7;
    vec2 axis = vec2(cos(a),sin(a));
    chip = VERTEX*2.;
    VERTEX = p+mat2(axis,vec2(-axis.y,axis.x))*chip*(3.2+1.9*cos(seed))*fade;
  } else {
    vec2 tangent = end-start+vec2(PI*bend*cos(PI*y),0.);
    vec2 axis = tangent/max(1.,length(tangent));
    vec2 seg = axis*(.75+min(3.5,length(tangent)*.029)*f);
    VERTEX = p + seg*(VERTEX.y+.5) + vec2(axis.y,-axis.x)*VERTEX.x*.94;
    shade.a *= .66+.31*cos(seed*3.);
  }
  if (fade < .001) VERTEX = vec2(0.);
}

void fragment() {
  vec4 tint = shade;
  if (chip.x > -2.) {
    if (abs(chip.y)+.62*abs(chip.x) > 1.08) discard;
    tint.rgb = chip.y > .33*chip.x ? vec3(.066,.08,.147) : vec3(.23,.41,.54);
    if (chip.y < -.29-.6*abs(chip.x+.2)) tint.rgb = vec3(1.,.67,.21);
  }
  COLOR = tint;
}
