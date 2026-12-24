// Water that was thrown up. The walls of a crown (great_crown) and the drops that fly off their
// tips (great_drops) ask the same, so that they stay together.
const vec3 MOON = vec3(0.557, 0.766, -0.321);

// How high a crown goes at angle `a`, 0 to about 1.3: broad lobes, and on their rim round fingers.
// `side` is where across its finger a spot is, -1 to 1.
float crown_high(float a, float shell, float many_, out float side) {
	vec2 ring = vec2(cos(a), sin(a));
	float lobes = 0.42 + 0.95 * smoothstep(0.12, 0.88, sea_noise(ring * 1.7 + vec2(shell * 3.7, 2.0)) * 0.65 + sea_noise(ring * 4.3 + vec2(5.0, shell * 5.1)) * 0.35);
	float f = a / 6.2831853 * many_ + 0.55 * (sea_noise(ring * many_ * 0.16 + shell * 9.0) - 0.5);
	float id = floor(f);
	side = fract(f) * 2.0 - 1.0;
	float tall = sea_hash(vec2(mod(id, many_), shell + 3.0));
	// Small ones between the big ones.
	float g = fract(f * 2.7 + tall) * 2.0 - 1.0;
	float small = sqrt(max(1.0 - g * g, 0.0)) * sea_hash(vec2(mod(floor(f * 2.7 + tall), many_ * 3.0), shell + 11.0));
	return lobes * (0.70 + (0.08 + 0.36 * tall * tall) * sqrt(max(1.0 - side * side, 0.0)) + 0.13 * small);
}

// `a` counts metres along the rim; this is where on a long flat ellipse that is.
float rim_turn(float a, vec2 rim_) {
	float r = rim_.x / rim_.y;
	return a + 0.5 * (r - 1.0) / (r + 1.0) * sin(2.0 * a);
}

// How high something thrown up at `up` metres a second is after `age` seconds. Air stops spray.
float thrown(float up, float age, float air_, float weight_) {
	return air_ < 0.01 ? up * age - 0.5 * weight_ * age * age : up / air_ * (1.0 - exp(-air_ * age)) - 0.5 * weight_ * age * age;
}

// Water in the night: one side in the moon, the other nearly dark, thin parts blue and clear, and
// `warm` light from her stripes in the middle of it.
vec3 water_light(vec3 n, vec3 eye, float thick, float glow_) {
	float side = dot(n, MOON);
	float key = smoothstep(-0.30, 0.90, side);
	vec3 white_ = mix(vec3(0.055, 0.085, 0.17), vec3(0.66, 0.78, 0.98), key);
	vec3 clear_ = mix(vec3(0.025, 0.05, 0.12), vec3(0.20, 0.33, 0.55), key * 0.7 + 0.3 * pow(clamp(dot(eye, MOON), 0.0, 1.0), 2.0));
	vec3 c = mix(clear_, white_, thick);
	c += vec3(0.55, 0.70, 1.0) * pow(clamp(dot(n, normalize(MOON - eye)), 0.0, 1.0), 30.0) * 0.45;
	return c + vec3(1.0, 0.44, 0.10) * glow_ * mix(0.75, 0.16, thick);
}
