shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The thin line that joins the stars of a picture. `drawn` runs from 0 to 1 while it's drawn.
uniform float glow_strength = 2.0;
uniform float rows = 300.0;              // of real pixels in the picture, before it's blown up
instance uniform float drawn = 1.0;
instance uniform float shine = 0.3;
instance uniform float tail = 0.0;      // above 0 only so much of it shows behind the tip: a falling star
varying float side;
varying float along;
varying float low;
varying float thin;

void vertex() {
	vec3 d = normalize(mat3(MODEL_MATRIX) * VERTEX);
	vec3 way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	float pixel = 2.0 / (PROJECTION_MATRIX[1][1] * rows);
	float wide = 0.00062;
	float half_ = max(wide, pixel * 0.56);
	thin = 0.45 + 0.55 * wide / half_;
	low = smoothstep(0.015, 0.16, d.y);
	side = UV.x;
	along = UV.y;
	float far = length(VERTEX);
	vec3 world = CAMERA_POSITION_WORLD + d * far + normalize(cross(d, way)) * UV.x * half_ * far;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	if (along > drawn) { discard; }
	// A spark runs ahead while it's drawn.
	float tip = drawn < 0.999 ? exp(-(drawn - along) * 60.0) : 0.0;
	float seen = tail > 0.0 ? smoothstep(drawn - tail, drawn, along) * smoothstep(0.0, 0.1, along) * (1.0 - smoothstep(1.0, 1.4, drawn)) : 1.0;
	ALBEDO = vec3(0.42, 0.62, 1.0) * (1.0 - 0.6 * side * side) * low * thin * glow_strength * (shine + tip * 0.9) * seen * 0.5;
}
