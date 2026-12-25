shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Lifts a flat tile to the height texture, then paints each face one colour.
#include "answer.gdshaderinc"
global uniform float daylight;
#include "rock.gdshaderinc"
#include "find_holes.gdshaderinc"
#include "season.gdshaderinc"
#include "undersea.gdshaderinc"
#include "sea_floor.gdshaderinc"
#include "sea_level.gdshaderinc"
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D tint : filter_linear, repeat_disable;
uniform sampler2D cut : filter_nearest, repeat_disable;     // 1 where a cave breaks through
uniform bool simple = false;                                // for slow computers: no ripples, no tongues
uniform float rock_far = 200.0;                             // from here on the rock behind isn't drawn
uniform vec4 isle_marks[5];
uniform vec3 isle_palettes[5];
const float HALF = 500.0;
const float CELL = 2.5;
varying vec3 world;
varying flat float face_y;
varying float gone;
varying vec3 slope;         // the ground's own round shape, for the sea floor

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world.y = texelFetch(heights, ivec2(round((world.xz + HALF) / CELL)), 0).r;
	VERTEX.y = world.y;
	gone = texelFetch(cut, ivec2(round((world.xz + HALF) / CELL)), 0).r;
	face_y = world.y;
	NORMAL = vec3(0.0, 1.0, 0.0);
	ivec2 at = ivec2(round((world.xz + HALF) / CELL));
	ivec2 last = ivec2(textureSize(heights, 0)) - 1;
	slope = vec3(texelFetch(heights, clamp(at - ivec2(1, 0), ivec2(0), last), 0).r - texelFetch(heights, clamp(at + ivec2(1, 0), ivec2(0), last), 0).r, 2.0 * CELL,
		texelFetch(heights, clamp(at - ivec2(0, 1), ivec2(0), last), 0).r - texelFetch(heights, clamp(at + ivec2(0, 1), ivec2(0), last), 0).r);
}

void fragment() {
	bool mouth = gone > 0.0;
	if (mouth && length(VERTEX) < rock_far || is_dug(world) || in_find_hole(world)) { discard; }
	vec3 vn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(vn, VIEW) < 0.0) { vn = -vn; }
	NORMAL = vn;
	float up = (INV_VIEW_MATRIX * vec4(vn, 0.0)).y;
	vec2 g = (world.xz + HALF) / CELL;
	float k = cell_hash(floor(g) + (fract(g.x) + fract(g.y) > 1.0 ? 0.37 : 0.0)).x;
	// Under water the ground is soft: no edges between its triangles.
	float under = smoothstep(0.7, 2.6, -world.y);
	vec3 round_ = normalize(slope);
	float soft_up = mix(up, round_.y, under);
	vec3 c = ground_paint(mix(face_y, world.y, under), up, mix(k, 0.5, under));
	if (under > 0.0) {
		// Sand runs out into rock in tongues, not along the edge of a triangle.
		float tongue = simple ? 0.0 : 0.16 * (floor_noise(world.xz * 0.55) + 0.5 * floor_noise(world.xz * 1.9) - 0.75);
		c = mix(c, mix(ground_paint(world.y, 0.4, 0.5), ground_paint(world.y, 1.0, 0.5), smoothstep(0.58, 0.82, soft_up + tongue)), under);
		vec3 n = normalize(mix((INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz, round_, under * 0.85));
		if (simple) {
			c *= mix(1.0, 0.80, under);
		} else {
			sea_floor(c, n, world, length(VERTEX), under, smoothstep(0.68, 0.85, soft_up));
		}
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
	vec3 wash = texture(tint, (world.xz + HALF) / (2.0 * HALF)).rgb * 1.275;
	if (world.y > -5.5) {
		for (int i = 0; i < 5; i++) {
			vec2 from_isle = world.xz - isle_marks[i].xy;
			float edge = isle_marks[i].z;
			float land = (1.0 - smoothstep(edge - 1.0, edge + 7.0, length(from_isle))) * smoothstep(-5.5, -2.5, world.y);
			vec3 palette = isle_palettes[i];
			vec3 sand = mix(srgb(210.0, 196.0, 153.0), srgb(226.0, 208.0, 170.0), k * 0.48 + 0.32);
			vec3 grass = mix(srgb(132.0, 158.0, 104.0), srgb(154.0, 178.0, 113.0), 0.30 + k * 0.42);
			vec3 pebble = mix(sand * 0.62, sand * 0.87, k);
			vec3 beach = mix(sand, grass, smoothstep(0.66, 2.10, world.y));
			vec3 shore = mix(pebble, beach, smoothstep(0.57, 0.93, up));
			c = mix(c, shore * palette, land);
		}
	}
	// Grass turns with the seasons; snow lies on the hills, and lower after a fall.
	if (world.y > 0.6) {
		c = season_leaf(c, 0.7 + 0.3 * k, 0.45, 0.0);
		c = season_ground(c, world, up, length(VERTEX));
		float line = mix(9.5, 1.4, smoothstep(0.35, 0.9, season_snow));
		float drift = smoothstep(line - 1.5, line + 1.5, world.y + (k - 0.5) * 2.4);
		c = season_snow_on(c, up, drift * smoothstep(0.02, 0.2, season_snow));
	}
	if (world.y > -0.4 + min(sea_level.x, 0.0) && world.y < 1.1) {
		// Where the last waves ran up, the sand is still dark, and dries from above.
		float ran = -1.0;
		for (int i = 0; i < 5; i++) {
			ran = max(ran, sea_small_at(world.xz, float(i) * 1.1) - 0.045 * float(i));
		}
		float line = ran + sea_swell(world.xz) + 0.13 + 0.07 * (cell_hash(floor(world.xz * 0.8)).x - 0.5);
		c *= mix(1.0, 0.70, smoothstep(line + 0.05, line - 0.06, world.y));
	}
	ALBEDO = c * wash * wash;
	if (mouth) {
		ALBEDO = srgb(58.0, 50.0, 52.0);        // far off, a cave is a dark spot in the hill, not a hole in it
	}
	ROUGHNESS = 1.0;
	EMISSION = floor_light(world, ALBEDO, soft_up, daylight, length(VERTEX) * (simple ? 1.7 : 1.0)) + answer_light(world, ALBEDO);
}
