shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Everything small on decks and piers, drawn in batches. INSTANCE_CUSTOM: x both paints, y when it
// was last opened (+) or shut (-) or rung, z its own number, w 1 sheltered + 2 covered + 4 put out.
#include "wind.gdshaderinc"
#include "lamps.gdshaderinc"
#include "season.gdshaderinc"

global uniform vec3 homely_sky;
uniform vec4 dyes[32] : source_color;
uniform float wet = 0.0;

const int CLOTH = 1;
const int HANG = 2;
const int STEM = 3;
const int FOLD = 4;
const int GLOW = 5;
const int FLAG = 6;
const int BELL = 7;
const int FRY = 8;

varying flat vec4 coat;
varying flat float light;
varying flat float over;
varying flat float moving;
varying flat float flag;
varying vec3 cloth_at;

vec3 swing(vec3 v, vec3 hinge, vec2 lean) {
	// Leans a hanging thing by an angle on each axis, stiff below its hinge.
	vec3 arm = v - hinge;
	float a = length(lean);
	if (a < 0.0001) { return v; }
	vec3 axis = normalize(vec3(-lean.y, 0.0, lean.x));
	return hinge + arm * cos(a) + cross(axis, arm) * sin(a) + axis * dot(axis, arm) * (1.0 - cos(a));
}

vec4 dye(int which) {
	return which > 0 ? vec4(dyes[which - 1].rgb, 0.88) : vec4(1.0, 1.0, 1.0, 0.0);
}

