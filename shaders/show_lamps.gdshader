shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Lamps that come up and go down slowly. The paint is in the corners' colours, and the less alpha
// a colour has the more of it is a lamp.

instance uniform float lit = 0.0;

void fragment() {
	vec3 col = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float lamp = 1.0 - COLOR.a;
	ALBEDO = mix(col, col * 0.75 + 0.12, lamp * (1.0 - lit));
	EMISSION = col * lamp * lit * 2.1;
	ROUGHNESS = 0.9;
}
