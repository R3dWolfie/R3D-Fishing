shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, shadows_disabled;
// Leaves in autumn and petals in spring, drifting around the camera. The script
// only moves the centre; each one's path comes from world time.
global uniform vec4 wind;
#include "hull_dry.gdshaderinc"
uniform vec3 drift_center;
uniform float drift_time;
uniform float amount = 0.0;
uniform bool petals = false;
varying vec3 colour;
varying float keep;
varying vec3 there;

float pick(float n) {
	return fract(sin(n * 12.9898 + 4.1) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID);
	float life = fract(drift_time * (0.035 + pick(id + 3.0) * 0.03) + pick(id + 7.0));
	vec2 seed = vec2(pick(id + 11.0), pick(id + 23.0));
	vec2 at = drift_center.xz + mod(seed * 36.0 - drift_center.xz, 36.0) - 18.0;
	float y = drift_center.y + 9.0 - life * 12.0;
	float s = drift_time * (0.7 + pick(id + 31.0) * 0.5) + id;
	at += wind.xy * wind.z * life * 3.5 + vec2(sin(s), cos(s * 0.8)) * 0.7;
	y += sin(s * 1.7) * 0.25;
	float range = length(at - CAMERA_POSITION_WORLD.xz);
	keep = step(pick(id + 41.0), amount) * smoothstep(0.0, 0.08, life) * (1.0 - smoothstep(0.85, 1.0, life)) * (1.0 - smoothstep(13.0, 18.0, range));
	// Each one tumbles as it falls.
	float a = s * 1.3;
	float b = s * 0.9 + 1.0;
	mat3 spin = mat3(vec3(cos(a), sin(a) * sin(b), -sin(a) * cos(b)), vec3(0.0, cos(b), sin(b)), vec3(sin(a), -cos(a) * sin(b), cos(a) * cos(b)));
	vec3 corner = spin * vec3(VERTEX.x, VERTEX.y * 0.62, 0.0) * (petals ? 0.07 : 0.11) * keep;
	NORMAL = spin * vec3(0.0, 0.0, 1.0);
	float hue = pick(id + 53.0);
	colour = petals ? mix(vec3(0.98, 0.55, 0.68), vec3(1.0, 0.9, 0.93), hue)
		: mix(mix(vec3(0.75, 0.16, 0.05), vec3(0.86, 0.45, 0.06), hue), vec3(0.95, 0.72, 0.18), step(0.8, hue));
	there = vec3(at.x, y, at.y) + corner;
	VERTEX = there - drift_center;
}

void fragment() {
	if (keep < 0.01 || in_hull(there)) { discard; }
	vec2 p = UV - 0.5;
	// A leaf comes to a point at both ends; a petal is round with a notch.
	float shape = petals ? length(p * vec2(1.0, 1.25)) - 0.42 + 0.12 * step(0.38, UV.y) * (1.0 - smoothstep(0.0, 0.08, abs(p.x)))
		: abs(p.x) * 2.0 + p.y * p.y * 3.2 - 0.95;
	if (shape > 0.0) { discard; }
	ALBEDO = pow(colour, vec3(2.2));
	ROUGHNESS = 1.0;
	BACKLIGHT = ALBEDO * 0.4;
}
