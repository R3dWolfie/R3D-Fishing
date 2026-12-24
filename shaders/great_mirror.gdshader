shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_test_disabled, shadows_disabled;
// The same once more, upside down in the sea: only what shines.
#define MIRROR
#include "great.gdshaderinc"
