shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_disabled;
// Eyes with their lids painted on. UV is the place on the ball seen from where it looks, UV2.x how
// much it faces that way, UV2.y which eye. CUSTOM0.x is how big, w how far it has grown in.
#include "answer.gdshaderinc"
#include "little_bend.gdshaderinc"
#include "little_paint.gdshaderinc"
uniform vec3 iris : source_color = vec3(0.95, 0.66, 0.12);
uniform float open[10];
uniform vec2 gaze = vec2(0.0);
uniform float pupil = 1.0;                   // 1 big and round, 0 a slit
uniform float shine = 0.0;                   // eyes in the dark
uniform float hard = 0.0;
uniform float cosy = 0.0;                    // the lower lid pushed up by a smile
uniform float droop = 0.0;                   // the lid hangs to the outside: sleepy. Below 0: up to something
varying float wide;
varying flat float outside;
varying flat float side;
varying flat float aside;                    // 1 when somebody looks at it right from the side
varying vec3 where;

// Where the edge of the upper lid is: up is open, in the end it hangs in a content little curve.
float upper(float x, float o) {
	float round_ = 1.0 - x * x;
	// Seen from the side the outer corner stays up, or half shut looks cross.
	float corner = smoothstep(0.15, 0.95, x * side) * 0.62 * aside * cosy * smoothstep(0.0, 0.3, o);
	return corner + mix(-0.12 - 0.26 * round_, 0.55 + 0.75 * round_, o) + (0.42 * round_ - 0.28) * (1.0 - o) * o;
}

float lower(float x, float o) {
	float round_ = 1.0 - x * x;
	return mix(-0.12 - 0.26 * round_, -0.70 - 0.60 * round_, smoothstep(0.0, 0.5, o)) + cosy * (0.16 + 0.62 * round_) * smoothstep(0.0, 0.5, o);
}

void vertex() {
	wide = open[int(UV2.y + 0.5)] * smoothstep(0.35, 1.0, CUSTOM0.w);
	side = UV2.y < 4.5 ? -1.0 : 1.0;
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	// Looked down at, straight lids look cross, so they hang at the outer corner then.
	outside = side * (droop + 0.26 * smoothstep(0.30, 0.75, eye.y / max(length(eye), 0.001))) * wide;
	aside = smoothstep(0.62, 0.94, abs(eye.x) / max(length(eye.xz), 0.001));
	float lid = max(smoothstep(-0.02, 0.06, UV.y + outside * UV.x - upper(UV.x, wide)), smoothstep(-0.02, 0.06, lower(UV.x, wide) - UV.y));
	VERTEX += NORMAL * CUSTOM0.x * 0.045 * lid;
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 d = UV;
	vec3 c;
	vec3 e = vec3(0.0);
	float over = d.y + outside * d.x - upper(d.x, wide);
	float below = lower(d.x, wide) - d.y;
	float lid = max(over, below);
	if (lid > 0.0) {
		c = mix(coat, light_, 0.35 + 0.3 * d.y);
		// It goes over into the light round the eye without a seam.
		c = mix(c, pale, 0.55 * smoothstep(0.80, 1.0, length(d)));
		// Lashes: a dark line where it ends.
		c = mix(c, vec3(0.05, 0.015, 0.02), 1.0 - smoothstep(0.045, 0.10, over > below ? over : below + 0.05));
	} else {
		vec2 q = d - gaze * 0.34;
		float r = length(q / vec2(1.0, 1.04));
		r = UV2.x < 0.0 ? 2.0 - r : r;             // round the back of the ball
		float slit = length(q / vec2(mix(0.16, 0.68, pupil), mix(0.62, 0.71, pupil)));
		// Lighter at the bottom, as if light fell in from above.
		c = mix(iris * vec3(0.62, 0.42, 0.30), iris * 1.15, smoothstep(0.45, -0.65, q.y));
		c *= 0.88 + 0.24 * cloud(vec2(atan(q.y, q.x) * 6.0, r * 2.0));
		c = mix(c, vec3(0.030, 0.012, 0.020), smoothstep(0.80, 0.90, r));
		vec3 dark = mix(vec3(0.012, 0.008, 0.016), iris * 0.16, smoothstep(0.1, -0.6, q.y) * pupil);
		c = mix(c, dark, 1.0 - smoothstep(0.92, 1.03, slit));
		c *= mix(0.55, 1.0, smoothstep(0.0, 0.30, -over));
		float glint = 1.0 - smoothstep(0.195, 0.225, length((d - vec2(-0.24, 0.34) - gaze * 0.16) / vec2(1.0, 1.15)));
		glint = max(glint, 0.85 * (1.0 - smoothstep(0.080, 0.105, distance(d, vec2(0.26, -0.24) + gaze * 0.16))));
		glint = max(glint, 0.6 * (1.0 - smoothstep(0.045, 0.065, distance(d, vec2(0.36, 0.02) + gaze * 0.16))));
		glint *= 1.0 - hard;
		c = mix(c, vec3(1.0), glint);
		e = c * (0.10 + 0.35 * glint) + mix(iris, vec3(1.0, 0.25, 0.08), hard) * smoothstep(0.95, 1.1, slit) * smoothstep(0.92, 0.78, r) * shine;
	}
	c = lid > 0.0 ? mix(c, c * vec3(0.46, 0.38, 0.46), hard) : c;
	ALBEDO = c;
	ROUGHNESS = 0.6;
	EMISSION = e + answer_light(where, c) * 0.5;
}
