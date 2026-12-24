shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Rain close to us. Every drop has its place, falls down with all the others at one slant, and
// where it ends it throws up a little crown (the instances after drop_count do that for the drops
// with the same number). After the rain roof edges go on dripping (the last ones).
uniform sampler2D rain_floor : filter_nearest, repeat_disable;
uniform vec2 rain_origin;
uniform vec3 rain_center;
uniform float rain_time;
uniform float rain_amount;
uniform int drop_count = 2400;
uniform int splash_count = 1200;
uniform float snow = 0.0;          // winter: slow round flakes that wander, no splashes
uniform float heavy = 0.0;         // big drops, for a few at first and for a downpour
uniform float drips = 0.0;         // what still runs off the roofs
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
#include "sea_level.gdshaderinc"
varying vec3 falls;
varying float opacity;
varying flat float kind;             // 0 a drop, 1 a splash, 2 a drip
varying float age;
varying flat float own;
varying float stop_height;
varying float streak_height;

const float FALLS = 0.80;            // that part of its time a drop is in the air
const float HIGH = 26.0;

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

float floor_at(vec2 at) {
	return textureLod(rain_floor, (at - rain_origin + vec2(0.5)) / 49.0, 0.0).r;
}

float sea_at(vec2 at) {
	return sea_high(at);
}

void vertex() {
	float id = float(INSTANCE_ID);
	kind = 0.0;
	if (INSTANCE_ID >= drop_count + splash_count) {
		kind = 2.0;
	} else if (INSTANCE_ID >= drop_count) {
		kind = 1.0;
		id -= float(drop_count);
	}
	vec3 pos = vec3(0.0, -900.0, 0.0);
	own = pick(id + 19.0);
	opacity = 0.0;
	age = 0.0;
	stop_height = -1000.0;
	vec2 seed = vec2(pick(id + 12.0), pick(id + 39.0));
	vec2 flat_ = normalize(CAMERA_POSITION_WORLD.xz - rain_center.xz + vec2(0.0001));
	if (kind < 1.5) {
		float pace = (0.80 + pick(id + 9.0) * 0.30) * mix(1.0, 0.13, snow);
		float turns = rain_time * pace + pick(id + 71.0);
		float life = fract(turns);
		// Another place each time.
		seed = fract(seed + floor(turns) * vec2(0.618, 0.414) * (1.0 - snow));
		// Half of them close by, where one sees them.
		float wide = pick(id + 5.0) < 0.45 ? 18.0 : 42.0;
		vec2 at = rain_center.xz + mod(seed * wide - rain_center.xz, wide) - wide * 0.5;
		vec2 slant = vec2(0.045, -0.015) + wind.xy * wind.z * 0.16;
		vec2 wander = snow * vec2(sin(rain_time * 0.7 + id), cos(rain_time * 0.55 + id * 1.3)) * 0.55;
		float top = rain_center.y + 13.0;
		float y = top - life / FALLS * HIGH;
		float density = smoothstep(0.0, 0.30, rain_amount - pick(id + 91.0) * 0.80);
		if (density > 0.0) {
			if (kind > 0.5) {
				// Where and when this drop ends: down to about sea level first, then exactly.
				vec2 b = at + slant * (top - max(floor_at(at + slant * (top - rain_center.y)), 0.0));
				stop_height = max(floor_at(b), sea_at(b));
				if (boat_count > 0) { stop_height = max(stop_height, roof_stop(b)); }
				b = at + slant * (top - stop_height);
				age = (life - (top - stop_height) / HIGH * FALLS) / pace;
				float size = mix(0.12, 0.22, own) * (1.0 + 0.6 * heavy);
				vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
				float range = distance(b, CAMERA_POSITION_WORLD.xz);
				size *= 1.0 + range * 0.045;
				pos = vec3(b.x, stop_height + 0.01, b.y) + side * VERTEX.x * 2.0 * size + vec3(0.0, 1.0, 0.0) * (VERTEX.y + 0.5) * 1.4 * size;
				opacity = step(0.0, age) * step(age, 0.34) * density * (1.0 - snow) * (1.0 - smoothstep(wide * 0.36, wide * 0.5, range)) * step(rain_center.y - 13.0, stop_height);
			} else {
				at += slant * (top - y) * mix(1.0, 2.4, snow) + wander;
				float ground = floor_at(at);
				float sea = sea_at(at);
				stop_height = max(ground, sea);
				if (boat_count > 0) { stop_height = max(stop_height, roof_stop(at)); }
				float range = distance(at, CAMERA_POSITION_WORLD.xz);
				float near = distance(vec3(at.x, y, at.y), CAMERA_POSITION_WORLD);
				float tall = mix((0.26 + own * 0.22) * (1.0 + 0.5 * heavy), 0.075, snow);
				// Big and bright near by, and never thinner than a dot of the picture.
				float thin = max((0.006 + 0.007 * pick(id + 29.0)) * (1.0 + 0.6 * heavy), near * 0.0015);
				vec3 along = mix(normalize(vec3(-slant.x, 1.0, -slant.y)), INV_VIEW_MATRIX[1].xyz, snow);
				vec3 side = mix(normalize(cross(along, normalize(CAMERA_POSITION_WORLD - vec3(at.x, y, at.y)))), INV_VIEW_MATRIX[0].xyz, snow);
				pos = vec3(at.x, y, at.y) + side * VERTEX.x * 2.0 * mix(thin, 0.075, snow) + along * VERTEX.y * 2.0 * tall;
				float cycle = smoothstep(0.0, 0.05, life) * (1.0 - smoothstep(FALLS - 0.03, FALLS, life));
				opacity = (1.0 - smoothstep(wide * 0.30, wide * 0.5, range)) * smoothstep(0.5, 1.2, near) * density * cycle * mix(mix(0.72, 0.40, smoothstep(3.0, 14.0, near)) * smoothstep(1.2, 4.0, near), 0.85, snow);
			}
		}
	} else if (drips > 0.02) {
		// A spot on the rim of something high: there it gathers, lets go, and falls.
		float pace = 0.42 + 0.5 * own;
		float life = fract(rain_time * pace + pick(id + 3.0));
		vec2 cell = rain_origin + floor(seed * 45.0) + 2.0;
		int way = int(pick(id + 61.0) * 3.999);
		vec2 out_ = way == 0 ? vec2(1.0, 0.0) : way == 1 ? vec2(-1.0, 0.0) : way == 2 ? vec2(0.0, 1.0) : vec2(0.0, -1.0);
		float high = floor_at(cell);
		float low = max(floor_at(cell + out_), sea_at(cell + out_));
		if (high - low > 1.6 && high - low < 12.0 && pick(id + 17.0) < drips) {
			vec2 b = cell + out_ * 0.56 + vec2(out_.y, out_.x) * (pick(id + 83.0) - 0.5);
			float t = max(life - 0.25, 0.0) / pace;
			float y = high - 0.35 - 0.5 * 9.8 * t * t;
			float near = distance(vec3(b.x, y, b.y), CAMERA_POSITION_WORLD);
			float size = max(0.016, near * 0.0018) * smoothstep(0.0, 0.25, life);
			vec3 side = INV_VIEW_MATRIX[0].xyz;
			pos = vec3(b.x, y, b.y) + side * VERTEX.x * 2.0 * size + vec3(0.0, 1.0, 0.0) * VERTEX.y * 2.0 * size * (1.2 + 3.0 * min(t, 0.6));
			stop_height = low;
			opacity = 0.8 * smoothstep(0.5, 1.2, near);
		}
	}
	streak_height = pos.y;
	falls = pos;
	VERTEX = pos - rain_center;
}

