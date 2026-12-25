shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// A paper kite with its tail, in one mesh. UV.x is how far along the tail a point sits, in metres,
// and UV.y is 1 on the tail. The tail hangs where the wind and the kite's own flight take it, and
// a wave runs down it. The lantern at its end is lit when it gets dark.
uniform float dusk = 0.0;
instance uniform vec3 stream = vec3(0.0, -1.0, 0.0);      // in the world, where the tail goes
instance uniform float lively = 0.5;
instance uniform float seed = 0.0;
instance uniform float big = 1.0;
global uniform vec4 wind;

varying float glow;

void vertex() {
	glow = 1.0 - COLOR.a;
	float t = wind.w;
	if (UV.y > 0.5) {
		mat3 axes = mat3(MODEL_MATRIX);
		vec3 way = normalize(stream);
		vec3 side = normalize(cross(way, vec3(0.31, 0.12, 0.94)));
		vec3 other = cross(way, side);
		float d = UV.x;
		float out_ = smoothstep(0.0, 1.2, d);
		float run = d * 2.6 - t * (4.2 + 2.0 * lively) + seed * 7.0;
		vec3 off = way * d
			+ side * out_ * (0.13 + 0.20 * lively) * sin(run)
			+ other * out_ * (0.07 + 0.12 * lively) * sin(run * 0.73 + 1.3)
			+ vec3(0.0, -0.05 * d * d * (1.0 - 0.7 * lively), 0.0);
		vec3 scale_sq = vec3(dot(axes[0], axes[0]), dot(axes[1], axes[1]), dot(axes[2], axes[2]));
		VERTEX += transpose(axes) * (off * big) / max(scale_sq, vec3(0.000001));
	} else {
		float edge = clamp(length(VERTEX.xy) - 0.25, 0.0, 1.0);
		VERTEX.z += edge * (0.035 + 0.045 * lively) * sin(t * (9.0 + 5.0 * lively) + VERTEX.x * 5.0 + VERTEX.y * 3.0 + seed * 5.0);
	}
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 0.9;
	// Paper lets a little of the sky through, so its shaded side is never black. At night the
	// lantern behind it does the same.
	EMISSION = c * 0.10 * (1.0 - dusk) + c * glow * 4.5 * dusk + c * 0.17 * dusk;
}
