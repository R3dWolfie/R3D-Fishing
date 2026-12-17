shader_type spatial;
render_mode cull_disabled, diffuse_lambert, depth_draw_opaque, shadows_disabled;
// Wave maths must match Ocean.height() in src/world/ocean.gd.
global uniform float wave_time;
global uniform float daylight;
#include "wind.gdshaderinc"
varying float breeze;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 shallow : source_color = vec4(0.36, 0.78, 0.76, 1.0);
uniform vec4 deep : source_color = vec4(0.04, 0.22, 0.38, 1.0);
uniform vec4 foam : source_color = vec4(0.93, 1.0, 0.98, 1.0);
varying vec3 world;
// Rooms that cross the surface: no sea is drawn inside them. One spot per 3 m cell.
uniform sampler2D dry : filter_nearest, repeat_disable;

float wave(vec2 p) {
	return (0.16 * sin(p.x * 0.23 + wave_time * 0.9)
		+ 0.12 * sin(p.y * 0.31 - wave_time * 1.1 + p.x * 0.1)
		+ 0.06 * sin((p.x + p.y) * 0.6 + wave_time * 1.7));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 away = abs(world.xz - CAMERA_POSITION_WORLD.xz);
	breeze = wind_strength(world, wind.w);
	world.y += wave(world.xz) * (1.0 - smoothstep(170.0, 230.0, max(away.x, away.y)));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	if (texelFetch(dry, clamp(ivec2(floor(world.xz / 3.0 + 0.5)) + 168, ivec2(0), ivec2(335)), 0).r > 0.5) { discard; }
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) { n = -n; }
	NORMAL = n;
	float z = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float thick = max(0.0, length(behind.xyz / behind.w) - length(VERTEX));
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	bool from_below = CAMERA_POSITION_WORLD.y < world.y;
	ROUGHNESS = 0.25;
	SPECULAR = 0.4;
	if (from_below) {
		// A bright window straight up, darker toward the edges.
		float window = smoothstep(0.35, 0.75, facing);
		ALBEDO = vec3(0.0);
		EMISSION = mix(vec3(0.03, 0.2, 0.26), vec3(0.55, 0.9, 0.9), window) * (0.15 + 0.85 * daylight);
		ALPHA = mix(0.9, 0.45, window);
	} else {
		float murk = 1.0 - exp(-thick * 0.16);
		vec3 c = mix(shallow.rgb, deep.rgb, smoothstep(0.1, 0.95, murk));
		float edge = 1.0 - smoothstep(0.0, 0.5 + 0.2 * sin(wave_time * 1.3 + world.x * 0.8 + world.z), thick);
		float crest = smoothstep(0.24, 0.3, world.y) * step(0.5, fract(world.x * 0.37 + world.z * 0.53));
		c = mix(c, foam.rgb, clamp(edge * 0.9 + crest * 0.25, 0.0, 1.0));
		// Short bright ripples travel with the wind, leaving the swimming surface alone.
		float ripple_fade = 1.0 - smoothstep(19.0, 67.0, length(VERTEX));
		if (ripple_fade > 0.0) {
			vec2 side = vec2(-wind.y, wind.x);
			float along = dot(world.xz, wind.xy);
			float across = dot(world.xz, side);
			float ripple = sin(along * 5.5 - wind.w * 12.0 + 0.45 * sin(across * 2.0));
			float patches = 0.66 + 0.34 * cos(along * 1.1 + across * 0.77);
			float broken = smoothstep(0.23, 0.87, sin(across * 2.8 + along * 0.6) * patches);
			c = mix(c, foam.rgb, smoothstep(0.72, 1.0, ripple) * broken * ripple_fade * min(breeze, 1.1) * 0.07);
		}
		ALBEDO = c;
		ALPHA = clamp(mix(0.35, 0.97, murk) + edge + pow(1.0 - facing, 4.0) * 0.4, 0.0, 1.0);
	}
}
