shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// The Low Sky: small round sleepers that rise from their hollow, hang still like stars, join
// into a picture that looks at whoever watches it, and drift down again.
// The copy's own place is its star, custom data its bed (x and z / 16 + 0.5, y / 4 + 0.5) and
// one of its own. `drawn` holds the pictures: a row for each, x and y, and 1 when it's in it.
#include "night.gdshaderinc"
uniform sampler2D drawn : filter_nearest, repeat_disable;
uniform float which = 0.0;
uniform vec3 middle;
uniform vec3 heart_of = vec3(0.0, 14.0, 0.0);       // the middle of the picture
uniform float across = 6.6;                          // half as wide as it gets
varying vec3 tint;
varying float strong;
varying float near_;
varying float asleep;
varying float own_;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	vec3 star = MODEL_MATRIX[3].xyz;
	vec3 bed = middle + vec3((own.x - 0.5) * 16.0, (own.y - 0.5) * 4.0, (own.z - 0.5) * 16.0);
	vec4 spot = texelFetch(drawn, ivec2(INSTANCE_ID, int(which + 0.5)), 0);
	float late = own.w * 0.13;
	float up = phase < 0.0 ? 0.0 : upto(0.03 + late, 0.20 + late) * (1.0 - upto(0.845 + late * 0.5, 0.975)) ;
	up *= 1.0 - 0.75 * shy;
	float join_ = between(0.47 + late * 0.35, 0.585 + late * 0.2, 0.80, 0.90) * spot.z;
	vec3 center = middle + heart_of;
	vec3 look = normalize(CAMERA_POSITION_WORLD - center);
	look = normalize(look * vec3(1.0, 0.65, 1.0));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), look));
	vec3 over = cross(look, side);
	vec3 place = center + (side * spot.x + over * spot.y) * across;
	vec3 at = mix(bed, star, up);
	// On the way they go round a little, like something stirred.
	float way = up * (1.0 - up) * 4.0;
	at.xz += vec2(cos(own.w * 40.0 + phase * 9.0), sin(own.w * 40.0 + phase * 9.0)) * 1.5 * way;
	at = mix(at, place, join_);
	at += vec3(sin(wave_time * 0.4 + own.w * 60.0), sin(wave_time * 0.5 + own.w * 90.0), cos(wave_time * 0.37 + own.w * 70.0)) * 0.05 * up * (1.0 - 0.75 * join_);
	vec3 seen = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	float away = length(seen);
	float size = mix(0.075, 0.115, fract(own.w * 7.1)) * (own.w > 0.93 ? 1.35 : 1.0);
	float shown = max(size, away * 0.0055);
	float still = up * (1.0 - join_);
	float twinkle = 1.0 - still * 0.40 * (0.5 + 0.5 * sin(wave_time * (1.0 + own.w) + own.w * 80.0));
	float shine = mix(0.13 + 0.06 * sin(wave_time * 0.7 + own.w * 6.3), 0.95, up);
	shine = mix(shine, spot.z > 0.5 ? 1.15 : 0.30, between(0.50, 0.60, 0.80, 0.90) * up);
	strong = shine * twinkle * through_haze(away * 0.8) * (1.0 + 2.5 * answer(at)) * (1.0 - 0.6 * shy) * outside(at);
	near_ = 1.0 - smoothstep(5.0, 11.0, away);
	asleep = 1.0 - smoothstep(0.1, 0.4, up);
	own_ = own.w;
	seen.xy += VERTEX.xy * shown * 2.6;
	seen.z += 0.10;
	VERTEX = seen;
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
	tint = mix(vec3(0.62, 0.80, 1.0), vec3(1.0, 0.88, 0.64), smoothstep(0.35, 0.75, fract(own.w * 3.7)));
	tint = mix(tint, vec3(1.0, 0.76, 0.40), join_ * 0.75);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float ball = 1.0 - smoothstep(0.33, 0.40, d);
	float shade = mix(1.0, 0.70, smoothstep(0.0, 0.40, d));
	float halo = pow(max(0.0, 1.0 - d), 2.6) * 0.34;
	// Close by, each of them has a face.
	vec2 q = vec2(abs(p.x), p.y);
	float eye = 1.0 - smoothstep(0.036, 0.052, length((q - vec2(0.115, 0.03)) * vec2(1.0, 1.0)));
	float line = (1.0 - smoothstep(0.012, 0.028, abs(length(q - vec2(0.115, 0.0)) - 0.062))) * step(0.0, p.y - 0.005);
	float smile = (1.0 - smoothstep(0.010, 0.024, abs(length(p - vec2(0.0, 0.085)) - 0.040))) * step(0.095, p.y);
	float face = max(mix(eye, line, asleep), smile) * near_;
	ALBEDO = tint * mix(1.12, 1.0, near_ * 0.4);
	ALPHA = clamp((ball * shade * (1.0 - 0.85 * face) + halo) * strong, 0.0, 1.0);
}
