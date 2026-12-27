#include "res://Sts2DynamicCards/frantic_escape/shale.gdshaderinc"

// One half of the array per corner. XY is the centre in card space,
// Z the unchanging radius of the piece, W its rotation about two axes.
uniform vec4 rocks[12];
uniform float banks[12];

vec4 over_sand(vec4 base, vec3 color, float coverage) {
  float a = base.a + (1.-base.a)*coverage;
  return vec4(mix(base.rgb,color,coverage/max(a,.0001)),a);
}

vec4 gravel(vec4 sand, vec2 p, float d, float ripple, float grit, float grain, float pixel) {
  if (abs(p.x) < 32. || p.y < 95. || d > 42.) return sand;
  vec2 normal = normalize(max(abs(p)-vec2(120.,181.),vec2(0.))*sign(p));
  int first = p.x < 0. ? 0 : 6;
  for (int j = 0; j < 6; j++) {
    int i = first + j;
    vec4 rock = rocks[i];
    if (rock.z <= .0) continue;
    vec2 q = (p-rock.xy)/rock.z;
    if (dot(q,q) > 4.) continue;
    // Sand piles against the upstream face, curls around the edges,
    // and settles into the hollow left behind by the rolling stone.
    float along = dot(q,vec2(normal.y,-normal.x));
    float across = dot(q,normal);
    float bank = banks[i] - d - rock.z*(.19*along*along - .10*along);
    float height = bank + 2.7*(ripple-.5) + 1.7*(grit-.5) + .9*(grain-.5);
    float contact = smoothstep(-1.38,-.08,bank/rock.z+across);
    if (contact == .0) continue;
    float shade = 1.-smoothstep(.60,1.28,length(q-vec2(.10,.18)));
    sand = over_sand(sand,vec3(.082,.021,.027),contact*shade*.66);
    float bank_width = max(1.5,rock.z*.30);
    float ridge = (1.-smoothstep(.0,bank_width,abs(height+.8))) * (1.-smoothstep(.54,1.47,abs(along)));
    sand = over_sand(sand,mix(RUST,HONEY,grain),contact*ridge*(.36+.53*grit));
    if (height < -pixel) continue;
    float seed = 2.7 + float(i)*2.39;
    q.y *= 1.09 + .16*cos(seed);
    vec4 stone = shale_sample(q,rock.w,seed,.76*pixel/rock.z);
    float exposed = stone.a * smoothstep(-.68*pixel,.68*pixel,height) * contact;
    if (exposed <= .0) continue;
    // A warm reflected edge and a few grains spilling over the dark face.
    float dust = 1.-smoothstep(.0,rock.z*.82,height);
    vec3 face = stone.rgb * clamp(.91 - q.y*.24 + q.x*.13,.6,1.17);
    face = mix(face,vec3(.76,.43,.14),.33*smoothstep(.32,.77,face.r-face.b));
    face = mix(face,vec3(.47,.22,.063),.05+.35*dust);
    float rim = 1.-smoothstep(.0,1.3+pixel,height);
    face = mix(face,mix(RUST,HONEY,grain),max(rim,dust*smoothstep(.46,.88,grain)));
    sand = over_sand(sand,face,exposed);
  }
  return sand;
}
