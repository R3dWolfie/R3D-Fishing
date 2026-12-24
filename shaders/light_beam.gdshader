shader_type spatial;
render_mode blend_add, cull_front, unshaded, depth_draw_never, depth_test_disabled, shadows_disabled;
// The lighthouse's light in the air. For each dot of the picture we walk through the haze a bit at a time and
// add up how much light there is: most at the lamp, less and less along the way and towards the edge. It
// stops at whatever stands in it. The mesh is only a long box round both arms, along z.
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 tint : source_color = vec4(1.0, 0.92, 0.72, 1.0);
uniform float strength = 1.8;
uniform float reach = 260.0;           // metres each way
uniform float wide = 13.0;             // half of the box
varying vec3 eye;                      // both in the space of the lamp
varying vec3 at;

float speck(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(0.0, 57.0, 113.0, 170.0) + dot(i, vec3(1.0, 57.0, 113.0));
	vec4 lo = fract(sin(a) * 43758.5453);
	vec4 hi = fract(sin(a + 1.0) * 43758.5453);
	vec4 x = mix(lo, hi, f.x);
	vec2 y = mix(x.xz, x.yw, f.y);
	return mix(y.x, y.y, f.z);
}

void vertex() {
	mat4 in_ = inverse(MODEL_MATRIX);
	eye = (in_ * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	at = VERTEX;
}

void fragment() {
	vec3 way = normalize(at - eye);
	// From where to where our look runs through the box.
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
	const int STEPS = 20;
	float bit = (to - from) / float(STEPS);
	float s = from + bit * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float sum = 0.0;
	for (int i = 0; i < STEPS; i++) {
		vec3 p = eye + way * s;
		float far = abs(p.z);
		float r = length(p.xy) / (0.55 + 0.040 * far);
		float here = exp(-r * r * 2.6) * pow(max(1.0 - far / reach, 0.0), 1.7) / (1.0 + 0.020 * far);
		// Looked into it dazzles, from the side one only just sees it.
		float into = max(-way.z * sign(p.z), 0.0);
		here *= 0.42 + 0.30 * into * into + 3.4 * pow(into, 24.0);
		sum += here;
		s += bit;
	}
	vec3 mid = eye + way * (from + to) * 0.5;
	float haze = 0.80 + 0.40 * speck(vec3(mid.xy * 0.12, mid.z * 0.05) + TIME * vec3(0.10, 0.03, 0.22));
	// Never more than a warm white: whoever is right in it is dazzled, not blind.
	float glow = 1.0 - exp(-sum * bit * 0.052 * haze * strength);
	ALBEDO = tint.rgb * glow * 0.95;
	FOG = vec4(0.0);
}
