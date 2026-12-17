shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

#include "room_patterns.gdshaderinc"

global uniform vec3 homely_sky;
const float UNROLL = 0.38;
instance uniform vec4 paper_preview = vec4(0.0);
varying flat vec4 design;
varying vec3 place;
varying vec3 local_place;
varying flat float mapping;
varying flat float wall_axis;
varying flat float trim;

void vertex() {
	design = paper_preview.x > 0.0 ? paper_preview : INSTANCE_CUSTOM;
	local_place = VERTEX;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mapping = COLOR.r > 0.5 ? (abs(MODEL_MATRIX[2].x) > 0.5 ? 1.0 : 2.0) : 0.0;
	wall_axis = mapping < 1.5 ? MODEL_MATRIX[3].x : MODEL_MATRIX[3].z;
	trim = COLOR.g;
}

void fragment() {
	int word = int(design.x + 0.5);
	int style = (word & 31) - 1;
	int y_word = int(design.y + 0.5);
	int palette = (y_word & 63) + 64 * int(design.z + 0.5);
	int edging = (word >> 5) | ((y_word >> 6) << 5);
	vec2 uv = place.xz;
	float travel = clamp((local_place.z + 1.5) / 3.0, 0.0, 1.0);
	if (mapping > 0.5) {
		uv = vec2((mapping < 1.5 ? place.z : place.x) + wall_axis, place.y - 1.3);
		travel = clamp(1.0 - local_place.y / 2.5, 0.0, 1.0);
	}
	float unrolled = design.w >= 0.0 ? clamp((homely_sky.x - design.w) / UNROLL, 0.0, 1.0) : 1.0;
	if (travel > unrolled) { discard; }
	float aa = clamp(max(length(dFdx(uv)), length(dFdy(uv))) * 0.58, 0.008, 0.2);
	vec3 col = room_pattern(style, palette, uv, local_place.xz, edging, aa);
	if (trim > 0.01) {
		int flag = int(trim * 7.0 + 0.5);
		if ((edging & (flag << 4)) == 0) { discard; }
		col = mix(ROOM_TONES[(palette >> 8) & 15], vec3(0.92, 0.74, 0.53), 0.53);
	}
	col = pow(col, vec3(2.2));
	float rim = float(unrolled < 1.0 && unrolled - travel < 0.025);
	ALBEDO = col * (1.0 - rim * 0.19);
	EMISSION = col * (paper_preview.x > 0.0 ? 0.20 : 0.075);
	ROUGHNESS = 0.99;
}
