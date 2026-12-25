shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Corals, weed and rock of the reef. Dark at the foot, light at the tips; the net of light
// from the waves runs over them by day, and by night their tips glow a little by themselves.

#include "answer.gdshaderinc"
#include "wind.gdshaderinc"
#include "hull_dry.gdshaderinc"
#include "undersea.gdshaderinc"
global uniform float daylight;
uniform bool simple = false;          // no net of light, for slow computers
uniform int motion = 0;
uniform bool lace = false;            // a sheet with holes: the fans
uniform float shades = 0.45;          // how dark the foot is
uniform float mottle = 0.0;           // patches of lighter and darker weed
uniform float bloom = 0.0;            // how much the tips glow at night
varying vec3 wash;
varying float deep;
varying vec3 where;
varying float tall;

void vertex() {
	tall = VERTEX.y;
	vec3 root = MODEL_MATRIX[3].xyz;
	float phase = root.x * 0.51 + root.z * 0.31;
	deep = smoothstep(13.0, 49.0, -root.y);
	wash = INSTANCE_CUSTOM.rgb;
	if (motion == 1 || motion == 2) {
		float bend = VERTEX.y * VERTEX.y * (motion == 2 ? 0.028 : 0.15);
		VERTEX += wind_horizontal(MODEL_MATRIX, wind_swell(root) * bend);
	} else if (motion == 3 && VERTEX.y > 0.4) {
		float angle = 0.08 + 0.54 * (0.5 + 0.5 * sin(wave_time * 0.52 + phase));
		mat2 turn = mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle)));
		VERTEX.yz = turn * (VERTEX.yz - vec2(0.4, -0.57)) + vec2(0.4, -0.57);
		NORMAL.yz = turn * NORMAL.yz;
	} else if (motion == 4) {
		float slot = round(VERTEX.y);
		float height = mod(slot + wave_time * 0.84 + phase, 6.0);
		float size = smoothstep(0.0, 0.6, height) * (1.0 - smoothstep(4.8, 6.0, height));
		VERTEX.y = height + (VERTEX.y - slot) * size;
		VERTEX.xz = VERTEX.xz * size + wind_horizontal(MODEL_MATRIX, wind_swell(root - vec3(0.0, height, 0.0)) * height * 0.11).xz;
	}
	if (INSTANCE_CUSTOM.a > 0.5) {
		VERTEX = vec3(0.0);
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (in_hull(where)) { discard; }
	vec3 c = pow(max(COLOR.rgb * wash, vec3(0.0)), vec3(2.2));
	c = max(mix(vec3(dot(c, vec3(0.30, 0.55, 0.15))), c, 1.18), vec3(0.0));
	float hole = 0.0;
	if (lace) {
		// Ribs that fork outward, and a net of thinner ones between them.
		vec2 p = UV * vec2(9.0, 7.0);
		p.x += 0.25 * sin(p.y * 2.1);
		vec2 i = floor(p);
		vec2 f = fract(p);
		float near = 8.0;
		float next = 8.0;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 o = vec2(float(x), float(y));
				vec2 to = o + 0.5 + 0.40 * sin(6.283 * under_hash(i + o)) - f;
				float d = dot(to, to);
				if (d < near) { next = near; near = d; } else if (d < next) { next = d; }
			}
		}
		float rib = sqrt(next) - sqrt(near);
		float wide = mix(0.42, 0.20, UV.y);
		hole = smoothstep(wide - 0.05, wide + 0.05, rib);
		if (hole > 0.5 && UV.y > 0.06) { discard; }
		c *= mix(1.22, 0.72, smoothstep(0.0, wide, rib));
	}
	float foot = smoothstep(-0.1, 0.75, tall);
	if (mottle > 0.0) {
		vec3 q = where * 2.1 + 0.8 * sin(where.yzx * 2.7);
		c *= 1.0 + mottle * (sin(q.x * 1.7) * sin(q.y * 2.3 + 1.0) + 0.7 * sin(q.z * 4.1 + q.x * 3.0) * sin(q.y * 5.0));
	}
	if (motion != 2 && motion != 4) {
		c *= mix(1.0 - shades, 1.06, foot);
	}
	float glow = 1.0 - COLOR.a;
	if (motion == 2) {
		glow *= deep;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	float lit = answer(where);
	EMISSION = c * ((1.0 - COLOR.a) * lit * 6.0 + glow * 2.3 + (motion == 4 ? 0.0 : 0.11 * (1.0 - deep))) + answer_light(where, c);
	if (motion != 4) {
		vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		EMISSION += (c * 0.7 + vec3(0.05, 0.14, 0.15)) * rim * (0.08 + 0.45 * daylight);
		float reach = sea_net_reach(-where.y, daylight) * (1.0 - smoothstep(18.0, 28.0, length(VERTEX)));
		if (reach > 0.01 && !simple) {
			EMISSION += vec3(0.85, 1.0, 0.78) * sea_net(where.xz * 1.12 + where.y * 0.35, wave_time) * reach * clamp(dot(NORMAL, up) + 0.25, 0.0, 1.0) * (c + 0.03) * 1.1;
		}
		float dark = 1.0 - smoothstep(0.06, 0.36, daylight);
		EMISSION += c * (0.35 + 0.65 * sin(where.x * 0.7 + where.z * 0.5 + wave_time * 0.5) * 0.5 + 0.3) * bloom * dark * smoothstep(0.35, 1.1, tall) * 0.45;
		BACKLIGHT = c * (motion == 1 ? 0.35 : 0.12);
	}
}
