shader_type spatial;
render_mode diffuse_lambert;

global uniform float kitchen_time;
instance uniform vec4 cooking; // motion, when it started, heat already in the food, end of the fire
instance uniform vec4 kitchen_pose; // phase, how far the food browned when it turned, seed, size
instance uniform vec4 soup_heat; // fire start, fire end, heat since stirring, already caught
varying vec3 surface_at;
varying float warmth;

mat2 spin(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}

void vertex() {
	float mode = cooking.x;
	float t = kitchen_time;
	float a = max(0.0, t - cooking.y);
	float heat = max(0.0, cooking.z + min(t, cooking.w) - cooking.y);
	float seed = kitchen_pose.z;
	warmth = 1.0;
	surface_at = VERTEX;
	if (mode == 1.0) {
		float beat = 0.9 * sin(t * 9.1 + VERTEX.x * 14.0 + seed) + 0.45 * sin(t * 17.2 + seed);
		VERTEX.y *= 0.88 + 0.15 * beat;
		VERTEX.x += VERTEX.y * beat * 0.13;
		warmth = 0.88 + 0.13 * beat;
		VERTEX *= 1.0 - smoothstep(cooking.w, cooking.w + 0.15, t);
	} else if (mode == 2.0 || mode == 3.0) {
		float air = clamp(a / 0.68, 0.0, 1.0);
		float arc = mode == 3.0 ? sin(air * PI) : 0.0;
		if (mode == 3.0) {
			float flip = PI * smoothstep(0.0, 1.0, air);
			VERTEX.yz = spin(flip) * VERTEX.yz;
			NORMAL.yz = spin(flip) * NORMAL.yz;
		}
		VERTEX.y += (mode == 3.0 ? air * 0.083 : 0.0) + arc * (0.40 + 0.05 * sin(VERTEX.x * 10.0)) + 0.009 * sin(t * 15.0 + VERTEX.x * 30.0);
		VERTEX.z += arc * 0.15;
		warmth = mode == 3.0 ? kitchen_pose.y + 0.65 * air : heat;
	} else if (mode == 4.0) {
		float swirl = mix(kitchen_pose.w, kitchen_pose.x, smoothstep(0.0, 0.17, a)) * 0.84 + sin(a * 4.0) * exp(-a * 1.8) * 0.25;
		VERTEX.xz = spin(swirl) * VERTEX.xz;
		NORMAL.xz = spin(swirl) * NORMAL.xz;
		VERTEX.y += 0.008 * sin(t * 6.0 + length(surface_at.xz) * 35.0 + seed);
	} else if (mode == 5.0) {
		float contact = 1.0 - smoothstep(0.0, 0.28, a);
		VERTEX.y -= 0.12 * contact;
		VERTEX.xz = spin(0.06 * sin(t * 2.0)) * VERTEX.xz;
	} else if (mode == 6.0) {
		float size = fract(t * 0.96 + CUSTOM0.w);
		VERTEX = CUSTOM0.xyz + (VERTEX - CUSTOM0.xyz) * sin(size * PI);
		VERTEX.y += size * 0.041;
		VERTEX.y -= (1.0 - step(0.8, heat) * step(t, cooking.w)) * 0.18;
	} else if (mode == 7.0) {
		float tap = 1.0 - smoothstep(0.0, 0.23, a);
		VERTEX.y += 0.055 * tap * abs(sin(a * 24.0 + VERTEX.x * 9.0));
	} else if (mode == 8.0) {
		float turn = mix(kitchen_pose.w, kitchen_pose.x, smoothstep(0.0, 0.17, a));
		VERTEX.xz = spin(turn) * VERTEX.xz;
		NORMAL.xz = spin(turn) * NORMAL.xz;
		VERTEX.y += 0.018 * sin(t * 2.7) + 0.032 * sin(a * 7.5) * exp(-a * 1.7);
	} else if (mode == 9.0) {
		float edge = smoothstep(0.23, 0.37, length(VERTEX.xz));
		VERTEX.y += edge * 0.011 * sin(t * 2.1 + VERTEX.x * 19.0 + VERTEX.z * 4.0 + seed);
	} else if (mode == 10.0) {
		float slide = smoothstep(0.0, 0.54, a);
		VERTEX *= 1.0 - smoothstep(0.42, 0.54, a);
		VERTEX.xz += kitchen_pose.xy * slide;
		VERTEX.y += sin(slide * PI) * 0.19 + slide * 0.19;
	}
}

void fragment() {
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float mode = cooking.x;
	if (mode == 2.0 || mode == 3.0) {
		tint = mix(tint, vec3(0.72, 0.32, 0.063), smoothstep(1.0, 4.3, warmth) * 0.74);
		tint = mix(tint, vec3(0.18, 0.062, 0.025), smoothstep(8.2, 12.5, warmth) * 0.69);
	}
	if (mode == 4.0) {
		float wave = sin(length(surface_at.xz) * 29.0 - kitchen_time * 4.5 + atan(surface_at.x, surface_at.z) * 2.0);
		tint += vec3(0.16, 0.086, 0.033) * pow(max(0.0, wave), 4.0) * exp(-max(0.0, kitchen_time - cooking.y) * 1.15);
		float caught = soup_heat.w + max(0.0, soup_heat.z + min(kitchen_time, soup_heat.y) - soup_heat.x - 4.2);
		float edge = smoothstep(0.12, 0.245, length(surface_at.xz));
		tint = mix(tint, vec3(0.32, 0.125, 0.06), smoothstep(3.0, 8.0, caught) * (0.10 + edge * 0.45));
	}
	ALBEDO = tint;
	ROUGHNESS = mode == 4.0 || mode == 6.0 ? 0.28 : 0.82;
	EMISSION = tint * (1.0 - COLOR.a) * (mode == 1.0 ? warmth * 3.1 : 1.2);
}
