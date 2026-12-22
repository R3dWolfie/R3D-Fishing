shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
// Warm water rising from the smokers: soft puffs that start peach and cool to sea
// colours, with little golden specks between them.
// Custom data: start, sideways lean, width, and 1 for a speck.
global uniform float wave_time;
varying float life;
varying float speck;
varying float own;

void vertex() {
	own = INSTANCE_CUSTOM.x;
	speck = INSTANCE_CUSTOM.w;
	vec3 root = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float pace = mix(0.052, 0.085, speck);
	life = fract(wave_time * pace + own);
	// Each chimney breathes in its own time, like a row of kettles.
	float puff = 0.72 + 0.28 * sin(wave_time * 0.8 + root.x * 1.3 + root.z);
	float up = life * mix(17.0, 13.0, speck) * (0.9 + 0.2 * INSTANCE_CUSTOM.z);
	float lean = INSTANCE_CUSTOM.y * 6.283;
	vec3 at = root + vec3(0.0, up, 0.0);
	at.xz += vec2(cos(lean), sin(lean)) * (life * life * 2.4 + 0.25 * sin(wave_time * 0.9 + own * 30.0));
	float wide = speck > 0.5 ? 0.07 + 0.05 * INSTANCE_CUSTOM.z : mix(0.55, 2.5, pow(life, 0.8)) * (0.7 + 0.5 * INSTANCE_CUSTOM.z) * puff;
	vec2 corner = VERTEX.xy * wide * size;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 high = INV_VIEW_MATRIX[1].xyz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + right * corner.x + high * corner.y, 1.0);
	VERTEX = (VIEW_MATRIX * vec4(at + right * corner.x + high * corner.y, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	if (speck > 0.5) {
		ALBEDO = vec3(1.0, 0.78, 0.42) * 1.6;
		ALPHA = smoothstep(1.0, 0.2, d) * sin(life * 3.1416) * (0.5 + 0.5 * sin(wave_time * 3.0 + own * 40.0));
	} else {
		// Lit from below while it's still near the mouth.
		float bump = 0.5 + 0.5 * sin(p.x * 3.1 + own * 20.0) * cos(p.y * 2.7 + own * 13.0);
		vec3 hot = vec3(1.0, 0.56, 0.3);
		vec3 mild = vec3(0.62, 0.55, 0.62);
		vec3 cool = vec3(0.28, 0.42, 0.52);
		vec3 c = mix(hot, mild, smoothstep(0.0, 0.22, life));
		ALBEDO = mix(c, cool, smoothstep(0.2, 0.9, life)) * (0.75 + 0.25 * bump - 0.18 * p.y);
		ALPHA = smoothstep(1.0, 0.15, d) * smoothstep(0.0, 0.06, life) * (1.0 - smoothstep(0.35, 1.0, life)) * 0.34;
	}
}
