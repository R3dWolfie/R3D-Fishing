shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// A small sail that fills and goes slack. UV runs across and down from the pole it hangs from.
global uniform float wave_time;
uniform vec2 size = vec2(1.3, 1.0);
uniform float full = 1.0;              // 1 full of wind, 0 it just hangs

vec3 cloth(vec2 uv) {
	float u = uv.x * 2.0 - 1.0;
	float v = uv.y;
	float slack = 1.0 - full;
	float round_ = 1.0 - u * u;
	vec3 p = vec3(u * 0.5 * size.x, -v * size.y, 0.0);
	// Its lower corners are tied, so it's the middle that blows out.
	float out_ = round_ * (0.52 * sin(PI * pow(v, 0.72)) + 0.30 * v * v);
	p.z -= full * out_ * (0.92 + 0.08 * sin(wave_time * 1.3));
	p.z -= full * 0.022 * sin(wave_time * 6.1 + u * 5.0 - v * 4.0) * v * (0.4 + 0.6 * round_);
	p.y += full * 0.13 * v * v * round_;
	// Hanging: soft folds that come together in the corners, and the hem sinks in the middle.
	float fold = sin(u * 11.0 + 1.6 * sin(v * 2.2 + u * 2.0)) * (0.25 + 0.75 * v) * (0.35 + 0.65 * round_);
	p.z += slack * (0.055 * fold + 0.03 * sin(u * 23.0 + v * 3.0) * v * round_);
	p.x *= 1.0 - slack * 0.05 * sin(PI * v);
	p.y -= slack * 0.085 * v * round_ + slack * 0.012 * abs(sin(u * 9.42)) * (1.0 - v);
	p.z += slack * 0.014 * sin(wave_time * 0.8) * v;
	return p;
}

void vertex() {
	vec3 p = cloth(UV);
	vec3 a = cloth(UV + vec2(0.012, 0.0)) - cloth(UV - vec2(0.012, 0.0));
	vec3 b = cloth(UV + vec2(0.0, 0.012)) - cloth(UV - vec2(0.0, 0.012));
	VERTEX = p;
	NORMAL = normalize(cross(b, a));
}

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	// Stitches along the seams.
	vec2 at = UV * vec2(16.0, 12.0);
	float seam = min(abs(fract(at.x / 5.0) - 0.0) * 5.0, abs(fract(at.y / 4.0) - 0.0) * 4.0);
	float stitch = step(seam, 0.16) * step(0.45, fract((at.x + at.y) * 1.6));
	ALBEDO = mix(c, vec3(0.25, 0.14, 0.09), 0.55 * stitch);
	ROUGHNESS = 1.0;
	// A low light behind it shines through.
	BACKLIGHT = c * 0.45;
}
