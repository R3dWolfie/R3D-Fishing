shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Fins and whiskers. UV is along the edge, one for each ray, and out to the tip. UV2.x is which kind.
#include "answer.gdshaderinc"
#include "little_bend.gdshaderinc"
#include "little_paint.gdshaderinc"
uniform bool loose = false;                  // a fin on its own node doesn't bend with the body
uniform float fierce = 0.0;
uniform float ember = 0.0;
uniform float wet = 0.0;
uniform float combed = 0.0;                  // the comb down its back lies flat, 0 to 1, where somebody sits
varying vec3 where;
varying flat float kind;

void vertex() {
	kind = UV2.x;
	VERTEX += CUSTOM1.xyz * (kind > 1.5 && kind < 2.5 ? max(1.0 - flare, 1.72 * combed) : 1.0 - flare);
	VERTEX += CUSTOM0.xyz * sin(drift - CUSTOM0.w) * flutter;
	if (kind > 4.5) {
		VERTEX += hang * UV.y * UV.y;
	}
	if (!loose) {
		bend(VERTEX, NORMAL);
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float v = UV.y;
	float u = UV.x;
	vec3 c;
	float glow = 0.0;
	if (kind > 4.5) {
		c = mix(pale, light_, smoothstep(0.2, 1.0, v));
	} else {
		float ray = smoothstep(0.80, 0.98, abs(cos(3.14159 * u)));
		c = mix(fin, light_, v * v * 0.9);
		float band = 0.0;
		if (kind < 1.5) {
			band = mark(abs(v - 0.60 - 0.05 * sin(u * 6.283)), 0.085, 0.045);
		} else if (kind > 2.5 && kind < 3.5) {
			band = mark(abs(v - 0.44), 0.06, 0.035) + mark(abs(v - 0.70), 0.05, 0.035);
		}
		c = mix(c, stripe, 0.72 * clamp(band, 0.0, 1.0));
		c = mix(c, stripe, 0.50 * ray * (1.0 - v * 0.7));
		if (kind > 2.5 && kind < 3.5) {
			c = mix(c, pale, tail_white * smoothstep(0.02, 0.10, v));
			c = mix(c, light_, tail_white * 0.45 * ray * (1.0 - 0.6 * v));
			c = mix(c, light_, tail_white * 0.22 * clamp(band, 0.0, 1.0));
		}
		float end = smoothstep(0.88, 0.95, v);
		c = mix(c, kind > 2.5 && kind < 3.5 ? mix(rim, pale, tail_white) : rim, end * 0.9);
		glow = end * 0.35;
		BACKLIGHT = c * 0.35 * (1.0 - 0.6 * fierce);
	}
	c = mix(c, c * vec3(0.46, 0.38, 0.46), fierce);
	ALBEDO = c;
	ROUGHNESS = mix(0.9, 0.42, wet);
	SPECULAR = 0.4 * wet;
	EMISSION = c * (alight * 0.10 * v + ember) + mix(GOLD, vec3(1.0, 0.24, 0.07), fierce) * glow * alight * 1.4 + answer_light(where, c);
}
