shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// A soft light round each open eye, so that one sees from very far off when one opens.
// The same places as in great.gdshaderinc.
uniform float unit = 10.5;
uniform float lids[12];
uniform float gleam = 0.0;
varying float shine;
const vec4 EYES[6] = {vec4(1.205, 1.080, -3.519, 0.160), vec4(1.280, 0.980, -2.484, 0.245), vec4(2.085, 0.920, -1.352, 0.305), vec4(2.543, 0.980, -0.221, 0.240), vec4(2.791, 1.120, 0.582, 0.175), vec4(2.626, 1.320, 1.210, 0.125)};

void vertex() {
	int k = int(UV2.x + 0.5);
	vec4 e = EYES[k % 6];
	float side = k > 5 ? -1.0 : 1.0;
	e.x *= side;
	vec3 at = (MODEL_MATRIX * vec4(e.xyz, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - at;
	float off = length(to);
	to /= off;
	vec3 out_ = normalize(mat3(MODEL_MATRIX) * vec3(side * 0.92, 0.10, -0.38));
	shine = gleam * mix(0.15, 1.0, smoothstep(90.0, 320.0, off)) * smoothstep(0.75, 0.15, lids[k]) * smoothstep(-0.05, 0.35, dot(out_, to));
	// A bit in front of the eye, or half of it would be in her head.
	at += (to + out_) * e.w * unit * 1.3;
	float wide = e.w * unit * 1.9 + off * 0.0085;
	at += (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * wide * step(0.001, shine);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float far = length(UV * 2.0 - 1.0);
	float soft = pow(max(0.0, 1.0 - far), 2.2);
	ALBEDO = (vec3(1.0, 0.62, 0.16) * soft + vec3(1.0, 0.92, 0.66) * smoothstep(0.30, 0.08, far) * 0.9) * shine;
	FOG = vec4(0.0);
}
