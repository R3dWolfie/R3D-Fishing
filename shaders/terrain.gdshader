shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Lifts a flat tile to the height texture, then paints each face one colour.
global uniform float wave_time;
global uniform float daylight;
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D tint : filter_linear, repeat_disable;
const float HALF = 500.0;
const float CELL = 2.5;
varying vec3 world;
varying flat float face_y;

vec2 cell_hash(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float caustic(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d = 1.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 c = 0.5 + 0.5 * sin(wave_time * 0.8 + 6.283 * cell_hash(i + o));
			d = min(d, length(o + c - f));
		}
	}
	return pow(d, 3.0);
}

vec3 srgb(float r, float g, float b) {
	return pow(vec3(r, g, b) / 255.0, vec3(2.2));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world.y = texelFetch(heights, ivec2(round((world.xz + HALF) / CELL)), 0).r;
	VERTEX.y = world.y;
	face_y = world.y;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 vn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(vn, VIEW) < 0.0) { vn = -vn; }
	NORMAL = vn;
	float up = (INV_VIEW_MATRIX * vec4(vn, 0.0)).y;
	vec2 g = (world.xz + HALF) / CELL;
	float k = cell_hash(floor(g) + (fract(g.x) + fract(g.y) > 1.0 ? 0.37 : 0.0)).x;
	vec3 c;
	if (face_y > 1.5 && up > 0.8) {
		c = mix(srgb(127.0, 179.0, 79.0), srgb(148.0, 196.0, 92.0), k);
	} else if (face_y > -2.0) {
		c = mix(srgb(236.0, 214.0, 160.0), srgb(244.0, 226.0, 180.0), k);
	} else {
		float deep = smoothstep(8.0, 45.0, -face_y);
		c = mix(srgb(211.0, 197.0, 148.0), srgb(91.0, 106.0, 134.0), deep);
		c = mix(c, srgb(109.0, 127.0, 134.0), k * 0.3);
	}
	if (up < 0.72) {
		c = mix(srgb(138.0, 127.0, 120.0), srgb(77.0, 84.0, 112.0), smoothstep(4.0, 40.0, -face_y));
		c = mix(c, srgb(109.0, 102.0, 112.0), k * 0.4);
	}
	vec3 wash = texture(tint, (world.xz + HALF) / (2.0 * HALF)).rgb * 1.275;
	ALBEDO = c * wash * wash;
	ROUGHNESS = 1.0;
	float depth = -world.y;
	float light = smoothstep(0.2, 1.5, depth) * (1.0 - smoothstep(6.0, 22.0, depth)) * daylight;
	if (light > 0.01) {
		EMISSION = vec3(0.55, 0.85, 0.8) * caustic(world.xz * 0.55) * light * 0.55 * (ALBEDO + 0.15);
	}
}
