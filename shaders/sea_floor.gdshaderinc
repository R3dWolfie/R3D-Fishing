// The ground under the sea: soft sand with ripples close by, darker patches where weed has
// been, grit that catches the light, and the net of light from the waves. Needs
// undersea.gdshaderinc before it.

float floor_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(under_hash(i).x, under_hash(i + vec2(1.0, 0.0)).x, f.x);
	float b = mix(under_hash(i + vec2(0.0, 1.0)).x, under_hash(i + vec2(1.0, 1.0)).x, f.x);
	return mix(a, b, f.y);
}

// Changes the paint and the normal (both in world space) of a spot under water. `under` is 0
// on the beach and 1 a little way down, `sand` 1 on flat ground and 0 on rock.
void sea_floor(inout vec3 paint, inout vec3 normal, vec3 at, float far, float under, float sand) {
	float patches = floor_noise(at.xz * 0.16) * 0.65 + floor_noise(at.xz * 0.47 + 7.0) * 0.35;
	float grown = smoothstep(0.50, 0.72, patches) * under * (1.0 - smoothstep(16.0, 34.0, -at.y));
	paint = mix(paint, paint * vec3(0.56, 0.74, 0.52), grown * 0.75);
	paint *= mix(1.0, 0.80, under);
	paint *= 1.0 + under * 0.30 * (patches - 0.5);
	float close = under * sand * (1.0 - smoothstep(9.0, 24.0, far));
	if (close > 0.01) {
		// Ripples run across the swell and bend round each other.
		vec2 q = at.xz + 0.32 * vec2(sin(at.z * 0.93 + 0.7 * sin(at.x * 0.61)), sin(at.x * 0.81 + 0.6 * sin(at.z * 0.72)));
		float along = dot(q, vec2(0.87, 0.49)) * 9.0;
		float wave = sin(along);
		float slope = cos(along) * (1.15 - patches);
		float fade = close * (1.0 - smoothstep(0.5, 1.6, fwidth(along)));
		normal = normalize(normal - vec3(0.87, 0.0, 0.49) * slope * 0.30 * fade);
		paint *= 1.0 + 0.09 * wave * fade * (1.0 - grown);
		vec2 grit = at.xz * 17.0;
		vec2 h = under_hash(floor(grit));
		float dot_ = step(0.955, h.x) * (1.0 - smoothstep(0.10, 0.34, length((fract(grit) - 0.3 - 0.4 * h.yx) * vec2(1.0, 1.5))));
		paint = mix(paint, mix(paint * 0.45, vec3(0.86, 0.80, 0.74), step(0.45, h.y)), dot_ * 0.5 * (1.0 - smoothstep(2.5, 6.0, far)) * close);
	}
}

vec3 floor_light(vec3 at, vec3 paint, float up, float day, float far) {
	// Only near you: further off its lines are thinner than a dot of the picture.
	float reach = sea_net_reach(-at.y, day) * (1.0 - smoothstep(20.0, 34.0, far));
	if (reach < 0.01) {
		return vec3(0.0);
	}
	float net = sea_net(at.xz * 1.12, wave_time);
	return vec3(0.85, 1.0, 0.78) * net * reach * (0.25 + 0.75 * clamp(up, 0.0, 1.0)) * (paint * 1.05 + 0.03);
}
