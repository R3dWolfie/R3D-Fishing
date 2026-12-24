shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;
// A paper lantern on the water or on the sand (src/great/great_lanterns.gd). Custom: its own number, when it
// lights up (in 20 seconds), 1 when it floats, how big it is.
global uniform float wave_time;
#include "sea_level.gdshaderinc"
#include "great_lantern.gdshaderinc"
uniform float in_the_air = 0.0;        // 1: hung up over a boat
varying float on_;
varying float own;
varying float high;                    // how high on the lantern, 0 to 1

void vertex() {
	own = INSTANCE_CUSTOM.x;
	high = in_the_air > 0.5 ? VERTEX.y * 5.5 + 0.5 : VERTEX.y;
	on_ = lantern_on(INSTANCE_CUSTOM);
	vec3 base = MODEL_MATRIX[3].xyz;
	float far = distance(base, CAMERA_POSITION_WORLD);
	// Further off only its light is to be seen, and an unlit one not at all.
	float size = mix(INSTANCE_CUSTOM.w * 1.25, INSTANCE_CUSTOM.w, in_the_air) * step(far, 280.0) * smoothstep(0.0, 0.25, on_);
	vec3 p = mat3(MODEL_MATRIX) * VERTEX * size;
	if (INSTANCE_CUSTOM.z > 0.5) {
		float roll = 0.13 * sin(wave_time * 1.3 + own * 40.0);
		p.x += p.y * roll;
		p.z += p.y * 0.10 * sin(wave_time * 1.1 + own * 70.0);
		base.y = sea_high(base.xz) - 0.05 * size;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(base + p, 1.0)).xyz;
}

void fragment() {
	// Its light sits low in it and makes the paper bright from the inside.
	vec3 c = COLOR.rgb;
	float paper = step(0.5, c.r);
	float flicker = lantern_flicker(own, wave_time);
	// Close by one sees the flame through the paper: brightest low in the middle, darker towards the edges.
	float edge = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float flame = exp(-pow(abs(high - 0.36) / 0.34, 2.0)) * (0.35 + 0.65 * edge);
	vec3 warm = mix(vec3(0.95, 0.36, 0.08), vec3(1.0, 0.84, 0.52), clamp(0.15 + flame, 0.0, 1.0));
	float strong = mix(0.62 + 0.75 * flame, 1.35, smoothstep(25.0, 90.0, length(VERTEX)));
	ALBEDO = mix(c * (0.10 + 0.45 * on_), warm * (0.05 + strong * on_ * flicker), paper);
}
