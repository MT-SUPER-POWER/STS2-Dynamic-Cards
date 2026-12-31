// All three needles are placed in the same tangent/normal space as the
// original cut. Punctures, folds and the end vertices use this one pose.
uniform vec4 pressure; // load at each stitch and the double beat
uniform vec4 parted;   // three local openings, then the final scar
uniform vec4 timing;   // time since each thread broke, then time since entry
uniform vec4 motion;   // seconds, flinch, lateral inertia, stain
const vec2 ALONG = vec2(.8656, .5008);
const vec2 ACROSS = vec2(-.5008, .8656);
const vec2 HEART = vec2(.0,-79.5);
const vec3 SEATS = vec3(-65.,-3.,63.);

vec2 seam(vec2 p) {
  return vec2(dot(p-HEART,ALONG),dot(p-HEART,ACROSS));
}

vec2 paper(vec2 local) {
  return HEART + ALONG*local.x + ACROSS*local.y;
}

float hump(float t, float a, float b, float c) {
  return smoothstep(a,b,t)*(1.-smoothstep(b,c,t));
}

float fold(float t) {
  return max(0.,1.-abs(t));
}

vec2 hole(int i, float lip, float arm) {
  float skew = i==0 ? 3.4 : (i==1 ? -1.7 : 2.2);
  float reach = i==0 ? 13.5 : (i==1 ? 17.5 : 12.);
  float slot = SEATS[i] + skew*lip + arm*lip*reach;
  float length0 = (i==0 ? 21. : (i==1 ? 26. : 22.5)) + arm*2.6;
  float kick = timing[i];
  float release = sin(kick*24.) * exp(-kick*9.);
  float depth = length0 - 5.25*pressure[i] + parted[i]*(7.4 + 4.8*release);
  float bend = (i==0 ? 1.7 : -2.4) + 1.3*arm;
  return vec2(slot + arm*lip*(parted[i]-pressure[i]),lip*depth+bend);
}
