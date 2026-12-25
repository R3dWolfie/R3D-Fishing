shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

global uniform vec3 homely_sky;
instance uniform vec2 room_motion = vec2(0.0);
instance uniform float shade_lit = 0.0;
instance uniform vec4 room_coat : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform vec4 room_trim : source_color = vec4(1.0, 1.0, 1.0, 0.0);
varying vec3 body_point;

void vertex() {
	float t = homely_sky.x;
	float phase = t * 1.52 + room_motion.y * 0.77;
	body_point = VERTEX;
	if (room_motion.x == 2.0) {
		float swaying = max(0.0, 0.79 - VERTEX.y);
		VERTEX.x += 0.14 * sin(phase + VERTEX.y * 2.7) * swaying;
		VERTEX.z += 0.065 * cos(phase) * swaying;
	} else if (room_motion.x == 3.0) {
		float swaying = min(1.0, 2.17 - VERTEX.y);
		VERTEX.z += 0.049 * sin(phase + abs(VERTEX.x) * 9.8) * swaying;
	} else if (room_motion.x == 6.0) {
		// A keepsake turning slowly on its plate.
		float turn = t * 0.42 + room_motion.y * 2.39;
		mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
		VERTEX.xz = spin * VERTEX.xz;
		NORMAL.xz = spin * NORMAL.xz;
	} else if (room_motion.x == 7.0) {
		// Pennants hung from the shelf's crown.
		float hang = max(0.0, 1.56 - VERTEX.y);
		VERTEX.z += hang * sin(phase * 0.93 + VERTEX.x * 4.1) * 0.55;
		VERTEX.x += hang * cos(phase * 0.71) * 0.2;
	} else if (room_motion.x > 3.0) {
		float anchor = room_motion.x == 4.0 ? 0.5 : 0.78;
		VERTEX.x += (anchor - VERTEX.y) * sin(phase * 0.84) * 0.036;
	}
}

void fragment() {
	vec3 col = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	if (room_motion.x == 3.0 || room_motion.x == 4.0) {
		float accent = room_motion.x == 3.0 ? step(0.65, COLOR.g) : 1.0 - step(0.50, COLOR.g);
		vec4 dye = mix(room_coat, room_trim, accent);
		float grain = dot(col, vec3(0.3, 0.59, 0.11));
		col = mix(col, dye.rgb * (0.45 + grain * 1.12), dye.a);
	}
	if (room_motion.x == 1.0) {
		float sheen = 1.0 - smoothstep(0.08, 0.31, abs(body_point.x * 0.85 + body_point.y - 0.63 + VIEW.x * 0.12));
		col = mix(vec3(0.32, 0.51, 0.54), vec3(0.80, 0.95, 0.90), sheen * 0.62 + 0.13);
		EMISSION = col * 0.27;
	} else if (room_motion.x == 4.0) {
		EMISSION = col * vec3(1.04, 0.79, 0.51) * shade_lit * 0.83;
	}
	ALBEDO = col;
	ROUGHNESS = 0.9;
}
