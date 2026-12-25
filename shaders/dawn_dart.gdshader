shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Many small fish that dart off all one way (-Z), just below the surface. What makes each its own
// comes in INSTANCE_CUSTOM: when it starts, how quick it is, how far aside, how deep.
uniform float since = 0.0;
varying float back_;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float s = since - own.r * 1.9;
	float along = -9.0 + max(s, 0.0) * (9.0 + 5.0 * own.g) + 2.2 * max(s, 0.0) * max(s, 0.0);
	float size = mix(0.8, 1.5, fract(own.g * 7.3)) * smoothstep(0.0, 0.25, s) * (1.0 - smoothstep(2.3, 2.9, s));
	back_ = smoothstep(-0.03, 0.05, VERTEX.y);
	vec3 p = VERTEX * size;
	float beat = since * (34.0 + 12.0 * own.b) + own.r * 40.0;
	p.x += 0.055 * size * sin(beat - VERTEX.z * 11.0) * smoothstep(-0.15, 0.25, VERTEX.z);
	p.x += (own.b - 0.5) * 11.0 + 0.25 * sin(s * 3.0 + own.g * 9.0);
	p.y += -0.20 - 1.15 * own.a;
	p.z -= along;
	VERTEX = p;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c;
	// A little of the night sky on their backs, or one wouldn't see them at all.
	EMISSION = c * mix(0.10, 0.34, back_);
}
