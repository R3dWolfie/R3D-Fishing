shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The water between you and everything else, laid over the whole picture. The engine's haze has
// one colour; this one knows where you look: bright and warm up under the waves, blue-green
// ahead, deep blue below and into the distance, lighter towards the sun and darker away from
// it. What's far off stays as a soft dark shape. Broad beams of light fall through it from
// the surface and move with the waves. Src/world/undersea.gd sets the numbers.
global uniform float wave_time;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 ramp[8];                 // the colour of the water at the depths below, linear
uniform vec3 base = vec3(0.0);        // what the engine's haze has put there already
uniform float thin = 0.006;           // and how thick that is
uniform float thick = 0.06;           // how fast the water closes, from NEAR on
uniform float much = 1.0;             // 0 under rock
uniform vec3 to_sun = vec3(0.3, 0.9, 0.2);
uniform vec3 sun_paint = vec3(1.0, 0.95, 0.8);
uniform float beams = 0.0;            // how strong, 0 at night
uniform int steps = 20;

vec3 water_at(float down) {
	const float at[8] = {0.0, 3.0, 8.0, 15.0, 25.0, 40.0, 65.0, 110.0};
	vec3 c = ramp[0];
	for (int i = 0; i < 7; i++) {
		c = mix(c, ramp[i + 1], smoothstep(at[i], at[i + 1], down));
	}
	return c;
}

// Where the waves gather the light: a few broad patches that drift, swell and go.
float gathered(vec2 p, float t) {
	float a = sin(p.x * 0.52 + t * 0.33 + 1.3 * sin(p.y * 0.29 + t * 0.21));
	float b = sin(p.y * 0.61 - t * 0.27 + 1.2 * sin(p.x * 0.23 - t * 0.17));
	float c = 0.72 + 0.28 * sin((p.x + p.y) * 1.35 + t * 0.9);
	return smoothstep(0.25, 1.0, a * b) * c;
}

const float NEAR = 4.0;               // up to here nothing lies between you and a fish

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float z = max(texture(depth_tex, SCREEN_UV).r, 0.0000001);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 ray = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 0.0)).xyz;
	float far = min(length(ray), 900.0);
	vec3 way = ray / max(length(ray), 0.0001);
	vec3 eye = CAMERA_POSITION_WORLD;
	float down = max(-eye.y, 0.0);
	float open = smoothstep(45.0, 170.0, far);
	// The waves themselves don't show in the depth, but it's known where they are.
	float waves = 0.0;
	if (way.y > 0.001 && down / way.y < far) {
		far = down / way.y;
		open = 1.0;
		waves = 0.45;
	}
	float mist = 1.0 - exp(-far * thin);
	float all = 1.0 - exp(-max(far - NEAR, 0.0) * thick);
	all = max(max(all, mist), waves);         // the underside of the waves is pale by itself: some of the sea's own colour on it
	float dim = 1.0 - (1.0 - all) / max(1.0 - mist, 0.0001);
	// The haze you see is about this deep down: higher where you look up, lower where you look
	// down. The further, the bluer.
	float at = way.y > 0.0 ? down * mix(1.0, 0.30, smoothstep(0.0, 0.75, way.y)) : down - way.y * min(far, 30.0) * 0.68;
	vec3 c = water_at(at + min(far, 90.0) * 0.075 * (1.0 - smoothstep(0.0, 0.6, way.y)));
	float sun = dot(way, to_sun);
	c *= mix(0.60, 1.0, smoothstep(-0.75, 0.45, sun));
	c += mix(sun_paint, c, 0.5) * c * (0.45 * pow(max(sun, 0.0), 4.0) + 0.8 * pow(max(sun, 0.0), 22.0));
	c *= mix(0.66, 1.0, open);
	vec3 light = max(c * all - base * mist * (1.0 - dim), vec3(0.0));
	if (beams > 0.001) {
		float len = min(far, 34.0);
		vec2 slant = to_sun.xz / max(to_sun.y, 0.35);
		float sum = 0.0;
		for (int i = 0; i < steps; i++) {
			float s = len * (float(i) + 0.5) / float(steps);
			float deep = down - way.y * s;
			if (deep > 0.0) {
				vec2 up = eye.xz + way.xz * s + slant * deep;
				sum += gathered(up, wave_time) * exp(-deep * 0.115 - s * 0.030) * smoothstep(0.5, 4.0, s);
			}
		}
		light += (0.85 * sun_paint + 0.15 * water_at(1.0)) * sum * len / float(steps) * beams * (0.45 + 0.75 * pow(clamp(0.5 + 0.5 * sun, 0.0, 1.0), 2.0));
	}
	ALBEDO = light * much;
	ALPHA = dim * much;
}
