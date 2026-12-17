shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D rain_floor : filter_nearest, repeat_disable;
uniform vec2 rain_origin;
uniform vec3 rain_center;
uniform float rain_time;
uniform float rain_amount;
uniform int drop_count = 2400;
global uniform vec4 wind;
global uniform float wave_time;
global uniform float daylight;
varying float opacity;
varying float ring;
varying float stop_height;
varying float streak_height;

float pick(float n) {
	return fract(sin(n * 12.9898 + 52.2) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID);
	bool splash = INSTANCE_ID >= drop_count;
	float pace = 0.66 + pick(id + 9.0) * 0.48;
	float life = fract(rain_time * pace + pick(id + 71.0));
	vec2 seed = vec2(pick(id + 12.0), pick(id + 39.0));
	vec2 at = rain_center.xz + mod(seed * 42.0 - rain_center.xz, 42.0) - 21.0;
	float y = rain_center.y + 12.0 - life * 24.0;
	vec2 slant = vec2(0.032, -0.012) + wind.xy * wind.z * 0.14;
	at += slant * (12.0 - y + rain_center.y);
	vec2 uv = (at - rain_origin + vec2(0.5)) / 49.0;
	float ground = texture(rain_floor, uv).r;
	float sea = 0.16 * sin(at.x * 0.23 + wave_time * 0.9)
		+ 0.12 * sin(at.y * 0.31 - wave_time * 1.1 + at.x * 0.1)
		+ 0.06 * sin((at.x + at.y) * 0.6 + wave_time * 1.7);
	stop_height = max(ground, sea);
	float range = length(at - CAMERA_POSITION_WORLD.xz);
	float fade = 1.0 - smoothstep(10.0, 21.0, range);
	float nearby = smoothstep(0.45, 1.3, length(vec3(at.x, y, at.y) - CAMERA_POSITION_WORLD));
	float density = smoothstep(0.0, 0.65, rain_amount - pick(id + 91.0) * 0.68);
	ring = splash ? life : -1.0;
	vec3 pos;
	if (splash) {
		float size = mix(0.08, 0.35, life);
		pos = vec3(at.x + VERTEX.x * size, stop_height + 0.038, at.y + VERTEX.y * size);
		opacity = fade * (1.0 - life) * density * 0.58 * step(sea + 0.14, ground);
	} else {
		float tall = 0.45 + pick(id + 19.0) * 0.57;
		vec3 side = INV_VIEW_MATRIX[0].xyz;
		pos = vec3(at.x, y, at.y) + side * (VERTEX.x * (0.032 + 0.021 * pick(id + 29.0)));
		pos += vec3(-slant.x, 1.0, -slant.y) * VERTEX.y * tall;
		float cycle = smoothstep(0.0, 0.085, life) * (1.0 - smoothstep(0.91, 1.0, life));
		opacity = fade * nearby * density * cycle * 0.49;
	}
	streak_height = pos.y;
	VERTEX = pos - rain_center;
}

void fragment() {
	if (ring < 0.0 && streak_height <= stop_height) { discard; }
	float shape = 1.0 - smoothstep(0.14, 0.51, abs(UV.x - 0.5));
	if (ring >= 0.0) {
		float radius = length(UV - vec2(0.5));
		shape = 1.0 - smoothstep(0.035, 0.09, abs(radius - 0.35));
	} else {
		shape *= smoothstep(0.02, 0.3, UV.y) * (1.0 - smoothstep(0.65, 1.0, UV.y));
	}
	ALBEDO = mix(vec3(0.49, 0.66, 0.78), vec3(0.84, 0.92, 0.91), daylight);
	ALPHA = shape * opacity;
}
