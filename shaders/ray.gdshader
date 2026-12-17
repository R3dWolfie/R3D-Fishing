shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
#include "answer.gdshaderinc"

instance uniform vec4 fin = vec4(0.18, 2.0, 0.0, 0.0);
instance uniform vec4 mark = vec4(1.0, 0.9, 0.7, 0.0);
instance uniform float paint_seed = 0.0;
instance uniform float scar = 0.0;
instance uniform float resting = 0.0;
instance uniform float pet_ripple = 0.0;
varying vec3 hide_pos;

void vertex() {
	hide_pos = VERTEX;
	float outwards = max(0.0, abs(VERTEX.x) * 2.0 - 0.12);
	float rhythm = wave_time * fin.y + fin.z;
	float stroke = rhythm - outwards * 1.9 - VERTEX.z * mix(1.8, 8.0, fin.w);
	float power = fin.x * mix(1.0, 0.10, resting);
	VERTEX.y += sin(stroke) * outwards * outwards * power;
	VERTEX.y += sin(rhythm * 4.7 - outwards * 7.0 - VERTEX.z * 10.0) * pow(outwards, 3.0) * pet_ripple * mix(0.021, 0.044, fin.w);
	NORMAL.x -= sign(VERTEX.x) * cos(stroke) * outwards * power * 2.5;
	float tail = smoothstep(mix(0.23, 0.49, fin.w), 1.07, VERTEX.z) * mix(1.0, 0.18, resting);
	VERTEX.x += sin(rhythm * 0.91 - tail * 3.5) * tail * 0.080;
	VERTEX.y += cos(rhythm * 1.1 - tail * 4.0) * tail * 0.027;
}

float dots(vec2 p, float filled, float radius) {
	vec2 cell = floor(p);
	vec2 f = fract(p) - 0.5;
	vec3 h = fract(sin(vec3(dot(cell, vec2(12.9, 78.2))) + paint_seed + vec3(0.0, 5.8, 19.7)) * vec3(67.37, 110.2, 93.51));
	float r = length(f - (h.xy - 0.5) * 0.51);
	float edge = max(fwidth(r), 0.015);
	return (1.0 - smoothstep(radius - edge, radius + edge, r)) * step(h.z, filled);
}

void fragment() {
	vec3 paint = COLOR.rgb;
	if (COLOR.a < 0.9) {
		vec2 p = hide_pos.xz;
		float x = abs(p.x);
		float detail = 0.0;
		if (fin.w > 0.5) {
			detail = dots(p * 15.0, 0.85, 0.18);
			if (mark.w > 2.5) {
				float stripe = sin((p.y - x * x * 2.0) * 55.0 + sin(x * 17.0) * 1.2);
				detail = smoothstep(0.56, 0.78, stripe) * 0.65 + detail * 0.23;
			}
		} else {
			float shoulder = length(vec2((x - 0.17) * 6.4, (p.y + 0.091 - x * 0.69) * 12.3));
			float comma = 1.0 - smoothstep(0.46, 0.71, shoulder);
			float flecks = dots(p * 34.0, 0.48, 0.16);
			float trailing = smoothstep(0.105, 0.155, p.y + x * 0.18) * (1.0 - smoothstep(0.39, 0.50, x));
			if (mark.w < 0.5) {
				detail = comma * 0.87 + flecks * 0.21;
			} else if (mark.w < 1.5) {
				detail = flecks * (0.80 - 0.55 * smoothstep(0.29, 0.46, x));
			} else if (mark.w < 2.5) {
				detail = trailing * 0.78 + flecks * 0.21;
			} else {
				detail = comma * 0.29 + dots(p * 19.0, 0.68, 0.23) * 0.74;
			}
		}
		if (fin.w > 0.5) {
			paint = mix(paint, vec3(0.78, 0.70, 0.54), 0.46 * resting);
			detail *= mix(1.0, 0.39, resting);
		}
		paint = mix(paint, mark.rgb, min(detail, 0.91));
		float scar_line = abs(p.y - (0.21 * (p.x + 0.15) + 0.046 * sin((p.x + 0.25) * 10.0)));
		float width = 0.004 + 0.0035 * sin((p.x + 0.35) * 14.4);
		float scratch = (1.0 - smoothstep(width * 0.48, width, scar_line)) * smoothstep(-0.35, -0.27, p.x)
			* (1.0 - smoothstep(-0.13, -0.045, p.x));
		float shallow = (1.0 - smoothstep(0.001, 0.005, abs(scar_line - 0.012)))
			* smoothstep(-0.29, -0.25, p.x) * (1.0 - smoothstep(-0.22, -0.16, p.x));
		paint = mix(paint, mix(mark.rgb, vec3(0.89, 0.75, 0.65), 0.72), scar * (scratch * 0.79 + shallow * 0.16));
	}
	ALBEDO = pow(paint, vec3(2.2));
	ROUGHNESS = 0.90;
	EMISSION = ALBEDO * (0.055 + answer((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * 0.35);
}
