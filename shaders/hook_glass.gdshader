shader_type canvas_item;
render_mode unshaded;
// The hook glass: a glass float with a brass rim, a cork and rope around it. All in the
// same chunky pixels as the picture inside. Lengths are in those pixels.
uniform sampler2D view : filter_nearest, repeat_disable;
uniform vec2 grid = vec2(110.0, 124.0);
uniform vec2 mid = vec2(55.0, 69.0);
uniform float radius = 44.0;       // of the glass
uniform float rim = 7.0;
uniform float pitch = 0.0;         // how far the camera looks up
uniform float light = 1.0;         // daylight down there
uniform float call = 0.0;          // somebody comes: the brass warms up
uniform float bite = 0.0;
uniform float ripple = 9.0;        // seconds since a nibble
uniform float way = 0.0;           // more fish down (1) or up (-1)
uniform float aside = 0.0;         // look to the right (1) or left (-1)
uniform float beat = 0.0;
uniform float turn = 0.0;          // hangs a little crooked while it swings
const vec3 INK = vec3(0.051, 0.169, 0.271);

vec3 brass(float across, float facing) {
	float shade = 0.5 + 0.5 * facing;
	vec3 c = mix(vec3(0.46, 0.27, 0.15), vec3(0.84, 0.58, 0.24), smoothstep(0.1, 0.55, shade));
	c = mix(c, vec3(1.0, 0.85, 0.48), smoothstep(0.6, 0.95, shade));
	c *= 0.8 + 0.28 * sin(across * 3.1416);
	return mix(c, vec3(1.0, 0.80, 0.36), call * 0.42);
}

vec3 rope(float along) {
	float strand = fract(along);
	return mix(vec3(0.62, 0.49, 0.32), vec3(0.93, 0.84, 0.64), smoothstep(0.1, 0.75, strand) * (1.0 - step(0.86, strand)));
}

void fragment() {
	vec2 p = floor(UV * grid) + 0.5 - mid;
	float c0 = cos(turn);
	float s0 = sin(turn);
	p = mat2(vec2(c0, s0), vec2(-s0, c0)) * p;
	float r = length(p);
	vec2 dir = p / max(r, 0.001);
	float facing = dot(dir, normalize(vec2(-0.55, -0.83)));
	float outer = radius + rim;
	vec4 col = vec4(0.0);
	// The cork and its loop sit behind the rim.
	vec2 cork = p - vec2(0.0, -outer - 2.5);
	float loop_ = abs(length(p - vec2(0.0, -outer - 9.5)) - 4.6);
	if (loop_ < 2.4) {
		col = vec4(loop_ < 1.4 ? rope(atan(p.x, p.y + outer + 9.5) * 2.2) : INK, 1.0);
	}
	float top = max(abs(cork.x) - 9.0 + max(0.0, -cork.y) * 0.25, abs(cork.y) - 5.5);
	if (top < 1.0) {
		vec3 wood = mix(vec3(0.68, 0.47, 0.30), vec3(0.89, 0.70, 0.47), smoothstep(6.0, -7.0, cork.x + cork.y));
		wood *= 1.0 - 0.22 * step(0.80, fract(sin(dot(floor(cork * 0.5), vec2(12.9, 78.2))) * 437.5));
		col = vec4(top < 0.0 ? wood : INK, 1.0);
	}
	if (r < outer + 1.0) {
		float across = (r - radius) / rim;
		vec3 metal = brass(clamp(across, 0.0, 1.0), facing);
		// Rope holds the glass in three places.
		float a = atan(dir.x, dir.y);
		for (int i = 0; i < 3; i++) {
			float at = -2.36 + float(i) * 2.36;
			float off = (a - at) * outer;
			if (abs(off) < 5.0) {
				metal = abs(off) < 4.0 ? rope(across * 0.8 + off * 0.24) : INK;
			}
		}
		// A shine that runs round when a fish takes the bait.
		metal = mix(metal, vec3(1.0, 0.95, 0.62), bite * smoothstep(-0.3, 1.0, sin(a * 2.0 - beat * 9.0)) * 0.85);
		col = vec4(r > outer || r < radius + 1.0 ? INK : metal, 1.0);
	}
	if (r < radius) {
		vec2 q = p / radius;
		float k = dot(q, q);
		// Thick glass bends the edge of the picture; a nibble sends a ring through it.
		float ring = exp(-ripple * 3.0) * sin(k * 9.0 - ripple * 14.0) * 0.045;
		vec2 at = 0.5 + q * (0.40 + 0.09 * k + ring);
		vec3 sea = texture(view, at).rgb;
		// Brighter towards the surface, darker towards the bottom, wherever we look.
		float up = clamp(sin(pitch) - q.y * 0.55, -1.0, 1.0);
		sea *= 0.94 + 0.34 * up * (0.35 + 0.65 * light);
		sea += vec3(0.13, 0.26, 0.24) * light * smoothstep(0.15, 0.95, up);
		sea = mix(sea, INK * 0.75, smoothstep(0.62, 1.05, k) * 0.55);
		sea += vec3(1.0, 0.72, 0.30) * call * smoothstep(0.82, 1.0, k) * (0.05 + 0.11 * light);
		// More fish that way.
		if (way != 0.0 || aside != 0.0) {
			float unit = radius / 40.0;
			vec2 to = way != 0.0 ? vec2(p.x, p.y * way) : vec2(p.y, p.x * aside);
			float d = to.y / unit - 28.5 - 1.5 * sin(beat * 3.2);
			float arrow = max(abs(to.x) / unit + d * 1.1 - 6.0, -d);
			if (arrow < 1.4) {
				sea = arrow < 0.0 ? vec3(1.0, 0.83, 0.40) : INK;
			}
		}
		// The room in the glass: a window, a spark and a little light from below.
		float crescent = smoothstep(0.78, 0.84, r / radius) * (1.0 - step(0.92, r / radius)) * smoothstep(0.80, 0.93, facing);
		float spark = 1.0 - step(2.2, length(p - vec2(-0.30, -0.74) * radius * vec2(1.75, 0.72)));
		sea = mix(sea, vec3(0.93, 1.0, 0.98), max(crescent * 0.62, spark * 0.75));
		sea += vec3(0.50, 0.78, 0.74) * smoothstep(0.84, 0.88, r / radius) * (1.0 - step(0.94, r / radius)) * smoothstep(0.88, 0.97, -facing) * 0.30;
		col = vec4(sea, 1.0);
	}
	COLOR = col * COLOR;
}
