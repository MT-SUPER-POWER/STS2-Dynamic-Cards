// Locations in card space. These are the same dormant coals on the rim
// and the secondary ignition sites during exhaust.
float coal_distance(vec2 p) {
  float a = min(length(p-vec2(-137.,-119.)),length(p-vec2(133.,-65.)));
  float b = min(length(p-vec2(-129.,45.)),length(p-vec2(138.,116.)));
  float c = min(length(p-vec2(-72.,195.)),length(p-vec2(86.,199.)));
  float d = min(length(p-vec2(-54.,-196.)),length(p-vec2(115.,-189.)));
  return min(min(a,b),min(c,d));
}
