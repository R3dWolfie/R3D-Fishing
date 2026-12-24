shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// The soft light round a lantern, and far away the lantern itself: never smaller than a speck, so
// the boats out in the bay and the windows of the lighthouse can be counted from the pier.
global uniform vec3 homely_sky;                 // world time, part of the day, the sun
uniform vec3 hue : source_color = vec3(1.0, 0.72, 0.38);
// x: its turn at dusk, 0 to 1, or below 0 for one that never goes out. y: metres across.
// z: the least it covers of the picture. w: how strong.
varying float strong;
varying float away;

void vertex() {
	vec3 seen = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	away = length(seen);
	float wide = max(INSTANCE_CUSTOM.y, away * INSTANCE_CUSTOM.z);
	seen *= max(0.2, (away - 0.35) / max(away, 0.01));
	seen.xy += VERTEX.xy * wide;
	VERTEX = seen;
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
	float dusk = 1.0 - smoothstep(0.02, 0.07, homely_sky.z + max(INSTANCE_CUSTOM.x, 0.0) * 0.13);
	strong = INSTANCE_CUSTOM.w * (INSTANCE_CUSTOM.x < 0.0 ? mix(0.55, 1.0, dusk) : dusk);
	strong *= 0.94 + 0.06 * sin(homely_sky.x * 3.1 + float(INSTANCE_ID) * 2.1);
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float soft = pow(max(0.0, 1.0 - d), 2.4);
	float core = pow(max(0.0, 1.0 - d * 2.2), 1.6) * smoothstep(16.0, 70.0, away);
	ALBEDO = mix(hue, vec3(1.0, 0.92, 0.72), core * 0.7);
	ALPHA = (soft * 0.34 + core * 0.9) * strong;
}
