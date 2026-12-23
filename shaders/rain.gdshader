shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D rain_floor : filter_nearest, repeat_disable;
uniform vec2 rain_origin;
uniform vec3 rain_center;
uniform float rain_time;
uniform float rain_amount;
uniform int drop_count = 2400;
uniform float snow = 0.0;          // winter: slow round flakes that wander, no splashes
// Roofed houseboats nearby (WillowRain): world to each boat's space as three rows, a bit for
// each roofed cell of its little grid, and the grid: left and front edge, cell size, roof top.
uniform vec4 boat_rows[24];
uniform int boat_roofs[8];
uniform int boat_count = 0;
uniform vec4 boat_grid;
uniform ivec2 boat_cells;
global uniform vec4 wind;
global uniform float wave_time;
global uniform float daylight;
#include "hull_dry.gdshaderinc"
varying vec3 falls;
varying float opacity;
varying float ring;
varying float stop_height;
varying float streak_height;

float pick(float n) {
	return fract(sin(n * 12.9898 + 52.2) * 43758.5453);
}

// Where rain falling at `at` stops on a boat roof. The boats turn and bob, so the fall line
// meets the roof's plane in each boat's own space.
float roof_stop(vec2 at) {
	float top = -1000.0;
	for (int i = 0; i < boat_count; i++) {
		vec4 rx = boat_rows[i * 3];
		vec4 ry = boat_rows[i * 3 + 1];
		vec4 rz = boat_rows[i * 3 + 2];
		if (abs(ry.y) < 0.2) { continue; }
		float h = (boat_grid.w - ry.x * at.x - ry.z * at.y - ry.w) / ry.y;
		vec4 p = vec4(at.x, h, at.y, 1.0);
		vec2 cell = floor((vec2(dot(rx, p), dot(rz, p)) - boat_grid.xy) / boat_grid.z);
		if (cell.x >= 0.0 && cell.y >= 0.0 && cell.x < float(boat_cells.x) && cell.y < float(boat_cells.y)) {
			int bit = int(cell.y) * boat_cells.x + int(cell.x);
			if (((boat_roofs[i] >> bit) & 1) != 0) { top = max(top, h); }
		}
	}
	return top;
}

void vertex() {
	float id = float(INSTANCE_ID);
	bool splash = INSTANCE_ID >= drop_count;
	float pace = (0.66 + pick(id + 9.0) * 0.48) * mix(1.0, 0.13, snow);
	float life = fract(rain_time * pace + pick(id + 71.0));
	vec2 seed = vec2(pick(id + 12.0), pick(id + 39.0));
	vec2 at = rain_center.xz + mod(seed * 42.0 - rain_center.xz, 42.0) - 21.0;
	float y = rain_center.y + 12.0 - life * 24.0;
	vec2 slant = vec2(0.032, -0.012) + wind.xy * wind.z * 0.14;
	at += slant * (12.0 - y + rain_center.y) * mix(1.0, 2.4, snow);
	at += snow * vec2(sin(rain_time * 0.7 + id), cos(rain_time * 0.55 + id * 1.3)) * 0.55;
	vec2 uv = (at - rain_origin + vec2(0.5)) / 49.0;
	float ground = texture(rain_floor, uv).r;
	float sea = 0.16 * sin(at.x * 0.23 + wave_time * 0.9)
		+ 0.12 * sin(at.y * 0.31 - wave_time * 1.1 + at.x * 0.1)
		+ 0.06 * sin((at.x + at.y) * 0.6 + wave_time * 1.7);
	stop_height = max(ground, sea);
	if (!splash && boat_count > 0) { stop_height = max(stop_height, roof_stop(at)); }
	float range = length(at - CAMERA_POSITION_WORLD.xz);
	float fade = 1.0 - smoothstep(10.0, 21.0, range);
	float nearby = smoothstep(0.45, 1.3, length(vec3(at.x, y, at.y) - CAMERA_POSITION_WORLD));
	float density = smoothstep(0.0, 0.65, rain_amount - pick(id + 91.0) * 0.68);
	ring = splash ? life : -1.0;
	vec3 pos;
	if (splash) {
		float size = mix(0.08, 0.35, life);
		pos = vec3(at.x + VERTEX.x * size, stop_height + 0.038, at.y + VERTEX.y * size);
		opacity = fade * (1.0 - life) * density * 0.58 * step(sea + 0.14, ground) * (1.0 - snow);
	} else {
		float tall = mix(0.45 + pick(id + 19.0) * 0.57, 0.075, snow);
		vec3 side = INV_VIEW_MATRIX[0].xyz;
		pos = vec3(at.x, y, at.y) + side * (VERTEX.x * mix(0.032 + 0.021 * pick(id + 29.0), 0.075, snow));
		pos += mix(vec3(-slant.x, 1.0, -slant.y), INV_VIEW_MATRIX[1].xyz, snow) * VERTEX.y * tall;
		float cycle = smoothstep(0.0, 0.085, life) * (1.0 - smoothstep(0.91, 1.0, life));
		opacity = fade * nearby * density * cycle * mix(0.49, 0.85, snow);
	}
	streak_height = pos.y;
	falls = pos;
	VERTEX = pos - rain_center;
}

void fragment() {
	if (ring < 0.0 && streak_height <= stop_height || in_hull(falls)) { discard; }
	float shape = 1.0 - smoothstep(0.14, 0.51, abs(UV.x - 0.5));
	if (ring >= 0.0) {
		float radius = length(UV - vec2(0.5));
		shape = 1.0 - smoothstep(0.035, 0.09, abs(radius - 0.35));
	} else if (snow > 0.5) {
		shape = 1.0 - smoothstep(0.25, 0.5, length(UV - vec2(0.5)));
	} else {
		shape *= smoothstep(0.02, 0.3, UV.y) * (1.0 - smoothstep(0.65, 1.0, UV.y));
	}
	ALBEDO = mix(mix(vec3(0.49, 0.66, 0.78), vec3(0.84, 0.92, 0.91), daylight), mix(vec3(0.7, 0.76, 0.9), vec3(1.0), daylight), snow);
	ALPHA = shape * opacity;
}
