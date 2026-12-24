shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// Fine cracks that start where you hit a thing and run outwards while you hold to take it apart.

uniform float part = 0.0;        // 0 to 1
uniform float wide = 3.0;        // how big the whole thing is
uniform vec3 middle = vec3(0.0); // where you hit it, in its own space
uniform vec3 facing = vec3(0.0, 0.0, 1.0); // and which way it faces there

varying vec3 here;

float roll(float n) {
	return fract(sin(n * 127.1 + 3.7) * 43758.5453);
}

// Little kinks along a crack, the same each time.
float kink(float along, float seed) {
	float i = floor(along);
	return mix(roll(i + seed * 17.0), roll(i + 1.0 + seed * 17.0), along - i) - 0.5;
}

void vertex() {
	here = VERTEX;
	VERTEX += NORMAL * 0.012;
}

// How much of a crack lies here: from `from` in the direction `turn`, `reach` long.
float crack(vec2 p, vec2 from, float turn, float reach, float thick, float seed) {
	vec2 dir = vec2(cos(turn), sin(turn));
	vec2 off = p - from;
	float along = dot(off, dir);
	if (along < 0.0 || along > reach) {
		return 0.0;
	}
	float across = dot(off, vec2(-dir.y, dir.x)) - kink(along / (thick * 4.5), seed) * thick * 3.4 - kink(along / (thick * 15.0), seed + 5.0) * thick * 5.0 * min(1.0, along / (thick * 12.0));
	float half_ = thick * 0.5 * (1.0 - 0.72 * along / reach);
	return 1.0 - smoothstep(half_ * 0.7, half_, abs(across));
}

void fragment() {
	// Flat round the place you hit, so the cracks lie on the surface you see.
	vec3 n = normalize(facing);
	vec3 side = normalize(cross(abs(n.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), n));
	vec3 up = cross(n, side);
	vec3 off = here - middle;
	vec2 p = vec2(dot(off, side), dot(off, up));
	float size = clamp(wide * 0.36, 0.16, 1.5);
	float thick = clamp(wide * 0.0085, 0.009, 0.030);
	float line = 0.0;
	for (int i = 0; i < 9; i++) {
		float s = float(i);
		float turn = (s + 0.75 * roll(s + 1.0)) * 6.2832 / 9.0;
		// They don't all start at once, and none is as long as another.
		float grown = clamp(part * 1.45 - 0.4 * roll(s + 40.0), 0.0, 1.0);
		float reach = size * (0.45 + 0.75 * roll(s + 20.0)) * grown;
		if (reach <= 0.004) {
			continue;
		}
		line = max(line, crack(p, vec2(0.0), turn, reach, thick, s));
		for (int k = 0; k < 2; k++) {
			float at = size * (0.16 + 0.26 * float(k) + 0.1 * roll(s + 60.0 + float(k)));
			if (reach > at) {
				vec2 fork = vec2(cos(turn), sin(turn)) * at;
				line = max(line, crack(p, fork, turn + (roll(s + 80.0 + float(k)) > 0.5 ? 0.75 : -0.75), (reach - at) * 0.62, thick * 0.72, s + 30.0 + float(k)));
			}
		}
	}
	if (line < 0.05) {
		discard;
	}
	ALBEDO = vec3(0.020, 0.011, 0.009);
	ALPHA = line * 0.9;
}
