shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// A ship's hull: its own wood, or a main colour and a second colour with a pattern drawn from both.
// The light and dark of the boards stay underneath, like real paint.
#include "answer.gdshaderinc"
uniform float trim_above = 99.0;       // local height where the trim starts
uniform bool around = false;           // the pattern wraps round a bowl instead of running along the sides
instance uniform vec4 paint : source_color = vec4(1.0, 1.0, 1.0, 0.0);      // the old flower paint
instance uniform vec4 hull_main : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform vec4 hull_trim : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform int pattern = 0;
instance uniform float cut = 1000.0;   // nothing above this: half-built ships
varying vec3 local;
varying vec3 where;

void vertex() {
	local = VERTEX;
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// 1 inside a shape whose edge is at d = 0, softened by a pixel.
float inside(float d) {
	float w = fwidth(d) * 0.8 + 0.0005;
	return smoothstep(-w, w, d);
}

// Rows of cells, every other one moved half a cell.
vec2 cell(vec2 p, float rows) {
	vec2 q = p * rows;
	q.x += 0.5 * mod(floor(q.y), 2.0);
	return fract(q) - 0.5;
}

// How much of the second colour, 0 to 1.
float drawn(int kind, vec2 p) {
	if (kind == 1) {
		return inside(0.22 - abs(fract(p.y * 3.4) - 0.5));
	} else if (kind == 2) {
		return inside(0.21 - length(cell(p, 4.6)));
	} else if (kind == 3) {
		float y = fract(p.y * 2.7 + 0.17 * sin(p.x * 7.5));
		return inside(0.17 - abs(y - 0.5)) + 0.35 * inside(0.05 - abs(y - 0.12));
	} else if (kind == 4) {
		vec2 q = p * vec2(5.2, 6.6);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 c = vec2(fract(q.x) - 0.5, fract(q.y) + 0.05);
		float r = length(c);
		// A soft second colour in the round of each scale, and a line round its edge.
		return 0.3 * inside(0.42 - r) * smoothstep(0.1, 0.45, r) + inside(0.055 - abs(r - 0.5));
	} else if (kind == 5) {
		vec2 c = cell(p, 3.1);
		float a = atan(c.x, c.y);
		float r = 0.30 * mix(0.5, 1.0, pow(abs(cos(a * 2.5)), 1.6));
		return inside(r - length(c));
	} else if (kind == 6) {
		float y = p.y * 5.5;
		float row = floor(y);
		float x = p.x * 0.9 + row * 0.37;
		float seam = inside(0.07 - min(fract(y), 1.0 - fract(y)));
		float butt = inside(0.02 - min(fract(x), 1.0 - fract(x)));
		float nail = inside(0.016 - length(vec2((fract(x) - 0.05) / 0.9, (fract(y) - 0.5) / 5.5)));
		return max(max(seam, butt), nail) + 0.22 * mod(row, 2.0);
	}
	return 0.0;
}

void fragment() {
	if (local.y > cut) { discard; }
	vec3 wood = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float grain = dot(wood, vec3(0.3, 0.59, 0.11));
	float shade = clamp(0.45 + grain * 1.35, 0.0, 1.15);
	vec3 c = mix(wood, paint.rgb * shade, paint.a);
	vec3 base = hull_main.a > 0.0 ? hull_main.rgb * shade : c;
	// Without a second colour the pattern is a lighter shade of the first.
	vec3 second = hull_trim.a > 0.0 ? hull_trim.rgb * shade : mix(hull_main.a > 0.0 ? hull_main.rgb : wood, vec3(1.0, 0.93, 0.8), 0.55) * shade;
	vec2 p = around ? vec2(atan(local.x, local.z) * 0.95, local.y) : vec2(local.z, local.y);
	float amount = pattern > 0 ? clamp(drawn(pattern, p), 0.0, 1.0) : 0.0;
	amount = max(amount, step(trim_above, local.y) * hull_trim.a);
	c = mix(base, second, amount);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = answer_light(where, c);
}
