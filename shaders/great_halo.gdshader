shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// Far out one can't look into the water. What one sees of the light down there is what the waves
// hand on: from each stripe a soft path of light runs over the sea towards whoever looks at it,
// bent and broken by the swell, like the one under the moon.
global uniform float wave_time;
#include "sea_level.gdshaderinc"
#include "great_line.gdshaderinc"
uniform float lit = 0.0;
uniform float pulse = -1000.0;
varying float l;
varying float s_;
varying float much;
varying float near;                  // 0 over her, 1 at our feet
varying float off_;

void vertex() {
	vec3 middle;
	mat3 turn;
	s_ = UV.x * 1501.5;
	frame_at(s_, middle, turn);
	float r = thick_at(UV.x) * unit;
	float deep = sea_level.x - (middle.y + r);
	vec2 to = CAMERA_POSITION_WORLD.xz - middle.xz;
	off_ = length(to);
	l = UV2.x;
	near = UV.y;
	// Close by the band on the water shows it better.
	// From high up there are no such paths: one looks down into the water.
	much = (1.0 - smoothstep(7.0, 26.0, CAMERA_POSITION_WORLD.y)) * smoothstep(-4.0, 2.0, deep) * exp(-max(deep, 0.0) / 30.0) * smoothstep(120.0, 260.0, off_) * smoothstep(0.0, 0.05, UV.x) * smoothstep(1.0, 0.85, UV.x);
	vec2 p = middle.xz + to * (0.93 * pow(near, 0.5));
	// A little over the water: far out the sea is only roughly the same shape as this.
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p.x, sea_high(p) + 0.10 + 0.0045 * distance(p, CAMERA_POSITION_WORLD.xz), p.y, 1.0)).xyz;
}

void fragment() {
	if (much < 0.004) { discard; }
	float far = max(length(VERTEX), 4.0);
	// The swell bends it, more the nearer it comes to us, and breaks it into flat glints.
	float wave = log(far) * 15.0;
	float bent = (sea_noise(vec2(wave * 0.45 + wave_time * 0.6, s_ * 0.004)) - 0.5) * (0.5 + 2.6 * near);
	float run = (l + bent) / 6.2 - 0.095;
	float ph = fract(run) - 0.5;
	float own = sea_hash(vec2(floor(run), 3.0));
	float soft = 0.13 + 0.09 * near;
	float line = exp(-pow(abs(ph / soft), 2.0)) * (0.65 + 0.35 * own);
	float glints = sea_noise(vec2(s_ * 0.05 + own * 20.0, wave * 2.3 + wave_time * 1.7)) * 0.65 + sea_noise(vec2(s_ * 0.13, wave * 5.1 - wave_time * 2.3)) * 0.35;
	float broken = mix(0.75 + 0.35 * glints, smoothstep(0.40, 0.72, glints) * 1.25, smoothstep(0.0, 0.30, near));
	// On the screen it reaches a hand down from the horizon, however far off she is.
	float down = 2.6 / far;
	float falls = exp(-pow(down / 0.075, 1.3)) * smoothstep(1.0, 0.85, near);
	float beat = 0.55 + 0.75 * exp(-pow(abs((s_ - pulse) / 190.0), 2.0));
	float glow = line * broken * falls * much * lit * beat * smoothstep(lit_from, lit_from + 90.0, s_);
	ALBEDO = mix(vec3(1.0, 0.42, 0.09), vec3(1.0, 0.64, 0.26), min(glow, 1.0)) * glow * 0.80;
	FOG = vec4(0.0);
}
