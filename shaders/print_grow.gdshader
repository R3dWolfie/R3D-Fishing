shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// A print on its way up: nothing above `cut`, and where it's cut you see the layer that was laid last.
// Vertex colour paint like everywhere, alpha below 1 glows.
instance uniform float cut = 1000.0;                       // height in the model's own space
instance uniform vec4 fresh : source_color = vec4(1.0);     // colour of the top layer
uniform float glow_strength = 1.3;
varying float tall;
varying vec3 where;

void vertex() {
	tall = VERTEX.y;
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (tall > cut) { discard; }
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float shine = (1.0 - COLOR.a) * glow_strength;
	if (!FRONT_FACING) {
		// The inside, seen through the open top, is painted like the lid that belongs on it.
		vec3 up = normalize(MODEL_MATRIX[1].xyz);
		vec3 on = (MODEL_MATRIX * vec4(0.0, cut, 0.0, 1.0)).xyz;
		vec3 eye = CAMERA_POSITION_WORLD;
		vec3 way = where - eye;
		float slope = dot(way, up);
		if (cut > 900.0 || slope > -0.0001) { discard; }
		vec3 lid = eye + way * (dot(on - eye, up) / slope);
		NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
		vec3 local = (inverse(MODEL_MATRIX) * vec4(lid, 1.0)).xyz;
		float row = abs(fract((local.x + local.z) * 62.0) - 0.5) * 2.0;
		c = fresh.rgb * mix(0.80, 1.06, smoothstep(0.1, 0.5, row));
		shine = 0.0;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * shine;
}
