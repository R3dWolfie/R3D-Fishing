// The splash each of those sprats makes, see odd_rain.gdshaderinc.
shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;
#define CROWN
#include "odd_rain.gdshaderinc"