void vertex() {
	float code = abs(CUSTOM0.w);
	int mode = int(floor(code));
	float beat = fract(code);
	int both = int(INSTANCE_CUSTOM.x + 0.5);
	coat = CUSTOM0.w < 0.0 ? dye(both / 32) : dye(both & 31);
	int flags = int(INSTANCE_CUSTOM.w + 0.5);
	over = float((flags >> 1) & 1);
	bool dark = ((flags >> 2) & 1) == 1;
	light = mode == GLOW && !dark ? 1.0 - smoothstep(-0.08, 0.10, homely_sky.z) : 0.0;
	moving = mode == CLOTH || mode == FOLD || mode == FLAG || mode == STEM ? 1.0 : 0.0;
	flag = float(mode == FLAG);
	cloth_at = CUSTOM0.xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	float t = homely_sky.x;
	float mine = INSTANCE_CUSTOM.z;
	float blow = (flags & 1) == 1 || root.y < -0.6 ? 0.06 : wind_strength(root, wind.w);
	float phase = wind.w * 2.05 - dot(root.xz, vec2(0.109, -0.075)) + mine * 1.7;
	vec2 across = vec2(-wind.y, wind.x);
	vec2 push = wind.xy * (0.62 + 0.38 * sin(phase)) + across * 0.4 * sin(phase * 0.82 + 0.8);
	if (mode == CLOTH) {
		float flutter = sin(wind.w * 4.3 + beat * 6.9 + mine);
		vec3 flap = mat3(MODEL_MATRIX) * CUSTOM0.xyz;
		float with_it = dot(flap.xz, wind.xy) / max(length(flap.xz), 0.001);
		VERTEX += CUSTOM0.xyz * blow * (0.55 * with_it + 0.45 * flutter);
	} else if (mode == HANG || mode == GLOW) {
		vec3 lean = wind_horizontal(MODEL_MATRIX, push * (0.09 + 0.17 * blow));
		float own = sin(t * 1.7 + beat * 6.28 + mine) * 0.028;
		VERTEX = swing(VERTEX, CUSTOM0.xyz, -(lean.xz + vec2(own, own * 0.6)));
	} else if (mode == STEM) {
		float h = max(0.0, VERTEX.y - CUSTOM0.y);
		vec2 bend = push * blow + vec2(sin(t * 1.3 + mine + beat * 6.0), cos(t * 1.1 + mine)) * 0.05;
		VERTEX += wind_horizontal(MODEL_MATRIX, bend * h * min(h * 0.7 + 0.12, 0.5));
	} else if (mode == FOLD) {
		float since = homely_sky.x - abs(INSTANCE_CUSTOM.y);
		float go = clamp(since / 0.85, 0.0, 1.0);
		// It swings a little past and settles.
		float ease = 1.0 - pow(1.0 - go, 3.0) * cos(go * 7.0);
		float shut = INSTANCE_CUSTOM.y < 0.0 ? ease : 1.0 - ease;
		float reach = length(CUSTOM0.xyz);
		VERTEX += CUSTOM0.xyz * shut;
		float ripple = sin(wind.w * 3.6 + beat * 13.0 + mine) * 0.5 + sin(wind.w * 2.1 + beat * 6.0) * 0.5;
		VERTEX.y += ripple * reach * 0.032 * blow * (1.0 - shut);
		VERTEX += wind_horizontal(MODEL_MATRIX, push * blow * reach * 0.012);
	} else if (mode == FLAG) {
		// Turn the cloth downwind, then let waves run out along it.
		vec3 way = wind_horizontal(MODEL_MATRIX, wind.xy);
		float turn = atan(-way.z, way.x) + 0.22 * sin(phase * 0.6) * (1.2 - min(blow, 1.0));
		float out_by = VERTEX.x - 0.04;
		float droop = 1.0 - smoothstep(0.1, 0.75, blow);
		float ripple = sin(out_by * 9.5 - wind.w * 6.2 + VERTEX.y * 1.4 + mine) * out_by * 0.13;
		vec3 v = vec3(VERTEX.x * (1.0 - 0.32 * droop), VERTEX.y - droop * out_by * 0.55, ripple);
		VERTEX = vec3(v.x * cos(turn) + v.z * sin(turn), v.y, -v.x * sin(turn) + v.z * cos(turn));
	} else if (mode == BELL) {
		float since = t - INSTANCE_CUSTOM.y;
		float rung = since >= 0.0 && since < 6.0 ? sin(since * 8.5) * exp(-since * 0.75) * 0.62 : 0.0;
		vec3 lean = wind_horizontal(MODEL_MATRIX, push * 0.03 * blow);
		VERTEX = swing(VERTEX, CUSTOM0.xyz, vec2(-lean.x, -lean.z + rung));
	} else if (mode == FRY) {
		float a = t * (0.32 + 0.05 * sin(mine));
		mat2 spin = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		VERTEX.xz = spin * VERTEX.xz;
		VERTEX.y += 0.06 * sin(t * 1.4 + beat * 20.0);
		NORMAL.xz = spin * NORMAL.xz;
	}
}

float disc(vec2 p, float r) {
	return length(p) - r;
}

float oval(vec2 p, vec2 r) {
	return (length(p / r) - 1.0) * min(r.x, r.y);
}

float tri_at(vec2 p, vec2 a, vec2 b, vec2 c) {
	// Corners in either order.
	vec2 ab = b - a;
	vec2 bc = c - b;
	vec2 ca = a - c;
	float way = sign(ab.x * bc.y - ab.y * bc.x);
	return max(dot(p - a, normalize(vec2(ab.y, -ab.x)) * way), max(dot(p - b, normalize(vec2(bc.y, -bc.x)) * way), dot(p - c, normalize(vec2(ca.y, -ca.x)) * way)));
}

