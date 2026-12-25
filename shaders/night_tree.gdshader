shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// The Snail Tree: a weed that winds round itself like a stair, and the snails that carry their
// lit houses up it until it's a tree full of lamps. Then they let go and sail down again.
// The stair: CUSTOM0.y is how far up it is, w 1 a berry on the rim. A snail: w 1 its house,
// 2 its windows, 3 its eyes (with where they stand). Custom data: its place on the stair,
// its bed (x and z / 16 + 0.5) and one of its own.
#include "night.gdshaderinc"
const float TURNS = 8.0;
uniform bool snail = false;
uniform vec3 middle;
uniform float high = 8.4;
uniform float wide = 2.45;
varying vec3 where;
varying float lift;
varying float body;

float reach_at(float u) {
	return mix(wide, 0.30, pow(u, 0.88));
}

vec3 stair(float s, float in_) {
	// Even steps along the stair: it's longer at the foot than at the top.
	float u = 1.0 - sqrt(max(0.0, 1.0 - s));
	float a = u * TURNS * 6.2831853;
	float r = reach_at(u) - in_;
	return vec3(cos(a) * r, high * u + 0.03 + (0.39 - 0.13 * reach_at(u)) * smoothstep(0.0, 0.045, u), sin(a) * r);
}

// How bright the whole tree is up there: on when the last one has arrived.
float lit_up(float u) {
	float on = upto(0.575 + 0.05 * (1.0 - u), 0.60 + 0.05 * (1.0 - u)) * (1.0 - upto(0.82 + 0.10 * u, 0.86 + 0.10 * u));
	return on * (0.72 + 0.28 * sin(u * 22.0 - wave_time * 1.6)) * (1.0 - 0.93 * shy);
}

void vertex() {
	vec3 sway = vec3(sin(wave_time * 0.42), 0.0, cos(wave_time * 0.36)) * 0.16;
	lift = 0.0;
	body = 0.0;
	if (!snail) {
		float u = CUSTOM0.y;
		float on = lit_up(u);
		VERTEX += sway * u * u;
		if (CUSTOM0.w > 0.5) {
			float own = chance(CUSTOM0.x);
			float wake = between(0.02, 0.10, 0.92, 0.99) * (1.0 - 0.9 * shy);
			lift = 0.04 * wake + 0.03 * dim + on * (0.95 + 0.30 * sin(wave_time * 2.0 + own * 6.3));
		} else {
			body = 0.03 + 0.15 * on + 0.03 * dim;
		}
	} else {
		vec4 own = INSTANCE_CUSTOM;
		float s = own.x;
		bool last = s > 0.995;
		vec3 bed = vec3((own.y - 0.5) * 16.0, MODEL_MATRIX[3].y - middle.y, (own.z - 0.5) * 16.0);
		// The ones with the longest way leave first, and they all get there together.
		float starts = last ? 0.075 : 0.52 - 0.45 * s;
		float gone = clamp((phase - starts) / ((last ? 0.585 : 0.535) - starts), 0.0, 1.0);
		float at_s = s * gone;
		float walk = upto(starts - 0.045, starts);
		float drop_ = upto(0.845 + 0.035 * own.w, 0.965);
		vec3 foot = stair(0.0, 0.16);
		vec3 on_it = stair(at_s, 0.16) + sway * pow(1.0 - sqrt(max(0.0, 1.0 - at_s)), 2.0);
		vec3 ahead = stair(min(at_s + 0.004, 1.0), 0.16) - stair(at_s, 0.16);
		if (last && gone > 0.97) {
			float top = smoothstep(0.97, 1.0, gone);
			on_it = mix(on_it, vec3(0.0, 0.36 + high + 0.10, 0.0) + sway, top);
		}
		vec3 at = mix(bed, on_it, walk);
		float air = sin(3.14159 * clamp(drop_, 0.0, 1.0));
		at = mix(at, bed, drop_) + vec3(cos(own.w * 40.0), 0.0, sin(own.w * 40.0)) * air * 1.3;
		at.y += air * 0.4;
		float turn_ = walk < 0.99 ? atan(-(foot.x - bed.x), -(foot.z - bed.z)) : atan(-ahead.x, -ahead.z);
		turn_ += drop_ * (1.0 - drop_) * 9.0 * (own.w - 0.5);
		float up = phase < 0.0 ? 0.0 : upto(starts - 0.075, starts - 0.045) * (1.0 - upto(0.95, 0.985)) * (1.0 - 0.8 * shy);
		float going = step(0.001, gone) * step(gone, 0.999) + step(0.01, walk) * step(walk, 0.99);
		going = min(going, 1.0) * (1.0 - shy);
		vec3 v = VERTEX;
		if (CUSTOM0.w > 2.5) {
			v = mix(vec3(CUSTOM0.x, 0.10, CUSTOM0.z), v, smoothstep(0.1, 1.0, up));      // eyes come out
			v.x += 0.02 * sin(wave_time * 1.3 + own.w * 20.0) * up;
		} else if (CUSTOM0.w > 0.5) {
			v.xy = mat2(vec2(cos(0.05), sin(0.05)), vec2(-sin(0.05), cos(0.05))) * v.xy;
			float rock = 0.07 * sin(wave_time * 3.4 + own.w * 30.0) * going;
			v = vec3(v.x * cos(rock) - v.y * sin(rock), v.x * sin(rock) + v.y * cos(rock), v.z);
		} else {
			// The foot stretches and pulls together as it goes, and is tucked in when it sleeps.
			v.z *= mix(0.55, 1.0 + 0.10 * sin(wave_time * 3.4 + own.w * 30.0) * going, up);
		}
		float size = last ? 1.0 : 0.92 + 0.42 * own.w;
		VERTEX = turned(v * size, turn_) + vec3(at.x, at.y - (MODEL_MATRIX[3].y - middle.y), at.z);
		NORMAL = turned(NORMAL, turn_);
		float lamp = between(0.015 + 0.05 * own.w, 0.05 + 0.05 * own.w, 0.955, 0.99) * (1.0 - 0.92 * shy);
		lift = lamp * (0.66 + 0.08 * sin(wave_time * 1.7 + own.w * 50.0) + 0.55 * lit_up(at_s) + (last ? 0.9 * lit_up(1.0) : 0.0)) + 0.06 * dim;
		body = 0.05 + 0.15 * lamp + 0.05 * dim;
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	EMISSION = c * (1.0 - COLOR.a) * 1.7 * lift + c * body + answer_light(where, c);
}
