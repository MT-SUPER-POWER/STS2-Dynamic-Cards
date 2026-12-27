// Orthographic projection of a chipped solid. Each plane clips the front
// or back of a view ray. The nearest surviving face supplies the normal.
const vec3 FACES[12] = vec3[12](
  vec3(1.,.08,.02), vec3(-1.,.0,-.09), vec3(.05,1.1,-.1),
  vec3(.0,-1.02,.15), vec3(.1,.06,1.24), vec3(-.13,.0,-1.14),
  vec3(.56,-.79,.86), vec3(-.71,-.67,.46), vec3(-.85,.55,.65),
  vec3(.77,.46,.62), vec3(.93,-.38,-.64), vec3(-.63,.77,-.63)
);

mat3 tumble(float a, float b) {
  vec2 x = vec2(cos(a),sin(a)), y = vec2(cos(b),sin(b));
  return mat3(vec3(x.x,x.y,0.),vec3(-x.y*y.x,x.x*y.x,y.y),vec3(x.y*y.y,-x.x*y.y,y.x));
}

// Return the stone and its coverage separately so the frame can bury
// part of the same solid under a moving layer of sand.
vec4 shale_sample(vec2 q, float angle, float seed, float width) {
  if (dot(q,q) > 3.4) return vec4(0.);
  mat3 rotation = tumble(angle + seed, .48 + .84*angle);
  // Clip four parallel subpixel rays at once. When a side turns edge-on,
  // the mask stays attached to the face even at the hand's 0.8 scale.
  vec4 near_z = vec4(100.);
  vec4 far_z = vec4(100.);
  float nearest = 100.;
  vec3 facing = vec3(0.);
  for (int i = 0; i < FACES.length(); i++) {
    vec3 n = rotation * FACES[i];
    float h = .84 + .075*sin(seed + 7.4*float(i)) - dot(q,n.xy);
    vec2 spread = vec2(dot(n.xy,vec2(.45,.15)),dot(n.xy,vec2(-.15,.45))) * width;
    float slope = 1. / max(.00001,abs(n.z));
    vec4 hits = (h + vec4(spread,-spread)) * slope;
    if (n.z > 0.) {
      near_z = min(near_z,hits);
      if (h * slope < nearest) {
        nearest = h*slope;
        facing = n;
      }
    } else {
      far_z = min(far_z,hits);
    }
  }
  vec4 coverage = smoothstep(vec4(-width),vec4(width),near_z+far_z);
  float alpha = dot(coverage,vec4(.25));
  if (alpha <= .0) return vec4(0.);
  float key = dot(normalize(facing),vec3(.48,-.84,.23));
  vec3 shade = mix(vec3(.027,.041,.097),vec3(.084,.23,.41),smoothstep(-.53,-.12,key));
  shade = mix(shade,vec3(.48,.62,.69),smoothstep(.22,.65,key));
  shade = mix(shade,vec3(1.,.71,.025),smoothstep(.66,.82,key));
  float edge = 1. - smoothstep(.04,.52,dot(near_z+far_z,vec4(.25)));
  float sun = smoothstep(.27,.88,dot(q,vec2(.5,-.86)));
  shade = mix(shade,vec3(1.,.71,.025),edge * sun*.94);
  return vec4(shade,alpha);
}

vec3 chip(vec3 background, vec2 p, vec4 rock, float seed, float aa, bool close) {
  vec4 stone = shale_sample((p-rock.xy)/rock.z,rock.w,seed,aa/rock.z);
  vec3 shade = stone.rgb;
  if (seed < 1.5) shade = mix(vec3(.12,.035,.075),shade,.61);
  if (close) shade = mix(vec3(.053,.013,.039),shade,.49);
  return mix(background,shade,stone.a);
}

// Defocus both the outline and the interior facets. The taps favour the
// direction of travel; the cost only applies to the small moving footprint.
vec3 flyby(vec3 ink, vec2 p, vec4 rock) {
  if (distance(p,rock.xy) > rock.z * 1.75) return ink;
  vec3 sum = chip(ink,p,rock,6.,8.,true)*2.;
  for (int i=0; i<8; i++) {
    float a = float(i) * 2.39996;
    vec2 tap = vec2(12.*cos(a),8.*sin(a)) * sqrt((float(i)+1.)*.125);
    sum += chip(ink,p+tap,rock,6.,8.,true);
  }
  return sum * .1;
}
