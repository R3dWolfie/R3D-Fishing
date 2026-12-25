shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Feather stars: closed like umbrellas on their stones by day. At night they swim up, open,
// and that's a firework. CUSTOM0: an arm (its angle, how far along, which one, 1), or an
// eyelid (its middle, 2). Custom data: which of the eight.
#include "night.gdshaderinc"
const int MANY = 16;
uniform vec3 middle;
uniform vec4 bursts[MANY];
uniform vec4 looks[MANY];
varying vec3 where;
varying float lift;
varying float body;
varying vec3 hue;

void vertex() {
	int n = int(INSTANCE_CUSTOM.x * 8.0 + 0.25);
	float own = INSTANCE_CUSTOM.y;
	vec4 one = bursts[n];
	vec4 two = bursts[n + 8];
	vec3 bed = MODEL_MATRIX[3].xyz - middle + vec3(0.0, 0.30, 0.0);
	float t1 = (phase - one.w) * seconds;
	float t2 = (phase - two.w) * seconds;
	bool night = phase >= 0.0;
	float home = night ? upto(0.845 + 0.04 * own, 0.965) : 1.0;
	vec3 wait = mix(one.xyz, two.xyz, 0.5) * vec3(0.8, 0.0, 0.8) + vec3(0.0, 2.6 + 1.2 * own + 0.2 * sin(wave_time * 0.8 + own * 9.0), 0.0);
	vec3 at = bed;
	at = mix(at, one.xyz, night ? smoothstep(-7.0, -0.1, t1) : 0.0);
	at = mix(at, wait, night ? smoothstep(3.0, 11.0, t1) : 0.0);
	at = mix(at, two.xyz, night ? smoothstep(-6.5, -0.1, t2) : 0.0);
	at.y -= night ? 0.10 * clamp(t2, 0.0, 12.0) : 0.0;
	at = mix(at, bed, home);
	float open = night ? max(smoothstep(-0.2, 1.8, t1) * (1.0 - 0.62 * smoothstep(3.5, 10.0, t1)), smoothstep(-0.2, 1.8, t2)) : 0.0;
	open *= 1.0 - smoothstep(-6.5, -4.5, t2) * (1.0 - smoothstep(-0.2, 1.0, t2)) * (night ? 0.85 : 0.0);
	open *= (1.0 - home) * (1.0 - 0.8 * shy);
	float swims = night ? (smoothstep(-7.0, -6.0, t1) * (1.0 - smoothstep(-0.8, 0.0, t1)) + smoothstep(3.0, 5.0, t1)) : 0.0;
	swims = clamp(swims, 0.0, 1.0) * (1.0 - home);
	vec3 v = VERTEX;
	vec3 nn = NORMAL;
	if (CUSTOM0.w > 0.5 && CUSTOM0.w < 1.5) {
		// One arm: a bow from the cup. Closed it stands up, open it lies back and curls at the end.
		float far = CUSTOM0.y;
		float odd = mod(CUSTOM0.z, 2.0) * 3.14159;
		float stroke = sin(wave_time * 2.1 + odd + own * 9.0) * swims * 0.42;
		float bend0 = mix(0.46, 1.05, open) + stroke * 0.5;
		float bend1 = mix(-1.02, 0.62, open) + stroke;
		float a = bend0 + bend1 * far;
		float mid_ = bend0 + bend1 * far * 0.5;
		float run = far * 1.05;
		vec2 out_ = vec2(cos(CUSTOM0.x), sin(CUSTOM0.x));
		vec3 way = vec3(out_.x * sin(a), cos(a), out_.y * sin(a));
		vec3 off = vec3(out_.x * cos(a), -sin(a), out_.y * cos(a));
		vec3 side = vec3(-out_.y, 0.0, out_.x);
		vec3 line = vec3(out_.x * sin(mid_), cos(mid_), out_.y * sin(mid_)) * run;
		vec3 p = v;
		v = vec3(out_.x * 0.07, 0.10, out_.y * 0.07) + line + side * p.x * mix(0.35, 1.0, max(open, swims * 0.6)) + off * p.z;
		nn = side * nn.x + way * nn.y + off * nn.z;
	} else if (CUSTOM0.w > 1.5) {
		v = CUSTOM0.xyz + (v - CUSTOM0.xyz) * mix(1.0, 0.02, night ? upto(0.03, 0.06) * (1.0 - home) : 0.0);
	}
	float spin = own * 6.3 + (night ? 0.18 * wave_time * swims * 0.0 : 0.0);
	v = turned(v, spin);
	nn = turned(nn, spin);
	VERTEX = v * (0.95 + 0.25 * own) + at - (MODEL_MATRIX[3].xyz - middle);
	NORMAL = normalize(nn);
	float flash = night ? smoothstep(-0.2, 0.5, t1) * exp(-max(t1, 0.0) * 0.30) + smoothstep(-0.2, 0.5, t2) * exp(-max(t2, 0.0) * 0.22) : 0.0;
	lift = (night ? upto(0.03, 0.08) * (1.0 - home) : 0.0) * (0.30 + 1.4 * flash) * (1.0 - 0.9 * shy);
	body = (night ? 0.10 * (1.0 - home) : 0.0) + 0.02 + 0.07 * dim * home;
	lift += 0.05 * dim * home;
	hue = looks[n].rgb;
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	// White paint takes the colour of its firework.
	float tinted = smoothstep(0.90, 0.97, min(COLOR.r, min(COLOR.g, COLOR.b)));
	c = mix(c, pow(hue, vec3(1.4)), tinted);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	EMISSION = c * (1.0 - COLOR.a) * 2.0 * lift + c * (body + 0.12 * lift) + answer_light(where, c);
}
