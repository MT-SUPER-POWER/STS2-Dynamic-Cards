// Shared settled Catmull-Rom orbit constants and evaluators for debris rocks & sparks.
// Matches Sts2DynamicCardsCode/debris/rocks.gd PATH_LOOP and orbit_* tables.
const vec3 ORBIT_PATH[12] = vec3[12](
  vec3(73., -237., -68.),
  vec3(158., -117., 0.),
  vec3(201., -25., 71.),
  vec3(149., 119., 157.),
  vec3(-12., 192., 196.),
  vec3(-142., 155., 89.),
  vec3(-203., 65., -13.),
  vec3(-169., -91., -97.),
  vec3(-46., -238., -122.),
  vec3(73., -237., -68.),
  vec3(158., -117., 0.),
  vec3(201., -25., 71.)
);

// vec4(orbit_rate, orbit_offset, orbit_scale, base_radius)
const vec4 ORBIT_DATA[17] = vec4[17](
  vec4(1.000000000, -0.000000000, 1.000000000, 16.000000000),
  vec4(1.000000000, -0.046999998, 1.015000000, 4.199999809),
  vec4(1.000000000, -0.068000004, 0.940000000, 5.800000191),
  vec4(1.000000000, -0.092000000, 1.025000000, 3.599999905),
  vec4(1.000000000, -0.134000003, 0.985000000, 2.450000048),
  vec4(1.000000000, -0.593999982, 0.975000000, 11.600000381),
  vec4(1.000000000, -0.635999978, 1.035000000, 4.800000191),
  vec4(1.000000000, -0.848999977, 1.025000000, 10.800000191),
  vec4(1.000000000, -0.884000003, 1.015000000, 5.900000095),
  vec4(1.000000000, -0.166000000, 1.020000000, 9.047288235),
  vec4(0.994839794, 0.052000000, 1.069355005, 3.750549782),
  vec4(1.009833476, 0.142000000, 1.035803898, 6.918903799),
  vec4(0.986421176, -0.206000000, 0.975705539, 11.399192311),
  vec4(1.016042826, 0.340000000, 0.990012634, 7.076317278),
  vec4(0.983007030, 0.478000000, 1.054692247, 3.709986062),
  vec4(1.016339596, 0.141000000, 1.061096123, 8.900327581),
  vec4(0.985855640, 0.027000000, 0.998467086, 10.929164940)
);

vec3 orbit_eval_pos(int idx, float phase) {
  vec4 d = ORBIT_DATA[idx];
  float t = phase * d.x + d.y;
  float u = fract(t + .017 * sin(t * 6.283185307 - .39) + .00647) * 9.;
  int n = min(int(floor(u)), 8);
  float f = u - float(n);
  vec3 p0 = ORBIT_PATH[n];
  vec3 p1 = ORBIT_PATH[n + 1];
  vec3 p2 = ORBIT_PATH[n + 2];
  vec3 p3 = ORBIT_PATH[n + 3];
  vec3 c1 = -p0 + p2;
  vec3 c2 = 2. * p0 - 5. * p1 + 4. * p2 - p3;
  vec3 c3 = -p0 + 3. * p1 - 3. * p2 + p3;
  return .5 * (2. * p1 + f * (c1 + f * (c2 + f * c3))) * d.z;
}

vec3 orbit_eval(int idx, float phase, out vec2 tangent) {
  vec4 d = ORBIT_DATA[idx];
  float t = phase * d.x + d.y;
  float u = fract(t + .017 * sin(t * 6.283185307 - .39) + .00647) * 9.;
  int n = min(int(floor(u)), 8);
  float f = u - float(n);
  vec3 p0 = ORBIT_PATH[n];
  vec3 p1 = ORBIT_PATH[n + 1];
  vec3 p2 = ORBIT_PATH[n + 2];
  vec3 p3 = ORBIT_PATH[n + 3];
  vec3 c1 = -p0 + p2;
  vec3 c2 = 2. * p0 - 5. * p1 + 4. * p2 - p3;
  vec3 c3 = -p0 + 3. * p1 - 3. * p2 + p3;
  vec3 pos = .5 * (2. * p1 + f * (c1 + f * (c2 + f * c3))) * d.z;
  vec2 dp = c1.xy + f * (2. * c2.xy + f * (3. * c3.xy));
  float dp_len = length(dp);
  tangent = dp_len > 1e-5 ? dp / dp_len : vec2(0., 1.);
  return pos;
}
