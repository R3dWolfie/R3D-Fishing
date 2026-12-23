shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// The home dial's face: happy with a smile, sleepy with heavy eyes, hungry with an open
// mouth, asleep when there's nothing. Behind it stands the level of the jars. The rim is
// one day with noon on top, and in its dark half green shows how long they last.
global uniform float wave_time;
instance uniform vec4 dial_flow = vec4(0.6, 0.4, 0.5, 1.0);     // spare, spare, jars, awake
instance uniform vec4 dial_day = vec4(0.3, 1.0, 1.0, 0.68);     // part of the day, how far the jars last, mood 0 to 1, dusk
const float TURN = 6.28318;
const vec3 INK = vec3(0.09, 0.045, 0.05);

float smooth_in(float d, float soft) {
	return 1.0 - smoothstep(-soft, soft, d);
}

float capsule(vec2 p, vec2 a, vec2 b, float r) {
	vec2 q = b - a;
	return length(p - a - q * clamp(dot(p - a, q) / dot(q, q), 0.0, 1.0)) - r;
}

void fragment() {
	// A little smaller than its disc, so the round frame never cuts into the dark line.
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.0, -1.0) * 1.08;
	float r = length(p);
	if (r > 1.08) { discard; }
	float soft = fwidth(r) * 0.9;
	float awake = dial_flow.w;
	float around = fract(atan(p.x, p.y) / TURN + 0.5 * dial_day.w + 1.0);       // noon on top
	float dusk = dial_day.w;
	vec3 face = vec3(0.90, 0.72, 0.44);
	vec3 c = mix(face, face * 1.06, smoothstep(-0.6, 0.6, p.y));
	float shine = 0.35;
	// The jars' level behind everything.
	float level = mix(-0.70, 0.66, dial_flow.z) + 0.022 * sin(p.x * 9.0 + wave_time * 1.6);
	float inside = smooth_in(r - 0.71, soft);
	float wet = inside * smooth_in(p.y - level, 0.012) * step(0.003, dial_flow.z) * awake;
	c = mix(c, mix(vec3(0.20, 0.66, 0.46), vec3(0.46, 0.90, 0.62), smoothstep(-0.7, level, p.y)), wet * 0.82);
	// The day round the rim.
	float rim = smooth_in(abs(r - 0.845) - 0.105, soft);
	float night = step(dusk, around);
	vec3 day_c = mix(vec3(0.98, 0.62, 0.22), vec3(1.0, 0.83, 0.42), sin(clamp(around / dusk, 0.0, 1.0) * 3.1416));
	vec3 night_c = vec3(0.045, 0.06, 0.17);
	float into = (around - dusk) / (1.0 - dusk);
	float held = night * step(into, dial_day.y) * awake;
	vec3 star_c = night_c;
	float star = fract(sin(dot(floor(vec2(around * 90.0, r * 22.0)), vec2(41.3, 289.1))) * 9173.7);
	star_c += vec3(0.8, 0.85, 1.0) * step(0.93, star) * 0.6;
	vec3 ring = mix(day_c, mix(star_c, vec3(0.30, 0.86, 0.52), held), night);
	c = mix(c, ring, rim);
	shine = mix(shine, 0.55 + 0.5 * held, rim);
	c = mix(c, INK, smooth_in(abs(r - 0.735) - 0.013, soft) + smooth_in(0.965 - r, soft));
	// Sun or moon where the day is now.
	float a = (dial_day.x - 0.5 * dusk) * TURN;
	vec2 bead = vec2(sin(a), cos(a)) * 0.845;
	float bd = length(p - bead);
	bool dark = dial_day.x > dusk;
	c = mix(c, INK, smooth_in(bd - 0.135, soft));
	c = mix(c, dark ? vec3(0.86, 0.90, 1.0) : vec3(1.0, 0.90, 0.36), smooth_in(bd - 0.108, soft));
	if (dark) {
		c = mix(c, night_c * 2.0, smooth_in(length(p - bead - vec2(0.045, 0.03)) - 0.082, soft) * smooth_in(bd - 0.108, soft));
	}
	shine = mix(shine, 1.0, smooth_in(bd - 0.108, soft));
	// The face, as big as the glass.
	float mood = dial_day.z;
	bool happy = mood > 0.75;
	bool hungry = mood < 0.25;
	float blink = 1.0 - 0.92 * pow(max(0.0, sin(wave_time * 0.7)), 80.0);
	float nod = !happy && !hungry ? 0.03 * sin(wave_time * 0.9) : 0.0;          // it nods when it's sleepy
	vec2 f = p - vec2(0.0, nod);
	for (int i = 0; i < 2; i++) {
		float side = i == 0 ? -1.0 : 1.0;
		vec2 q = f - vec2(0.27 * side, 0.13);
		if (awake > 0.5) {
			float eye = length(q / vec2(1.0, blink + 0.05)) - 0.105;
			if (!happy && !hungry) {
				// Heavy lids that hang down at the outside. Straight ones looked cross.
				float lid = q.y + 0.03 + q.x * side * 0.45;
				eye = max(length(q) - 0.105, lid);
				c = mix(c, INK, smooth_in(capsule(q, vec2(-0.115 * side, 0.022), vec2(0.125 * side, -0.086), 0.018), soft));
			}
			c = mix(c, INK, smooth_in(eye, soft));
			if (happy || hungry) {
				c = mix(c, vec3(1.0), smooth_in(length(q - vec2(-0.035, 0.04)) - 0.034, soft) * step(0.5, blink));
			}
			if (hungry) {
				// Brows up in the middle.
				c = mix(c, INK, smooth_in(capsule(q, vec2(-0.09 * side + 0.02 * side, 0.20), vec2(0.10 * side, 0.155), 0.018), soft));
			}
		} else {
			float eye = max(abs(length(q - vec2(0.0, 0.06)) - 0.10) - 0.019, q.y - 0.03);
			c = mix(c, INK, smooth_in(eye, soft));
		}
		vec2 b = f - vec2(0.43 * side, -0.08);
		c = mix(c, vec3(0.95, 0.44, 0.38), smooth_in(length(b * vec2(1.0, 1.4)) - 0.085, soft * 3.0) * 0.8);
	}
	vec2 m = f - vec2(0.0, -0.10);
	if (awake > 0.5 && happy) {
		float grin = max(length(m * vec2(1.0, 1.05)) - 0.19, m.y);
		c = mix(c, INK, smooth_in(grin - 0.022, soft));
		c = mix(c, vec3(0.80, 0.25, 0.25), smooth_in(grin + 0.008, soft));
		c = mix(c, vec3(1.0, 0.60, 0.55), smooth_in(max(length(m - vec2(0.0, -0.17)) - 0.105, grin + 0.008), soft));
	} else if (awake > 0.5 && hungry) {
		float open = 0.10 + 0.012 * sin(wave_time * 2.3);
		vec2 o = m - vec2(0.0, -0.12);
		c = mix(c, INK, smooth_in(length(o * vec2(1.0, 0.86)) - open - 0.022, soft));
		c = mix(c, vec3(0.80, 0.25, 0.25), smooth_in(length(o * vec2(1.0, 0.86)) - open + 0.008, soft));
		c = mix(c, vec3(1.0, 0.60, 0.55), smooth_in(max(length(o - vec2(0.0, -0.09)) - 0.075, length(o * vec2(1.0, 0.86)) - open + 0.008), soft));
	} else if (awake > 0.5) {
		// A small yawn, now and then a big one.
		float yawn = 0.045 + 0.05 * pow(max(0.0, sin(wave_time * 0.45)), 6.0);
		vec2 o = m - vec2(0.0, -0.10);
		c = mix(c, INK, smooth_in(length(o * vec2(1.0, 0.9)) - yawn - 0.018, soft));
		c = mix(c, vec3(0.80, 0.25, 0.25), smooth_in(length(o * vec2(1.0, 0.9)) - yawn + 0.008, soft));
	} else {
		c = mix(c, INK, smooth_in(abs(length((m - vec2(0.0, -0.09)) * vec2(1.0, 1.2)) - 0.045) - 0.017, soft));
	}
	c = pow(c, vec3(1.75));
	ALBEDO = c * 0.72;
	ROUGHNESS = 0.8;
	EMISSION = c * shine * 0.42;
}
