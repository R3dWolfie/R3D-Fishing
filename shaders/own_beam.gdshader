shader_type spatial;
render_mode blend_add, cull_front, unshaded, depth_draw_never, depth_test_disabled, shadows_disabled;
// The light of somebody's own lighthouse in the air: the same idea as light_beam.gdshader, shorter and with
// half as many looks along the way. The mesh is a long box round both arms, along z.
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 tint : source_color = vec4(1.0, 0.90, 0.68, 1.0);
uniform float strength = 1.2;
uniform float reach = 150.0;
uniform float wide = 8.0;
varying vec3 eye;
varying vec3 at;

void vertex() {
	mat4 in_ = inverse(MODEL_MATRIX);
	eye = (in_ * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	at = VERTEX;
}

void fragment() {
	vec3 way = normalize(at - eye);
	vec3 half_ = vec3(wide, wide, reach);
	vec3 a = (-half_ - eye) / way;
	vec3 b = (half_ - eye) / way;
	vec3 near3 = min(a, b);
	vec3 far3 = max(a, b);
	float from = max(max(max(near3.x, near3.y), near3.z), 0.0);
	float to = min(min(far3.x, far3.y), far3.z);
	float z = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	to = min(to, z <= 0.0 ? 4000.0 : length(behind.xyz / behind.w));
	if (to <= from) { discard; }
	// Only the bit of our look that comes near the middle of the beam is worth looking at.
	float flat2 = dot(way.xy, way.xy);
	if (flat2 > 0.0001) {
		float close = -dot(eye.xy, way.xy) / flat2;
		float half_way = 7.5 / sqrt(flat2);
		from = max(from, close - half_way);
		to = min(to, close + half_way);
		if (to <= from) { discard; }
	}
	const int STEPS = 10;
	float bit = (to - from) / float(STEPS);
	float s = from + bit * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float sum = 0.0;
	for (int i = 0; i < STEPS; i++) {
		vec3 p = eye + way * s;
		float far = abs(p.z);
		float r = length(p.xy) / (0.40 + 0.040 * far);
		float here = exp(-r * r * 2.6) * pow(max(1.0 - far / reach, 0.0), 1.7) / (1.0 + 0.022 * far);
		float into = max(-way.z * sign(p.z), 0.0);
		sum += here * (0.42 + 0.30 * into * into + 3.0 * pow(into, 24.0));
		s += bit;
	}
	float glow = 1.0 - exp(-sum * bit * 0.052 * strength);
	ALBEDO = tint.rgb * glow * 0.9;
	FOG = vec4(0.0);
}
