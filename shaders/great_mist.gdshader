shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// Spray too fine to be drops: thin veils that hang where the water came up, lean with the wind
// and sink. Not smoke: one sees the drops in it, and the night through it.
global uniform float wave_time;
#include "sea_level.gdshaderinc"
#include "great_water.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float now = 0.0;
uniform vec4 crowns[4];
uniform vec4 crowns_more[4];
uniform vec4 crowns_air[4];
uniform vec4 cuts[2];
uniform float warm = 0.0;
varying float much;
varying float seed;
varying float near;
varying vec2 spot;
varying float low;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	vec3 at = vec3(0.0, -500.0, 0.0);
	vec2 wide = vec2(20.0);
	much = 0.0;
	seed = floor(own.x * 40.0);
	if (own.w < 0.7) {
		int i = int(own.w / 0.7 * 3.999);
		vec4 c = crowns[i];
		vec4 m = crowns_more[i];
		float since = now - m.z - 0.35 - own.z * 0.8;
		if (since > 0.0 && since < 7.0 && c.w > 1.0) {
			float a = own.x * 6.2831853 * 5.0;
			vec2 way = vec2(cos(a), sin(a));
			vec2 p = way * m.xy * (0.7 + 0.7 * own.y);
			p = vec2(p.x * cos(c.z) - p.y * sin(c.z), p.x * sin(c.z) + p.y * cos(c.z)) + c.xy;
			p += way * 15.0 * (1.0 - exp(-since * 0.8)) + vec2(3.4, 0.9) * since;
			float tall = (crowns_air[i].y > 0.0 ? 78.0 : c.w * c.w / 60.0) * (0.35 + 0.55 * own.z);
			wide = vec2(11.0 + 12.0 * own.y, 0.55 * tall);
			at = vec3(p.x, crowns_air[i].x + wide.y * (1.05 - 0.10 * since) + 1.0, p.y);
			much = smoothstep(0.0, 0.6, since) * exp(-since * 0.62);
		}
	} else {
		vec4 c = cuts[own.w < 0.85 ? 0 : 1];
		float lasts = 2.2 + own.z * 1.4;
		float n = now / lasts + own.x * 9.0;
		float since = fract(n) * lasts;
		float a = (own.x * 3.0 + fract(floor(n) * 0.618)) * 6.2831853;
		if (c.w > 0.05) {
			at = vec3(c.x + cos(a) * (c.z * 1.05 + 6.0 * since), 5.0 + 3.0 * own.y, c.y + sin(a) * (c.z * 1.05 + 6.0 * since));
			wide = vec2(9.0 + 5.0 * since, 7.0 + 4.0 * own.y);
			much = 0.75 * min(c.w, 1.0) * smoothstep(0.0, 0.5, since) * (1.0 - smoothstep(lasts * 0.4, lasts, since));
		}
	}
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 p = at + (side * VERTEX.x * wide.x + (vec3(0.0, 1.0, 0.0) + side * 0.10) * VERTEX.y * wide.y) * 2.0 * step(0.004, much);
	spot = VERTEX.xy * 2.0 * wide;
	low = p.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	// It thins out before it's in front of our eyes.
	near = smoothstep(wide.x * 1.2, wide.x * 3.5, distance(at, CAMERA_POSITION_WORLD));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = smoothstep(1.0, 0.25, abs(p.x)) * smoothstep(1.0, 0.1, abs(p.y));
	vec2 falls = spot + vec2(0.0, now * 13.0);
	float veil = sea_noise(falls * vec2(0.24, 0.055) + seed * 7.0) * 0.6 + sea_noise(falls * vec2(0.65, 0.15) + seed) * 0.4;
	// The drops in it, as wide as a dot of the picture at least.
	float grain = max(0.30, length(VERTEX) * 0.0038);
	vec2 g = falls / vec2(grain, grain * 1.5);
	float dots = step(1.0 - 0.13 * veil * edge, sea_hash(floor(g) + seed));
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
	float room = clamp((length(behind.xyz / behind.w) - length(VERTEX)) / 6.0, 0.0, 1.0);
	float soft = edge * smoothstep(0.30, 0.85, veil) * 0.17;
	float there = max(soft, dots * 0.40 * edge) * much * room * near;
	if (there < 0.004) { discard; }
	ALBEDO = mix(vec3(0.17, 0.24, 0.39), vec3(0.55, 0.68, 0.90), dots) + vec3(1.0, 0.45, 0.12) * warm * 0.12 * exp(-max(low, 0.0) * 0.05);
	ALPHA = there;
}
