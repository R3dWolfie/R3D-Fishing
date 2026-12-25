shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Fish, and everything else that swims. Vertex colour is the paint, alpha below 1 glows.
// Under water a fish has a dark back and a light belly, scales that flash one by one when it
// turns, a net of light on its back near the surface and a thin rim of light against the deep.
#include "answer.gdshaderinc"
#include "undersea.gdshaderinc"
#include "fish_body.gdshaderinc"
global uniform float daylight;
uniform float glow_strength = 3.0;
uniform bool thin_fins = false;          // the next pass draws the fins, see-through
uniform float dry_light = 0.0;           // 1 for a picture in a menu: no sea around it
uniform vec4 tint : source_color = vec4(1.0);

varying flat vec4 iris_paint;             // an eye's colour, and how much it glows
varying flat float slit;

void vertex() {
	if (UV2.x > 2.5 && UV2.x < 3.5) {
		// FishKit._iris says it all in one number.
		float v = round(UV2.y);
		slit = floor(v / 524288.0);
		v -= slit * 524288.0;
		iris_paint = vec4(mod(v, 32.0), mod(floor(v / 32.0), 32.0), mod(floor(v / 1024.0), 32.0), 0.0) / 31.0;
		iris_paint.a = floor(v / 32768.0) / 15.0;
	}
	swim(VERTEX, NORMAL, UV, UV2, CUSTOM0);
	part = UV2;
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (thin_fins && is_fin(UV2.x)) {
		VERTEX = vec3(0.0);
	}
}

// One scale: its own number, how far to its round end, and the shadow of the one before it.
vec3 scale_at(vec2 p, out float edge, out float shade) {
	float row = floor(p.x);
	float f = p.x - row;
	float up0 = p.y + 0.5 * mod(row - 1.0, 2.0);
	float up1 = p.y + 0.5 * mod(row, 2.0);
	float y0 = (fract(up0) - 0.5) * 2.0;
	float y1 = (fract(up1) - 0.5) * 2.0;
	float end0 = 0.62 * sqrt(max(0.0, 1.0 - y0 * y0));
	float end1 = 1.0 + 0.62 * sqrt(max(0.0, 1.0 - y1 * y1));
	vec2 id;
	if (f < end0) {
		id = vec2(row - 1.0, floor(up0));
		edge = end0 - f;
		shade = 0.0;
	} else {
		id = vec2(row, floor(up1));
		edge = end1 - f;
		shade = 1.0 - smoothstep(0.0, 0.34, f - end0);
	}
	vec2 h = under_hash(id + 3.7);
	return vec3(h, fract(h.x * 7.3 + h.y * 3.1));
}

