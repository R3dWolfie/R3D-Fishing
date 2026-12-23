shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, unshaded;
// The Coconut's windows and the water in its pool. From outside it's shiny glass that
// glows a little at night. From inside there's no haze in the room, so the glass draws the
// water: as thick as the way through it, and only where the sea stands against the window.
// Half a window under the waves shows the sea below the line and clear air above it.
global uniform float wave_time;
global uniform float daylight;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 haze : source_color = vec4(0.1, 0.4, 0.5, 1.0);
uniform float thick = 0.03;                // how quickly the water closes in
uniform float ripple = 0.0;                // 1 for the pool
instance uniform float indoors = 0.0;      // 1 while whoever looks is in this ship
instance uniform float lit = 0.0;          // light inside, for the glow at night
varying vec3 at;
varying vec3 up;

float wave(vec2 p) {
	return (0.16 * sin(p.x * 0.23 + wave_time * 0.9)
		+ 0.12 * sin(p.y * 0.31 - wave_time * 1.1 + p.x * 0.1)
		+ 0.06 * sin((p.x + p.y) * 0.6 + wave_time * 1.7));
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.7);
	float shine = smoothstep(0.84, 0.99, sin(at.x * 1.1 + at.y * 2.1 + at.z * 0.8 + 0.4 * sin(wave_time * 0.3) - wave_time * 0.2));
	float day = clamp(daylight * 1.15, 0.0, 1.0);
	if (indoors > 0.5) {
		vec3 way = normalize(at - CAMERA_POSITION_WORLD);
		float from = length(at - CAMERA_POSITION_WORLD);
		vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
		float far = max(0.0, length(there.xyz / there.w) - from);
		float line = wave(at.xz);
		float water = 0.0;
		if (at.y < line) {
			water = far;
			if (way.y > 0.002) {
				float out_at = (line - at.y) / way.y;
				line = wave(at.xz + way.xz * min(out_at, 60.0));
				water = min(water, max(0.0, line - at.y) / way.y);
			}
		}
		float murk = 1.0 - exp(-water * thick);
		vec3 c = haze.rgb;
		float a = murk;
		if (ripple > 0.5) {
			// The pool: a soft skin on it, brighter where it moves.
			float moves = sin(at.x * 3.1 + wave_time * 1.3) * sin(at.z * 3.7 - wave_time * 1.1) + 0.5 * sin((at.x + at.z) * 5.3 + wave_time * 1.9);
			float skin = 0.30 + 0.22 * smoothstep(0.55, 1.3, moves);
			c = mix(haze.rgb, vec3(0.42, 0.80, 0.80) * mix(0.35, 1.0, max(day, lit)), skin / max(skin + a * (1.0 - skin), 0.001));
			a = 1.0 - (1.0 - a) * (1.0 - skin);
		} else {
			// Where the sea stands against the glass there's a bright line.
			float brim = 1.0 - smoothstep(0.008, 0.035, abs(at.y - wave(at.xz)));
			float gleam = max(brim * 0.55, edge * 0.16 * mix(0.35, 1.0, day) + shine * 0.05 * day);
			c = mix(c, vec3(0.88, 1.0, 0.97), gleam / max(gleam + a * (1.0 - gleam), 0.001));
			a = 1.0 - (1.0 - a) * (1.0 - gleam);
		}
		ALBEDO = c;
		ALPHA = clamp(a, 0.0, 1.0);
	} else {
		float night = (1.0 - clamp(daylight * 1.6, 0.0, 1.0)) * lit;
		vec3 glass = mix(vec3(0.20, 0.52, 0.55), vec3(0.86, 0.99, 0.96), clamp(edge * 0.9 + shine * 0.5, 0.0, 1.0)) * mix(0.30, 1.0, day);
		// The eyes are dark glass, or it wouldn't look back at you.
		float dark = FRONT_FACING ? COLOR.r : 0.0;
		glass = mix(glass, vec3(0.045, 0.030, 0.028), dark * (1.0 - edge * 0.35) * (1.0 - shine * 0.12));
		ALBEDO = mix(glass, vec3(1.0, 0.63, 0.27), clamp(night * 0.9, 0.0, 0.92));
		ALPHA = clamp((FRONT_FACING ? 0.12 : 0.04) + edge * 0.40 + shine * 0.09 + night * (0.10 + 0.55 * step(0.9, dark)) + dark * dark * 0.86, 0.0, 0.97);
		// From far away the room behind it isn't drawn, so the glass says what's there.
		float away = smoothstep(33.0, 43.0, length(VERTEX));
		ALBEDO = mix(ALBEDO, mix(vec3(0.30, 0.27, 0.22) * mix(0.4, 1.0, day), vec3(1.0, 0.63, 0.27), clamp(night, 0.0, 0.92)), away * (1.0 - dark));
		ALPHA = mix(ALPHA, 0.98, away);
		if (ripple > 0.5) {
			float moves = sin(at.x * 3.1 + wave_time * 1.3) * sin(at.z * 3.7 - wave_time * 1.1) + 0.5 * sin((at.x + at.z) * 5.3 + wave_time * 1.9);
			ALBEDO = mix(vec3(0.95, 0.80, 0.52), vec3(1.0, 0.97, 0.85), smoothstep(0.4, 1.3, moves));
			ALPHA = 0.20 + 0.30 * smoothstep(0.35, 1.3, moves);
		}
	}
}
