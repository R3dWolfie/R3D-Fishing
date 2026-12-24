shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Sparks in a jar of any shape: everything over the level is left out, so a round belly
// fills like one. The far side shows as the top of the glow.
global uniform float wave_time;
instance uniform vec4 fill_state = vec4(0.5, 0.0, 1.0, 0.0);    // how full, bottom, top, own number
instance uniform float asleep = 0.0;                            // 1 when the room sits in the dark
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float own = fill_state.w;
	float ripple = 0.012 * sin(at.x * 14.0 + wave_time * 1.9 + own) + 0.010 * sin(at.z * 17.0 - wave_time * 1.4);
	float level = mix(fill_state.y, fill_state.z, fill_state.x) + ripple * step(0.001, fill_state.x) * (1.0 - step(0.999, fill_state.x));
	if (fill_state.x < 0.004 || at.y > level) {
		discard;
	}
	float a = atan(at.z, at.x);
	// Slow ribbons of light turning round inside.
	float ribbon = 0.5 + 0.5 * sin(a * 3.0 + at.y * 9.0 - wave_time * 0.8 + own + 0.8 * sin(at.y * 5.0 + wave_time * 0.5));
	vec3 low = vec3(0.16, 0.62, 0.45);
	vec3 high = vec3(0.72, 1.0, 0.66);
	vec3 c = mix(low, high, ribbon * 0.75);
	// Little sparks that wake and sleep.
	vec2 cell = vec2(a * 5.0, at.y * 16.0 - wave_time * 0.22);
	vec2 id = floor(cell);
	float seed = fract(sin(dot(id, vec2(12.9898, 78.233)) + own) * 43758.5453);
	float dot_ = 1.0 - smoothstep(0.10, 0.34, distance(fract(cell), vec2(0.3 + 0.4 * seed, 0.5)));
	c += vec3(1.0, 0.93, 0.62) * dot_ * step(0.55, seed) * (0.5 + 0.5 * sin(wave_time * 2.4 + seed * 40.0));
	if (!FRONT_FACING) {
		c = mix(high, vec3(1.0, 1.0, 0.86), 0.45) * 1.05;           // the surface, seen from above
	}
	c *= 0.75 + 0.35 * smoothstep(level - 0.10, level, at.y);
	ALBEDO = c * mix(1.0, 0.13, asleep);
}
