// The glass of rooms under water: clear in the middle, bright where it curves away, with
// slow bands of light from the waves above. Where a dome, a door or a window joins on
// it leaves a round hole.
global uniform float wave_time;
global uniform float daylight;
uniform float indoors = 0.0;                            // 1 while you look out from a room
#ifdef MANY
// x: paint, z: a bit for each side of a cell, or of the dome, w: is it a dome
uniform vec4 paints[16] : source_color;
varying flat vec4 own;
#else
instance uniform vec4 paint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
#endif
varying vec3 here;
varying vec3 at;
varying vec3 up;

const float TUBE = 1.25;
const float TUBE_Y = 0.98;

void vertex() {
#ifdef MANY
	own = CUSTOM0;
	here = CUSTOM1.xyz;                                 // counted from the floor of its own room
#endif
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
#ifdef MANY
	vec4 paint = own.x > 0.5 ? vec4(paints[int(own.x) - 1].rgb, 1.0) : vec4(0.0);
	int ports = int(own.z + 0.5);
	bool dome = own.w > 0.5;
	if (ports != 0) {
		bool sideways = abs(here.x) > abs(here.z);
		float over = sideways ? here.x : here.z;
		float along = sideways ? here.z : here.x;
		int side = sideways ? (over > 0.0 ? 0 : 2) : (over > 0.0 ? 1 : 3);
		bool hole = false;
		if (dome) {
			// Three to a side. In a corner both of its sides may have one.
			for (int i = 0; i < 2; i++) {
				float place = clamp(round(along / 3.0), -1.0, 1.0);
				int bit = side * 3 + int(place) + 1;
				hole = hole || ((ports >> bit) & 1) == 1 && length(vec2(along - place * 3.0, here.y - TUBE_Y)) < TUBE - 0.03;
				float swap = over; over = along; along = swap;
				side = sideways ? (here.z > 0.0 ? 1 : 3) : (here.x > 0.0 ? 0 : 2);
			}
		} else {
			hole = ((ports >> side) & 1) == 1 && length(vec2(along, here.y - TUBE_Y)) < TUBE - 0.03;
		}
		if (hole) { discard; }
	}
#endif
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.7);
	float across = at.x * 0.55 + at.y * 0.95 + at.z * 0.42;
	float slide = smoothstep(0.86, 0.99, sin(across * 1.9 + 0.5 * sin(wave_time * 0.3 + at.x * 0.4) - wave_time * 0.24));
	slide *= 1.0 - 0.85 * smoothstep(0.12, 0.6, edge);        // no hard ribbon where the glass turns away
	slide *= mix(0.12, 1.0, clamp(daylight * exp(min(at.y, 0.0) * 0.03), 0.0, 1.0));        // it's sunlight: none at night or far down
	float top = smoothstep(0.35, 0.95, abs(up.y));
	float lit = mix(0.30, 1.0, clamp(daylight * 1.15, 0.0, 1.0));
	vec3 glass = mix(vec3(0.30, 0.66, 0.66), vec3(0.86, 0.99, 0.96), clamp(edge * mix(0.9, 0.3, indoors) + slide * 0.55, 0.0, 1.0));
	glass = mix(glass, paint.rgb, paint.a * 0.55);
#ifdef MANY
	// After dark the light inside catches in the glass, so you see from far off who's home.
	float night = (1.0 - clamp(daylight * 1.5, 0.0, 1.0)) * own.y;
#else
	float night = 0.0;
#endif
	float outside = FRONT_FACING ? 1.0 : 0.06;
	ALBEDO = mix(glass * lit, vec3(1.0, 0.56, 0.20), clamp(night * outside * 0.75, 0.0, 0.92));
	ALPHA = clamp((FRONT_FACING ? mix(0.07, 0.03, indoors) : 0.04) + edge * (FRONT_FACING ? mix(0.34, 0.05, indoors) : mix(0.17, 0.07, indoors)) + slide * 0.075 + top * 0.03 + paint.a * 0.16 + night * outside * 0.085, 0.0, 0.7);
	// It's drawn after the waves, so from the other side of them it has to fade by itself.
	ALPHA *= CAMERA_POSITION_WORLD.y > 0.1 ? exp(min(at.y, 0.0) * 0.55) : 1.0 - 0.7 * smoothstep(0.1, 0.6, at.y);
}
