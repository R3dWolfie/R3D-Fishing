shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Cave walls, and the bit of ground around each mouth. Goes dark with the
// amount of rock overhead, so mouths look like holes from outside too.
#include "answer.gdshaderinc"
#include "rock.gdshaderinc"
#include "find_holes.gdshaderinc"
#include "season.gdshaderinc"
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D tint : filter_linear, repeat_disable;
const float HALF = 500.0;
const float CELL = 2.5;
varying vec3 world;
varying flat vec3 face;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = world;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	if (is_dug(world) || in_find_hole(world)) { discard; }
	vec3 vn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(vn, VIEW) < 0.0) { vn = -vn; }
	NORMAL = vn;
	float up = (INV_VIEW_MATRIX * vec4(vn, 0.0)).y;
	float k = cell_hash(floor(face.xz * 4.0) + floor(face.y * 3.0) * 0.13).x;
	float over = texture(heights, ((world.xz + HALF) / CELL + 0.5) / 401.0).r - world.y;
	vec3 wash = texture(tint, (world.xz + HALF) / (2.0 * HALF)).rgb * 1.275;
	vec3 outside = ground_paint(face.y, up, k);
	// The seasons, as on the ground round it: terrain.gdshader.
	if (world.y > 0.6) {
		outside = season_leaf(outside, 0.7 + 0.3 * k, 0.45, 0.0);
		float line = mix(9.5, 1.4, smoothstep(0.35, 0.9, season_snow));
		outside = season_snow_on(outside, up, smoothstep(line - 1.5, line + 1.5, world.y + (k - 0.5) * 2.4) * smoothstep(0.02, 0.2, season_snow));
	}
	outside *= wash * wash;
	float deep = smoothstep(0.0, 90.0, -world.y);
	vec3 rock = mix(srgb(140.0, 116.0, 98.0), srgb(78.0, 84.0, 116.0), deep);
	rock = mix(rock, rock * 0.62, k * 0.8);
	if (up > 0.7) { rock = mix(rock, mix(srgb(196.0, 172.0, 132.0), srgb(112.0, 118.0, 142.0), deep), 0.65); }
	ALBEDO = mix(outside, rock, smoothstep(0.35, 0.9, over));
	ROUGHNESS = 0.95;
	AO = mix(1.0, 0.45, smoothstep(0.8, 7.0, over));
	AO_LIGHT_AFFECT = 0.0;
	EMISSION += answer_light(world, ALBEDO);
}