void fragment() {
	if (opacity < 0.01 || kind != 1.0 && streak_height <= stop_height || in_hull(falls)) { discard; }
	float shape;
	if (kind == 1.0) {
		// Five droplets hop out of it all round, the outer ones lower: a crown, for a moment.
		vec2 p = vec2((UV.x - 0.5) * 2.0, (1.0 - UV.y) * 1.4);
		float t = age * 4.6;
		shape = 0.0;
		for (int i = 0; i < 5; i++) {
			float k = (float(i) - 2.0) * 0.5 + (fract(own * 7.0 + float(i) * 0.37) - 0.5) * 0.16;
			vec2 at = vec2(k * (0.12 + 0.72 * t), (1.75 - 0.75 * k * k + 0.5 * fract(own * 13.0 + float(i) * 0.61)) * t - 2.3 * t * t);
			float r = 0.055 + 0.035 * fract(own * 5.0 + float(i) * 0.53);
			shape = max(shape, (1.0 - smoothstep(r * 0.6, r, distance(p, at))) * step(0.0, at.y));
		}
		shape *= 1.0 - smoothstep(0.20, 0.34, age);
	} else if (snow > 0.5) {
		shape = 1.0 - smoothstep(0.25, 0.5, length(UV - vec2(0.5)));
	} else {
		// Round and bright below, thin above.
		float u = abs(UV.x - 0.5) * 2.0;
		float v = kind == 2.0 ? 0.5 + UV.y * 0.5 : UV.y;
		shape = (1.0 - smoothstep(0.35 + 0.6 * v, 0.45 + 0.75 * v, u)) * smoothstep(0.0, 0.75, v) * (1.0 - smoothstep(0.93, 1.0, UV.y));
		shape *= 0.55 + 0.45 * smoothstep(0.55, 0.85, v);
	}
	ALBEDO = mix(mix(vec3(0.42, 0.55, 0.76), vec3(0.84, 0.92, 0.94), daylight), mix(vec3(0.7, 0.76, 0.9), vec3(1.0), daylight), snow);
	ALPHA = shape * opacity;
}
