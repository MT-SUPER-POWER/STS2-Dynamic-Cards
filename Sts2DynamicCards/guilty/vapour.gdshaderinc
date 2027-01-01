// Filter out the fine grain in the installed 512 px cloud. Scroll by
// whole tiles per loop so a paused frame is identical after wrapping.
uniform sampler2D vapour : repeat_enable, filter_linear_mipmap;

float cloud_at(vec2 uv) {
  return textureLod(vapour,uv,2.75).r-.5;
}
