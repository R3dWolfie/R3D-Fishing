shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// She swims just below the surface: what one sees of that from above. Her dark shape and the light of her
// stripes, spread by the water and broken by the waves. A band that lies on the sea over her.
global uniform float wave_time;
#include "sea_level.gdshaderinc"
#include "great_line.gdshaderinc"
uniform float lit = 0.0;
uniform float now = 0.0;
uniform float eye_wet = 0.0;
uniform float pulse = -1000.0;         // a wave of light that runs from the head to the tail
varying float l;
varying float side;
varying float deep;
varying float s_;
varying float flat_way;
varying vec3 at;

void vertex() {
	float s = UV.x * 1501.5;
	vec3 middle;
	mat3 turn;
	frame_at(s, middle, turn);
	vec2 way = normalize(turn[2].xz + vec2(0.0001, 0.0));
	float r = thick_at(UV.x) * unit;
	side = UV.y;
	vec2 p = middle.xz + vec2(-way.y, way.x) * side * r * 1.12;
	float sea = sea_high(p);
	deep = sea - (middle.y + r);
	// Where she goes steeply down or up there is no back to see from above.
	flat_way = 1.0 - smoothstep(0.22, 0.60, abs(turn[2].y));
	l = UV2.x;
	s_ = s;
	at = vec3(p.x, sea + 0.25, p.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	// Not where she sticks out of the water, and not from below.
	float there = smoothstep(-3.0, 3.0, deep) * exp(-max(deep, 0.0) / 19.0) * (1.0 - eye_wet) * flat_way;
	if (there < 0.01) { discard; }
	float far = length(VERTEX);
	// The waves bend what's below them: a little everywhere, and close by one sees each ripple of it.
	vec2 bent = vec2(sea_noise(at.xz * 0.21 + wave_time * 0.5), sea_noise(at.zx * 0.23 - wave_time * 0.4)) - 0.5;
	vec2 fine = vec2(sea_noise(at.xz * 0.95 + wave_time * 1.3), sea_noise(at.zx * 1.03 - wave_time * 1.1)) - 0.5;
	bent += fine * 0.55;
	float v = asin(clamp(abs(side), 0.0, 1.0)) / 3.14159;
	float run = (l + v * 7.5 + bent.x * 1.5) / 6.2;
	float own = sea_hash(vec2(floor(run), 3.0));
	float ph = fract(run) - 0.595;
	float soft = 0.042 + clamp(deep, 0.0, 30.0) * 0.0026 + 0.05 * smoothstep(120.0, 320.0, far);
	float ends = 0.70 * (0.70 + 0.30 * own);
	float line = exp(-pow(abs(ph / soft), 2.0)) * smoothstep(ends, ends - 0.22, v + bent.y * 0.10) * (1.0 + 0.5 * exp(-deep * 0.1));
	// Light through moving water draws together into a bright net.
	float net = 1.0 - smoothstep(0.0, 0.16, abs(sea_noise(at.xz * 0.52 + bent * 2.2 + wave_time * 0.35) - 0.5));
	net = max(net, 0.8 * (1.0 - smoothstep(0.0, 0.15, abs(sea_noise(at.zx * 1.10 - bent * 1.7 - wave_time * 0.5) - 0.5))));
	float near = 1.0 - smoothstep(60.0, 260.0, far);
	float broken = mix(0.62 + 0.55 * sea_noise(at.xz * 0.6 + vec2(wave_time * 0.9, -wave_time)), 0.20 + 1.05 * net, near);
	float shows = smoothstep(lit_from, lit_from + 60.0, s_);
	float glow = line * broken * lit * shows * (0.8 + 1.4 * exp(-pow(abs((s_ - pulse) / 95.0), 2.0)));
	float haze = 0.16 * lit * shows * smoothstep(1.0, 0.0, abs(side)) * (0.4 + 0.6 * mix(1.0, net, near));             // light that has lost its way in the water
	float edge = smoothstep(1.0, 0.84, abs(side) + bent.y * 0.12);
	vec3 gold = vec3(1.0, 0.50, 0.13);
	// Flat along the water many waves lie over each other: it dims, or it would be a sheet of light.
	float flat_ = smoothstep(0.0, 0.16, abs(normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz).y));
	glow *= mix(mix(0.42, 0.9, smoothstep(120.0, 320.0, far)), 1.0, flat_) * mix(1.0, 0.62, near);
	ALBEDO = gold * (glow * 0.95 + haze * 0.34) + vec3(1.0, 0.86, 0.55) * glow * glow * 0.22 + vec3(0.010, 0.020, 0.045);
	ALPHA = clamp(edge * there * (0.42 + glow * 0.9 + haze * 0.5), 0.0, 1.0) * mix(1.0, 0.8, smoothstep(200.0, 900.0, far));
}
