shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

#include "wind.gdshaderinc"
uniform int mode = 0;
instance uniform float opened = -10.0;
instance uniform float departed = -1.0;
instance uniform float day_length = 840.0;
instance uniform bool working = false;
instance uniform bool ready = false;          // compost waiting: the lid rests open
instance uniform bool wind_shelter = false;
varying float fade;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float age = wind.w - opened;
	float lid = smoothstep(0.0, 0.22, age) * (1.0 - smoothstep(0.88, 1.62, age));
	float visit = mod(wind.w + root.x * 1.93 + root.z * 1.13, 27.0);
	float peek = smoothstep(0.0, 0.85, visit) * (1.0 - smoothstep(2.8, 4.1, visit));
	fade = 1.0;
	if (mode == 0) {
		float angle = -0.95 * max(max(lid, 0.24 * peek), ready ? 0.58 : 0.0);
		mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		vec2 hinge = vec2(0.89, -0.43);
		VERTEX.yz = turn * (VERTEX.yz - hinge) + hinge;
		NORMAL.yz = turn * NORMAL.yz;
	} else if (mode == 1) {
		VERTEX.y -= 0.22 * (1.0 - peek);
		VERTEX.x += 0.026 * sin(wind.w * 4.0 + VERTEX.y * 14.0) * peek;
	} else if (mode == 2) {
		float morning = fract(wind.w / day_length);
		float puff = fract(wind.w * 0.37 + floor((VERTEX.y + 0.07) / 0.15) * 0.25);
		VERTEX.xyz += vec3(puff * 0.26, 1.02 + puff * 0.33, 0.09 * sin(puff * 4.0));
		fade = (working ? 0.32 : 0.0) * (1.0 - smoothstep(0.08, 0.20, morning)) * sin(puff * 3.14159);
	} else if (mode == 4) {
		float approach = 1.0 - smoothstep(0.0, 3.2, age);
		float leaving = departed < 0.0 ? 0.0 : smoothstep(0.0, 3.5, wind.w - departed);
		if (CUSTOM0.w != 0.0) {
			float wing = min(1.0, 2.8 * (approach + leaving));
			float reach = abs(VERTEX.x) - 0.049;
			float wing_turn = mix(-1.20, sin(wind.w * 13.0) * 0.67, wing);
			VERTEX.x = sign(CUSTOM0.w) * (0.049 + reach * cos(wing_turn));
			VERTEX.y += reach * sin(wing_turn) * 0.72;
		}
		VERTEX.y += approach * 3.4 + leaving * 4.5;
		VERTEX.z += approach * -6.6 + leaving * 7.7;
		if (CUSTOM0.w == 0.0 && VERTEX.z < 0.30 && age > 3.2) {
			VERTEX.y -= 0.10 * pow(max(0.0, sin(wind.w * 6.0)), 4.0) * smoothstep(0.04, 0.19, VERTEX.z);
		}
	} else if (!wind_shelter) {
		float strength = wind_strength(root, wind.w);
		float tail = smoothstep(0.18, 0.72, abs(VERTEX.x)) * strength;
		VERTEX.y += 0.12 * tail * sin(wind.w * 3.8 + VERTEX.x * 5.0);
		VERTEX.z += 0.14 * tail * cos(wind.w * 3.0 + VERTEX.x * 5.0);
	}
}

void fragment() {
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ROUGHNESS = 1.0;
	if (mode == 2) {
		ALPHA = fade;
	}
}
