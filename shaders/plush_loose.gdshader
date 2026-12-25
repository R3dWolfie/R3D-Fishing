shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_disabled;
// Characters again, for the parts something hangs on: hair, hats, scarves, capes, skirts, bellies.
#define LOOSE
#include "plush_body.gdshaderinc"
