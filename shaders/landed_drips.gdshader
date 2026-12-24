shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// What falls off a fish you hold up: drops that let go along its belly, and for one worth
// remembering small stars that open round it. Custom data: where along it, when, how big, and
// 0 for a drop or 1 for a star.
uniform float since = 0.0;              // seconds it has been up
uniform float long_ = 0.4;
uniform float tall = 0.15;
uniform float stars = 0.0;
varying float kind;
varying float shown;

void vertex() {
	kind = INSTANCE_CUSTOM.w;
	vec3 at;
	float size;
	if (kind < 0.5) {
		float beat = 0.55 + 0.35 * INSTANCE_CUSTOM.y;
		float t = since - 0.18 - INSTANCE_CUSTOM.y * 0.7;
		float turn = floor(t / beat);
		float age = t - turn * beat;
		// They get fewer: it has mostly run off after two seconds.
		shown = step(0.0, t) * step(turn * beat * 0.42, INSTANCE_CUSTOM.z * 1.5);
		float hang = min(age, 0.16);
		float fall = max(age - 0.16, 0.0);
		float x = (fract(INSTANCE_CUSTOM.x + turn * 0.37) - 0.5) * long_ * 0.8;
		at = vec3(x, -tall * (0.42 - 0.8 * x * x / (long_ * long_)) - hang * 0.05 - 4.2 * fall * fall, 0.01);
		size = 0.0075 + 0.006 * INSTANCE_CUSTOM.z;
		vec2 v = VERTEX.xy * size;
		v.y *= 1.0 + fall * 7.0;
		at.xy += v;
		VERTEX = at;
	} else {
		float t = since - 0.35 - INSTANCE_CUSTOM.y * 1.5;
		float age = clamp(t / 0.75, 0.0, 1.0);
		shown = stars * sin(age * 3.1416);
		float a = INSTANCE_CUSTOM.x * 6.2832;
		at = vec3(cos(a) * long_ * 0.62, sin(a) * (tall * 0.55 + long_ * 0.22), -0.02);
		size = (0.022 + 0.026 * INSTANCE_CUSTOM.z) * shown;
		float turn = age * 0.7;
		vec2 v = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * size * 2.0;
		at.xy += v;
		VERTEX = at;
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (kind < 0.5) {
		float d = length(p);
		float shine = 1.0 - smoothstep(0.12, 0.34, distance(p, vec2(-0.3, -0.35)));
		ALBEDO = mix(vec3(0.42, 0.72, 0.80), vec3(1.0), shine);
		ALPHA = shown * (1.0 - smoothstep(0.75, 1.0, d)) * mix(0.62, 1.0, shine);
	} else {
		// Four soft points.
		float star = 1.0 - smoothstep(0.10, 0.34, sqrt(abs(p.x * p.y)) + 0.30 * length(p));
		ALBEDO = mix(vec3(1.0, 0.62, 0.12), vec3(1.0, 0.86, 0.42), star);
		ALPHA = clamp(star, 0.0, 1.0) * clamp(shown * 1.6, 0.0, 1.0);
	}
}