void fragment() {
	int what = int(part.x + 0.5);
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * tint.rgb;
	// A little stronger than life: the sea takes some of it away again.
	c = max(mix(vec3(dot(c, vec3(0.30, 0.55, 0.15))), c, 1.22), vec3(0.0));
	c = mix(c, flush.rgb * (0.55 + 0.45 * dot(c, vec3(0.3, 0.55, 0.15)) * 2.0), flush.a * float(what != EYE));
	float glow = (1.0 - COLOR.a) * lamp;
	float lit = answer(where);
	float far = length(VERTEX);
	float wet = (1.0 - smoothstep(-0.45, 0.05, where.y)) * (1.0 - dry_light);
	float day = mix(daylight * mix(0.6, 1.0, wet), 0.6, dry_light);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 n = NORMAL;
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 extra = vec3(0.0);
	ROUGHNESS = 0.8;
	SPECULAR = 0.0;
	if (what == EYE) {
		// Iris, pupil and shine on the ball. The pupil goes to what it looks at.
		c = pow(iris_paint.rgb, vec3(2.2)) * tint.rgb;
		glow = iris_paint.a * lamp;
		vec2 p = UV;
		vec2 to = p - gaze.xy * 0.24;
		float pupil = slit > 0.5 ? length(to * vec2(2.7, 1.0)) : length(to);
		float ring = length(p - gaze.xy * 0.12);
		float soft = clamp(fwidth(ring) * 0.8, 0.02, 0.3);
		vec3 iris = mix(c * 0.55, c * 1.25 + 0.05, smoothstep(0.25, -0.75, p.y));      // lighter below, like a wet marble
		iris *= 0.9 + 0.2 * smoothstep(0.5, 0.75, ring);
		vec3 white = vec3(0.83, 0.80, 0.72) * mix(0.75, 1.0, smoothstep(-1.0, 0.6, p.y));
		vec3 eye = mix(iris, vec3(0.012, 0.008, 0.016), 1.0 - smoothstep(0.53 - soft, 0.53 + soft, pupil));
		eye = mix(eye, c * 0.16, smoothstep(0.76 - soft, 0.80 + soft * 0.4, ring));
		eye = mix(eye, white, smoothstep(0.87 - soft * 0.5, 0.90 + soft, ring));
		// The shine stays with the light while the eye turns: that is what makes it wet.
		float shine = 1.0 - smoothstep(0.17, 0.25, length(n.xy - vec2(-0.24, 0.36)));
		float small_ = 1.0 - smoothstep(0.07, 0.13, length(n.xy - vec2(0.27, -0.26)));
		ALBEDO = eye;
		ROUGHNESS = 0.12;
		SPECULAR = 0.5;
		float open = clamp(max(shine, small_ * 0.6), 0.0, 1.0);
		ALBEDO = mix(ALBEDO, vec3(0.95), open);
		EMISSION = eye * (0.20 + 2.4 * glow * glow * (1.0 - step(0.8, ring))) * (1.0 + 2.0 * lit) + vec3(0.9, 0.97, 1.0) * open * (0.22 + 0.5 * day);
	} else {
		if (is_fin(part.x)) {
			float ray;
			c = fin_paint(c, UV, part.y, ray);
			extra += c * day * 0.20 * UV.y;                       // light comes through thin skin
		} else if (what == SKIN) {
			vec3 half_ = normalize(VIEW + up * 1.15);
			float shine = pow(max(dot(n, half_), 0.0), 11.0) * 0.16;
			float scales = part.y;
			if (scales > 0.5) {
				vec2 p = vec2(UV.x * scales, (UV.y * 0.5 + 0.5) * scales * 0.62);
				vec2 wide = fwidth(p);
				float fine = 1.0 - smoothstep(0.20, 0.52, max(wide.x, wide.y));
				if (fine > 0.01) {
					float edge;
					float shade;
					vec3 own = scale_at(p, edge, shade);
					c *= 1.0 + fine * (0.13 * (own.z - 0.5) - 0.20 * shade + 0.10 * (1.0 - smoothstep(0.0, 0.3, edge)));
					vec3 tip = normalize(n + (own - 0.5) * 0.62);
					shine += fine * pow(max(dot(tip, half_), 0.0), 42.0) * 0.75;
				}
				// Mother of pearl, faint, where you look along the skin.
				vec3 pearl = 0.5 + 0.5 * cos(6.283 * (facing * 0.9 + UV.x * 0.5 + vec3(0.0, 0.33, 0.67)));
				extra += pearl * (c + 0.05) * (1.0 - facing) * 0.16 * day;
			}
			extra += mix(vec3(0.75, 0.95, 1.0), c * 2.6 + 0.12, 0.45) * shine * day;
			ROUGHNESS = 0.36;
			SPECULAR = scales > 0.5 ? 0.42 : 0.18;
		}
		// The sea behind it shows as a thin bright line along the back.
		float rim = pow(1.0 - facing, 3.0) * (0.35 + 0.65 * clamp(dot(n, up) * 0.6 + 0.5, 0.0, 1.0));
		extra += vec3(0.30, 0.72, 0.80) * rim * wet * (0.05 + 0.34 * day);
		ALBEDO = c;
		EMISSION = c * (glow * glow_strength * (1.0 + 0.6 * split + 4.0 * lit) + 0.25 * lit + 0.16 * day * wet) + extra;
	}
	float reach = sea_net_reach(-where.y, daylight) * wet * (1.0 - smoothstep(14.0, 26.0, far));
	if (reach > 0.01) {
		float net = sea_net(where.xz * 1.15 + where.y * 0.4, wave_time);
		EMISSION += vec3(0.62, 0.95, 0.85) * net * reach * max(dot(n, up), 0.0) * (ALBEDO + 0.04) * 1.1;
	}
}