// The pictures on the flags: below 0 is inside. p runs over a cloth 1.5 wide and 1 high, middle at 0.
float picture(int which, vec2 p, out float dark) {
	dark = 1.0;
	if (which == 0) {
		float fish = min(oval(p - vec2(-0.06, 0.0), vec2(0.40, 0.26)), max(tri_at(p, vec2(0.24, 0.0), vec2(0.56, 0.24), vec2(0.56, -0.24)), -disc(p - vec2(0.66, 0.0), 0.16)) - 0.03);
		dark = disc(p - vec2(-0.28, -0.07), 0.045);
		return fish;
	}
	if (which == 1) {
		vec2 q = p - vec2(0.0, 0.26);
		float r = length(q);
		float a = atan(q.x, -q.y);
		float shell = max(r - 0.58 - 0.035 * cos(a * 9.0), abs(a) - 1.12);
		shell = min(shell, oval(p - vec2(0.0, 0.29), vec2(0.17, 0.08)));
		dark = max(abs(fract(a / 0.36) - 0.5) * 0.36 * r - 0.012, max(shell + 0.05, 0.16 - r));
		return shell;
	}
	if (which == 2) {
		float ring = abs(disc(p - vec2(0.0, -0.30), 0.085)) - 0.035;
		float stem = max(abs(p.x) - 0.045, abs(p.y - 0.05) - 0.29);
		float bar = max(abs(p.y + 0.12) - 0.04, abs(p.x) - 0.2);
		float bow = max(abs(disc(p - vec2(0.0, 0.0), 0.36)) - 0.05, 0.08 - p.y);
		float tips = min(disc(p - vec2(-0.355, 0.08), 0.075), disc(p - vec2(0.355, 0.08), 0.075));
		return min(min(ring, stem), min(bar, min(bow, tips)));
	}
	if (which == 3) {
		vec2 q = vec2(abs(p.x), -p.y + 0.02) * 1.75;
		q.y -= 0.32 * sqrt(q.x) * 0.9;
		return (length(q - vec2(0.0, 0.05)) - 0.56) * 0.5;
	}
	float a = atan(p.x, -p.y);
	float five = cos(a * 5.0);
	return length(p) - (0.27 + 0.115 * five + 0.03 * five * five);
}

void fragment() {
	if (moving > 0.5) {
		vec3 n = cross(dFdx(VERTEX), dFdy(VERTEX));
		if (dot(n, n) > 0.0000001) {
			NORMAL = normalize(dot(n, NORMAL) < 0.0 ? -n : n);
		}
	}
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	if (flag > 0.5) {
		int which = int(cloth_at.z + 0.5);
		vec3 grounds[5] = { vec3(0.76, 0.165, 0.115), vec3(0.078, 0.37, 0.376), vec3(0.866, 0.527, 0.102), vec3(0.9, 0.45, 0.48), vec3(0.16, 0.274, 0.584) };
		vec2 p = vec2((cloth_at.x - 0.5) * 1.5, cloth_at.y - 0.5);
		float aa = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
		float dark;
		float d = picture(which, p, dark);
		c = grounds[which];
		vec3 cream = vec3(0.965, 0.86, 0.65);
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(c, coat.rgb * clamp(0.62 + lum * 0.8, 0.0, 1.1), coat.a);
		float hem = min(min(cloth_at.x, 1.0 - cloth_at.x) * 1.5, min(cloth_at.y, 1.0 - cloth_at.y));
		c = mix(cream, c, smoothstep(-aa, aa, abs(hem - 0.055) - 0.012));
		c = mix(cream, c, smoothstep(-aa, aa, d));
		c = mix(vec3(0.07, 0.045, 0.07), c, smoothstep(-aa, aa, max(dark, d)));
	}
	float body = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, coat.rgb * clamp(0.35 + body * 1.1, 0.0, 1.15), flag > 0.5 ? 0.0 : coat.a);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	if (season_snow > 0.01 && over < 0.5) {
		c = mix(c, SEASON_SNOW, smoothstep(0.72, 0.92, up) * min(season_snow * 1.35, 0.9));
	}
	float rain = wet * (1.0 - over);
	c *= 1.0 - 0.22 * rain;
	ALBEDO = c;
	SPECULAR = 0.3 * rain * smoothstep(0.3, 0.9, up);
	ROUGHNESS = mix(1.0, 0.4, rain);
	EMISSION = c * light * 1.9 * awake((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
