shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
// The curtain of the little stage. A corner of it knows only how far along the cloth it is (x, from
// the middle of the front to the side), how high (y) and which half it belongs to (z, -1 or 1). Where
// that is depends on how far the curtain is open, so opening it moves no script and no mesh.

global uniform vec3 homely_sky;             // world time, part of the day, the sun
instance uniform float open = 0.0;
instance uniform float lit = 0.0;           // the lamps are on in front of it
uniform float round_ = 1.05;
uniform float reach = 1.98;                 // the angle where a half is tied to its post
uniform float gather = 0.46;                // how much of the arc it takes when it's open
uniform float folds = 11.0;
uniform float tall = 2.04;
uniform float foot = 0.25;
uniform vec3 velvet : source_color = vec3(0.80, 0.27, 0.36);
uniform vec3 gold : source_color = vec3(0.96, 0.77, 0.36);
varying float fold;
varying float high;

vec3 place(vec3 v, float now, float o) {
	float a = mix(mix(-0.045, reach, v.x), mix(reach - gather, reach, v.x), o);
	float wave = sin(v.x * folds * 6.2831853 + 0.6);
	// Tied back at the waist when it's open.
	float up = (v.y - 0.42) / 0.16;
	float waist = o * exp(-up * up);
	a = mix(a, reach - 0.10, waist * 0.62);
	float r = round_ + wave * mix(0.034, 0.062, o) * (1.0 - 0.5 * waist);
	float sway = (1.0 - v.y) * 0.016 * sin(now * 1.1 + v.x * 7.0 + v.z);
	r += sway + 0.014 * v.z;                // the two halves lie over each other in the middle
	return vec3(sin(a) * r * v.z, foot + v.y * tall, cos(a) * r);
}

void vertex() {
	float now = homely_sky.x;
	vec3 v = VERTEX;
	fold = sin(v.x * folds * 6.2831853 + 0.6);
	high = v.y;
	vec3 at = place(v, now, open);
	vec3 along = place(vec3(v.x + 0.004, v.yz), now, open) - at;
	vec3 up = place(vec3(v.x, v.y + 0.02, v.z), now, open) - at;
	NORMAL = normalize(cross(along, up)) * v.z;
	VERTEX = at;
}

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec3 col = mix(velvet * 0.70, velvet, 0.5 + 0.5 * fold);
	float hem = 1.0 - smoothstep(0.040, 0.046, high);
	hem = max(hem, smoothstep(0.066, 0.070, high) * (1.0 - smoothstep(0.080, 0.084, high)));
	col = mix(col, gold, hem);
	ALBEDO = col;
	EMISSION = col * lit * 0.10 * (1.0 - high);
	ROUGHNESS = 0.95;
}
