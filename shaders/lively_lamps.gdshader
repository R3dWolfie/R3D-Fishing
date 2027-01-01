shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Lamps, tubes and bubbles of the evening things. The paint is in the corners' colours, and the
// less alpha a colour has the more of it is a lamp. `bubble` lets light climb up a tube.

instance uniform float lit = 0.0;
instance uniform float bubble = 0.0;
instance uniform float since = 0.0;
varying float high;

void vertex() {
	high = VERTEX.y;
}

void fragment() {
	vec3 col = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float lamp = 1.0 - COLOR.a;
	float climb = 1.0;
	if (bubble > 0.0) {
		climb = 0.72 + 0.55 * pow(0.5 + 0.5 * sin(high * 26.0 - since * 3.1), 3.0);
	}
	ALBEDO = mix(col, col * 0.42 + 0.30, lamp * (1.0 - lit));
	EMISSION = col * lamp * lit * 1.9 * climb;
	ROUGHNESS = 0.8;
}
