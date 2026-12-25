shader_type spatial;
render_mode diffuse_lambert;
// The oven, the hand mill, the spark mill and the mixing bowl. Everything here moves from the shared clock.

global uniform float kitchen_time;
instance uniform vec4 bake_clock; // motion, when it started, heat already in the bake, end of the fire
instance uniform vec4 bake_pose; // turn now, turn before, seed, unused
instance uniform vec4 bake_batter; // the raw batter's colour
varying float glow;
varying float browned;

// The same marks as BakeRules.
const float RISEN = 10.0;
const float PALE = 12.0;
const float GOLDEN = 22.0;
const float DARK = 36.0;

mat2 spin(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}

void vertex() {
	float mode = bake_clock.x;
	float t = kitchen_time;
	float a = max(0.0, t - bake_clock.y);
	glow = 0.0;
	browned = 0.0;
	if (mode == 1.0) {
		// Embers and the window: bright while the fire lasts, a soft flicker.
		float lit = 1.0 - smoothstep(bake_clock.w, bake_clock.w + 1.2, t);
		glow = lit * (0.84 + 0.11 * sin(t * 7.3 + bake_pose.z) + 0.06 * sin(t * 12.9 + VERTEX.x * 9.0));
	} else if (mode == 2.0) {
		// Batter rises in the first seconds of heat, then only browns.
		float heat = max(0.0, bake_clock.z + min(t, bake_clock.w) - bake_clock.y);
		float rise = smoothstep(0.0, RISEN, heat);
		VERTEX.y *= mix(0.58, 1.0, rise) + 0.05 * sin(rise * PI);
		browned = heat;
	} else if (mode == 3.0) {
		float turn = mix(bake_pose.y, bake_pose.x, smoothstep(0.0, 0.17, a));
		VERTEX.xz = spin(turn) * VERTEX.xz;
		NORMAL.xz = spin(turn) * NORMAL.xz;
	} else if (mode == 4.0) {
		// Little clouds of flour, each a moment after the last.
		float p = (a - CUSTOM0.w * 0.5) / 1.15;
		float size = sin(clamp(p, 0.0, 1.0) * PI) * step(0.0, p) * step(p, 1.0);
		VERTEX = CUSTOM0.xyz + (VERTEX - CUSTOM0.xyz) * size * (0.55 + p);
		VERTEX += vec3(0.05 * sin(CUSTOM0.w * 7.0) * p, 0.16 * p, 0.05 * sin(CUSTOM0.w * 11.0) * p);
	} else if (mode == 5.0) {
		// Round puffs leave the chimney while the fire burns.
		float lit = 1.0 - smoothstep(bake_clock.w, bake_clock.w + 2.0, t);
		float p = fract(t * 0.3 + CUSTOM0.w + bake_pose.z);
		float size = sin(p * PI) * lit;
		VERTEX = CUSTOM0.xyz + (VERTEX - CUSTOM0.xyz) * size * (0.45 + p * 1.2);
		VERTEX.y += p * 0.8;
		VERTEX.x += sin(p * 4.0 + CUSTOM0.w * 7.0) * 0.09 * p;
	} else if (mode == 6.0) {
		float turn = mix(bake_pose.y, bake_pose.x, smoothstep(0.0, 0.17, a)) * 0.8 + sin(a * 4.0) * exp(-a * 1.8) * 0.2;
		VERTEX.xz = spin(turn) * VERTEX.xz;
		NORMAL.xz = spin(turn) * NORMAL.xz;
		VERTEX.y += 0.004 * sin(t * 5.0 + length(VERTEX.xz) * 40.0);
	} else if (mode == 7.0) {
		// The spark mill's stone: the motor turns it from y until w (SparkMill.SPIN a second),
		// starting where it last stopped (z), and a paw turns it on top like mode 3.
		float hand = mix(bake_pose.y, bake_pose.x, smoothstep(0.0, 0.17, max(0.0, t - bake_pose.w)));
		float motor = bake_clock.z + 7.0 * max(0.0, min(t, bake_clock.w) - bake_clock.y);
		float turn = hand + motor;
		VERTEX.xz = spin(turn) * VERTEX.xz;
		NORMAL.xz = spin(turn) * NORMAL.xz;
	} else if (mode == 8.0) {
		// The spark mill's porthole: warm while the motor runs, a faint ember when it rests.
		float on = step(bake_clock.y, t) * step(t, bake_clock.w);
		glow = 0.12 + on * (0.78 + 0.12 * sin(t * 9.0) + 0.06 * sin(t * 23.0 + VERTEX.x * 60.0));
	}
}

void fragment() {
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float mode = bake_clock.x;
	if (mode == 2.0) {
		vec3 raw = pow(bake_batter.rgb, vec3(2.2));
		vec3 pale = mix(tint, raw, 0.5) * 1.05;
		vec3 dark = tint * vec3(0.36, 0.25, 0.18);
		float c = browned;
		vec3 col = mix(raw, pale, smoothstep(3.0, PALE, c));
		col = mix(col, tint, smoothstep(PALE + 1.0, GOLDEN, c));
		col = mix(col, dark, smoothstep(DARK - 2.0, DARK + 10.0, c));
		tint = col;
	}
	ALBEDO = tint;
	ROUGHNESS = mode == 6.0 ? 0.35 : 0.8;
	EMISSION = tint * (1.0 - COLOR.a) * (mode == 1.0 || mode == 8.0 ? glow * 3.2 : 1.2);
	if (mode == 2.0) {
		// Lit from below by the fire, so it shows through the little window.
		EMISSION += tint * 0.55 * (1.0 - smoothstep(bake_clock.w, bake_clock.w + 1.2, kitchen_time));
	}
}
