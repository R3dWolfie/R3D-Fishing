shader_type canvas_item;

#include "room_patterns.gdshaderinc"

uniform int style = 0;
uniform int palette = 0;
uniform float zoom = 1.0;

void fragment() {
	vec2 uv = vec2(UV.x - 0.5, 0.5 - UV.y);
	float aspect = length(dFdy(UV)) / max(length(dFdx(UV)), 0.00001);
	vec2 p = uv * vec2(aspect, 1.0) * 0.86 * zoom;
	if (style == 15 || style == 22 || style == 23) {
		p = uv * (style == 22 ? 8.7 : (style == 15 ? 5.0 : 3.0));
		if (style == 15) { p = vec2(p.x * zoom, 1.25 + p.y * 0.5); }
		if (style == 22) { p += vec2(3.0); }
	}
	float aa = max(length(dFdx(p)), length(dFdy(p))) * 0.47;
	COLOR = vec4(room_pattern(style, palette, p, p, 15, aa), 1.0);
}
