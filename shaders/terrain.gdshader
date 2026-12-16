shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
global uniform float wave_time;
global uniform float daylight;
varying vec3 world;

vec2 cell(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float caustic(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d = 1.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 c = 0.5 + 0.5 * sin(wave_time * 0.8 + 6.283 * cell(i + o));
			d = min(d, length(o + c - f));
		}
	}
	return pow(d, 3.0);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	float depth = -world.y;
	float light = smoothstep(0.2, 1.5, depth) * (1.0 - smoothstep(6.0, 22.0, depth)) * daylight;
	if (light > 0.01) {
		EMISSION = vec3(0.55, 0.85, 0.8) * caustic(world.xz * 0.55) * light * 0.55 * (c + 0.15);
	}
}
