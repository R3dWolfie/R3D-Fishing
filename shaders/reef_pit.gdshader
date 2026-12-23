shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// The sand round a room that's set into it, painted like the sea floor it belongs to.
#include "rock.gdshaderinc"
uniform sampler2D tint : filter_linear, repeat_disable;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(NORMAL + vec3(0.0, 0.35, 0.0));         // sand slumps, so it catches some light
}

void fragment() {
	float k = mix(0.5, cell_hash(floor(at.xz * 1.3) + floor(at.y * 2.2)).x, 0.3);
	vec3 wash = texture(tint, (at.xz + 500.0) / 1000.0).rgb * 1.275;
	// COLOR.r is 1 at the edge of the sand and less further down, where it's damp and dark.
	vec3 c = mix(ground_paint(at.y, 0.5, k), ground_paint(at.y, 0.9, k), 0.35);
	ALBEDO = c * wash * wash * mix(0.34, 0.72, COLOR.r);
	ROUGHNESS = 1.0;
}
