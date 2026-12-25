shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_disabled;
// Snow that somebody rolled and patted: lumpy, blue in the shade, a glint here and there.
// COLOR.a below 1 is a bit of grass or sand that came along.
instance uniform float wet = 0.0;                 // 1 when it melts: darker, smooth, a little glassy
varying vec3 at;
varying vec3 out_way;

float h31(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float lumps(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	at = VERTEX * length(MODEL_MATRIX[1].xyz);
	out_way = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	float bump = lumps(at * 7.0) * 0.65 + lumps(at * 17.0) * 0.35;
	vec3 lean = vec3(lumps(at * 7.0 + 3.1), lumps(at * 7.0 + 7.7), lumps(at * 7.0 + 11.3)) - 0.5;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(lean, 0.0)).xyz * 0.55 * (1.0 - wet * 0.7));
	float up = normalize(out_way).y;
	vec3 snow = mix(vec3(0.60, 0.70, 0.86), vec3(0.90, 0.93, 0.97), smoothstep(-0.9, 0.45, up + (bump - 0.5) * 0.5));
	snow = mix(snow, vec3(0.62, 0.72, 0.82), wet * 0.45);
	vec3 c = mix(pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)), snow, step(0.99, COLOR.a));
	// Glints that come and go as you walk past.
	vec3 cell = floor(at * 60.0);
	float spark = h31(cell);
	float turn = fract(spark * 91.7 + dot(VIEW, vec3(3.1, 5.3, 2.7)));
	float glint = step(0.975, spark) * smoothstep(0.90, 1.0, turn) * smoothstep(5.0, 1.2, length(VERTEX)) * step(0.99, COLOR.a);
	ALBEDO = c;
	EMISSION = vec3(0.9, 0.95, 1.0) * glint * 0.8;
	ROUGHNESS = mix(0.95, 0.35, wet);
}
