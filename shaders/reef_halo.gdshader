shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The warm light of a home, seen from further off than the water lets its walls be seen.
// Nothing close by, where the rooms speak for themselves.
global uniform float daylight;
varying float far;
varying float strong;
varying float deep;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	far = distance(root, CAMERA_POSITION_WORLD);
	strong = CAMERA_POSITION_WORLD.y > 0.1 ? 0.0 : INSTANCE_CUSTOM.x;       // not on top of the waves
	vec4 seen = VIEW_MATRIX * vec4(root, 1.0);
	seen.xy += VERTEX.xy * INSTANCE_CUSTOM.y;
	seen.z += 1.5;
	POSITION = PROJECTION_MATRIX * seen;
	deep = -seen.z;
}

void fragment() {
	float soft = pow(max(0.0, 1.0 - length(UV * 2.0 - 1.0)), 2.2);
	float show = smoothstep(11.0, 30.0, far) * (1.0 - smoothstep(95.0, 150.0, far));
	// It lies in the water like a breath, so it never ends at an edge.
	float raw = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(raw, 0.00001), 1.0);
	float room = raw < 0.00002 ? 1.0 : clamp((-behind.z / behind.w - deep + 2.0) / 7.0, 0.0, 1.0);
	ALBEDO = vec3(1.0, 0.66, 0.30);
	ALPHA = soft * show * strong * room * mix(0.34, 0.05, clamp(daylight * 1.8, 0.0, 1.0));
}
