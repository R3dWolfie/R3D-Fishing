shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Vertex colour paint; alpha below 1 glows.
uniform float glow_strength = 2.5;
uniform float sway = 0.0;
// Matches Scenery.Motion.
const int PALM = 1;
const int PINE = 2;
const int STEM = 3;
const int CLOTH = 4;
const int CLOUD = 5;
const int HANG = 6;
const int ROPE = 7;
const int LETTERS = 8;
const int ROTOR = 9;
uniform int deform = 0;
uniform float wind_anchor = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
#include "answer.gdshaderinc"
#include "lamps.gdshaderinc"
#include "wind.gdshaderinc"
#include "season.gdshaderinc"
instance uniform bool wind_shelter = false;
instance uniform bool snow_cap = false;                                    // roofs hold a little snow
instance uniform float rope_slack = 0.2;
instance uniform vec4 paint : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // a is how much
instance uniform vec4 paint_trim : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform float cut = 1000.0;                                       // nothing above this: half-printed things
instance uniform bool tended = false;                                      // players' own plants keep their colours
varying float tall;
varying flat float trim_region;
varying vec3 where;
varying vec3 rest;                                                         // stays on a leaf while it sways
varying float bloom_reach;                                                     // 1 at the tip of a palm frond

void vertex() {
	tall = VERTEX.y;
	rest = VERTEX + vec3(MODEL_MATRIX[3].x, 0.0, MODEL_MATRIX[3].z) * 0.31;
	bloom_reach = deform == PALM && CUSTOM0.w > 0.0 && CUSTOM0.w < 9.0 ? min(length(VERTEX.xz - CUSTOM0.xz) / 2.5, 1.0) : 0.4;
	trim_region = deform == 0 && CUSTOM0.w == -11.0 ? CUSTOM0.x : 0.0;
	vec3 root = MODEL_MATRIX[3].xyz;
	if (deform == CLOUD) {
		vec2 slide = mod(root.xz + wind_clouds + 970.0, 1940.0) - 970.0 - root.xz;
		VERTEX += wind_horizontal(MODEL_MATRIX, slide);
	} else if (deform == ROPE) {
		VERTEX += wind_local(MODEL_MATRIX, vec3(0.0, -rope_slack * sin(clamp(-VERTEX.z, 0.0, 1.0) * 3.141593), 0.0));
	} else if (deform == ROTOR && !wind_shelter) {
		float phase = wind_front(root.xz, wind.w);
		float angle = wind_rotor - 0.32 * cos(phase * 0.48) - 0.16 * cos(phase * 0.77 + 1.7);
		mat2 spin = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		VERTEX.xy = spin * VERTEX.xy;
		NORMAL.xy = spin * NORMAL.xy;
	} else if (!wind_shelter) {
		if (sway > 0.0) {
			float height = max(VERTEX.y - wind_anchor, 0.0);
			VERTEX += wind_horizontal(MODEL_MATRIX, wind_swell(root) * (height * height * sway));
		} else if (deform > 0) {
			vec2 across = vec2(-wind.y, wind.x);
			float phase = wind.w * 2.05 - dot(root.xz, vec2(0.109, -0.075));
			float strength = root.y < -0.3 ? 0.0 : wind_strength(root, wind.w);
			vec2 bending = wind.xy * (0.72 + 0.32 * sin(phase)) + across * 0.42 * sin(phase * 0.82 + 0.8);
			float scale = length(MODEL_MATRIX[1].xyz);
			if (deform == PALM || deform == PINE) {
				// The crown rides the top of the bent trunk. Its leaves are hinged there.
				float palm = float(deform == PALM);
				float height = CUSTOM0.w > 0.0 && deform == PALM ? CUSTOM0.y : VERTEX.y;
				float reach = clamp(height / mix(7.65, 5.1, palm), 0.0, 1.05);
				vec2 radial = VERTEX.xz - CUSTOM0.xz;
				VERTEX += wind_horizontal(MODEL_MATRIX, bending * reach * reach * strength * scale * mix(1.05, 1.48, palm));
				if (CUSTOM0.w > 0.0 && CUSTOM0.w < 9.0) {
					float free = min(length(radial) / mix(1.75, 2.5, palm), 1.0);
					// Lag the trunk and give each frond its own beat.
					float lag = sin(phase - 0.75 + CUSTOM0.w * 0.73);
					float flutter = sin(wind.w * (3.8 + CUSTOM0.w * 0.16) + CUSTOM0.w * 2.4 + root.x * 0.13);
					float lift = (0.33 * lag + 0.25 * flutter) * strength * free * free * mix(0.32, 1.0, palm);
					VERTEX.y += lift;
					VERTEX += wind_horizontal(MODEL_MATRIX, across * lift * scale * 0.5);
				}
			} else if (deform == STEM && CUSTOM0.w >= 0.0) {
				float h = max(0.0, VERTEX.y - wind_anchor);
				VERTEX += wind_horizontal(MODEL_MATRIX, bending * strength * h * min(h * 0.8, 0.67) * scale);
			} else if (deform == CLOTH && CUSTOM0.w > 0.0) {
				float flutter = sin(wind.w * 5.1 + CUSTOM0.w * 2.8 + dot(root.xz, vec2(0.21, 0.15)));
				vec3 flap = mat3(MODEL_MATRIX) * CUSTOM0.xyz;
				float push = dot(flap.xz, wind.xy) / max(length(flap.xz), 0.001);
				VERTEX += CUSTOM0.xyz * strength * (0.65 * push + 0.42 * flutter);
			} else if (deform == HANG || deform == LETTERS) {
				// A rigid board or lantern hangs below its hinge.
				vec3 tilt = wind_horizontal(MODEL_MATRIX, bending * strength * scale * 0.26);
				vec3 axis = normalize(vec3(-tilt.z, 0.00001, tilt.x));
				float angle = length(tilt);
				vec3 arm = VERTEX - vec3(0.0, wind_anchor, 0.0);
				VERTEX += arm * (cos(angle) - 1.0) + cross(axis, arm) * sin(angle)
					+ axis * dot(axis, arm) * (1.0 - cos(angle));
			}
		}
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if ((deform > 0 && deform != CLOUD && deform != ROTOR) || sway > 0.0) {
		vec3 n = cross(dFdx(VERTEX), dFdy(VERTEX));
		if (dot(n, n) > 0.000001) {
			NORMAL = normalize(dot(n, NORMAL) < 0.0 ? -n : n);
		}
	}
	float lit = 1.0 - COLOR.a > 0.01 ? answer(where) : 0.0;
	if (tall > cut) { discard; }
	vec3 c = deform == LETTERS ? vec3(0.082, 0.029, 0.014) : pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	// Paint keeps the light and dark of the boards underneath.
	float grain = dot(c, vec3(0.3, 0.59, 0.11));
	vec4 coat = mix(paint, paint_trim, step(0.5, trim_region));
	c = mix(c, coat.rgb * clamp(0.45 + grain * 1.35, 0.0, 1.15), coat.a * step(0.99, COLOR.a));
	if ((deform == PALM || deform == PINE || (deform == STEM && !tended)) && COLOR.a > 0.99) {
		// Leaves follow the seasons, and some trees blossom in spring.
		float spot = season_hash(MODEL_MATRIX[3].xz);
		c = season_leaf(c, spot, deform == PINE ? 0.2 : 1.0, 0.0);
		c = season_blossom(c, rest, deform == PINE ? 0.0 : spot, bloom_reach, length(VERTEX));
		if (deform == PINE && season_snow > 0.01) {
			float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y + 0.4 * step(0.45, season_hash(floor(where.xz * 1.6) + floor(where.y * 1.6)));
			c = season_snow_on(c, up, season_snow * 1.3);
		}
	} else if (snow_cap && season_snow > 0.01) {
		c = season_snow_on(c, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y + 0.35, season_snow * 1.4);
	}
	ALBEDO = c * tint.rgb;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength * (1.0 + 3.0 * lit) * awake(where) + answer_light(where, c);
}
