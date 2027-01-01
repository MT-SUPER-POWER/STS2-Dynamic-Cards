shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;

uniform float freedom;
uniform float side;
uniform float release;
uniform bool painted = true;

void fragment() {
  // The thumb is on the reverse of the rail. U runs from the cuff to the nail.
  if (UV.y > .55) discard;
  float dawn = smoothstep(.26, 1., freedom);
  vec3 n = normalize(NORMAL);
  float key = dot(n, normalize(vec3(.34*side, .67, .77)));
  float plane = smoothstep(-.08,.01,key)*.36 + smoothstep(.33,.38,key)*.64;
  float rim = smoothstep(.40,.78,1.-max(n.z,0.))*smoothstep(-.15,.4,key);
  vec3 mid = mix(vec3(.48,.37,.71), vec3(.64,.46,.55), dawn);
  vec3 light = mix(vec3(.77,.69,.94), vec3(.91,.77,.77), dawn);
  vec3 edge = mix(vec3(.95,.88,1.), vec3(1.,.92,.62), dawn);
  vec3 col = mix(mid,light,plane);
  float tendon = smoothstep(.14,.23,UV.y)*smoothstep(.47,.62,UV.x);
  col -= .14*tendon;
  col = mix(col, edge, rim*.87);
  float arm = smoothstep(.02,.50,UV.x+.095*(plane-.7));
  vec3 cuff = mix(vec3(.14,.075,.24), vec3(.34,.22,.29), dawn);
  col = mix(cuff, col, arm);
  col += vec3(.26,.14,.04)*dawn*rim;
  float flash = (1.-smoothstep(release,release+.33,UV.x))*smoothstep(.0,.39,release);
  col = mix(col, edge, flash);
  if (!painted) {
    col = vec3(.74,.77,.84) * (.53+.46*key);
  }
  ALBEDO = pow(max(col,vec3(0.)), vec3(2.2));
}
