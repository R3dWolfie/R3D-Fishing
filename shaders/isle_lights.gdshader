shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// The lamps an island has when it gets sparks. Alpha below 1 in the paint is glass. UV.x is a lamp's turn,
// from 0 to 1, as they come on along the string. UV.y turns things round a pole: 1 a ring of lanterns,
// 2 moths.

instance uniform float since = -1.0;              // seconds since the lamps came on. Below 0: off
instance uniform float shine = 0.0;               // fades when they go out
varying float glass;
varying float lit;

void vertex() {
	glass = 1.0 - COLOR.a;
	lit = smoothstep(UV.x * 4.0, UV.x * 4.0 + 0.45, since) * shine;
	float turn = 0.0;
	if (UV.y > 0.5 && UV.y < 1.5) {
		turn = TIME * 0.55 * shine;
	} else if (UV.y > 1.5) {
		turn = TIME * (1.1 + UV2.y * 0.7);
		VERTEX.y += sin(TIME * (2.3 + UV2.y * 2.0) + UV2.y * 20.0) * 0.16;
		VERTEX.y -= (1.0 - shine) * 1.3;
	}
	if (turn != 0.0) {
		float s = sin(turn);
		float k = cos(turn);
		VERTEX.xz = mat2(vec2(k, s), vec2(-s, k)) * (VERTEX.xz - CUSTOM0.xz) + CUSTOM0.xz;
		NORMAL.xz = mat2(vec2(k, s), vec2(-s, k)) * NORMAL.xz;
	}
}

void fragment() {
	vec3 col = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = mix(col, col * 0.45 + 0.22, glass * (1.0 - lit));
	EMISSION = col * glass * lit * 2.3;
	ROUGHNESS = 0.85;
}
