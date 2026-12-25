shader_type spatial;
render_mode cull_back, blend_mix, depth_draw_always, diffuse_lambert, specular_disabled, shadows_disabled;
// The fins of a fish close by, drawn after its body: solid at the root, see-through towards
// the edge, with rays and a light hem. FishLook hangs this behind fish.gdshader.
#include "answer.gdshaderinc"
#include "fish_body.gdshaderinc"
global uniform float daylight;
uniform float glow_strength = 3.0;
uniform float dry_light = 0.0;

void vertex() {
	swim(VERTEX, NORMAL, UV, UV2, CUSTOM0);
	part = UV2;
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!is_fin(UV2.x)) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	c = max(mix(vec3(dot(c, vec3(0.30, 0.55, 0.15))), c, 1.22), vec3(0.0));
	c = mix(c, flush.rgb, flush.a * 0.8);
	float ray;
	c = fin_paint(c, UV, part.y, ray);
	float wet = (1.0 - smoothstep(-0.45, 0.05, where.y)) * (1.0 - dry_light);
	float day = mix(daylight * mix(0.6, 1.0, wet), 0.6, dry_light);
	float glow = (1.0 - COLOR.a) * lamp;
	float lit = answer(where);
	float thin = smoothstep(0.12, 0.92, UV.y);
	float hem = smoothstep(0.88, 0.97, UV.y);
	float solid = mix(0.97, mix(0.34, 0.80, ray), thin);
	solid = max(max(solid, hem * 0.72), glow * 0.85);
	// Further off it closes up, so there's nothing to see when the plain one takes over.
	ALPHA = mix(solid, 1.0, smoothstep(6.5, 11.0, length(VERTEX)));
	ALBEDO = c;
	ROUGHNESS = 0.8;
	EMISSION = c * (glow * glow_strength * (1.0 + 0.6 * split + 4.0 * lit) + 0.25 * lit + day * 0.20 * UV.y);
}
