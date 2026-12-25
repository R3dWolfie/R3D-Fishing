shader_type canvas_item;
render_mode blend_disabled, unshaded;
// One step of the small waves round the camera, on a square of dots that lies on the sea. Red is
// how high the water stands, green how fast it rises, blue foam, and alpha says where it can't
// be: posts, hulls and the beach throw rings back. See SeaRipples.
uniform sampler2D before : filter_nearest, repeat_disable;
uniform vec2 shift = vec2(0.0);          // how many dots the square has moved since
uniform vec4 box = vec4(0.0, 0.0, 40.0, 0.15625);     // its middle, how wide it is and how wide a dot
uniform float delta = 0.016;
uniform float speed = 2.7;
uniform float time = 0.0;
uniform float rain = 0.0;
uniform int touch_count = 0;
uniform vec4 touches[32];                // x, z, how wide, how hard (up is more)
uniform vec4 touches_more[32];           // which way it goes, how much foam it makes, how long it is
uniform int post_count = 0;
uniform vec4 posts[24];                  // x, z, half how thick; or a hull: half how long, and w its heading
uniform sampler2D ground : filter_linear, repeat_disable;     // the heights of the land, 401 dots over 1000 m
const float SIDE = 256.0;

float roll(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec4 dot_at(vec2 cell) {
	if (cell.x < 0.0 || cell.y < 0.0 || cell.x >= SIDE || cell.y >= SIDE) { return vec4(0.0); }
	return texelFetch(before, ivec2(cell), 0);
}

void fragment() {
	vec2 cell = floor(UV * SIDE) + shift;
	vec4 me = dot_at(cell);
	vec4 e = dot_at(cell + vec2(1.0, 0.0));
	vec4 w = dot_at(cell - vec2(1.0, 0.0));
	vec4 s = dot_at(cell + vec2(0.0, 1.0));
	vec4 n = dot_at(cell - vec2(0.0, 1.0));
	vec4 se = dot_at(cell + vec2(1.0, 1.0));
	vec4 nw = dot_at(cell - vec2(1.0, 1.0));
	vec4 sw = dot_at(cell + vec2(-1.0, 1.0));
	vec4 ne = dot_at(cell + vec2(1.0, -1.0));
	vec2 at = box.xy + (UV - 0.5) * box.z;
	float round_ = (mix(e.r, me.r, e.a) + mix(w.r, me.r, w.a) + mix(s.r, me.r, s.a) + mix(n.r, me.r, n.a)) * 0.2
		+ (mix(se.r, me.r, se.a) + mix(nw.r, me.r, nw.a) + mix(sw.r, me.r, sw.a) + mix(ne.r, me.r, ne.a)) * 0.05;
	float k = min(speed * delta / box.w, 0.62);
	float up = me.g + (round_ - me.r) * 4.0 * k * k / delta;
	up -= me.r * 1.2 * delta;                           // and lies flat again in the end
	up *= exp(-0.38 * delta);
	float foam = mix(me.b, (e.b + w.b + s.b + n.b) * 0.25, min(3.0 * delta, 0.5)) * exp(-0.42 * delta) - 0.012 * delta;
	for (int i = 0; i < touch_count; i++) {
		vec4 t = touches[i];
		vec4 m = touches_more[i];
		vec2 d = at - t.xy;
		vec2 way = m.xy;
		float fast = length(way);
		if (fast < 0.01) {
			float r = dot(d, d) / (t.z * t.z);
			if (r < 6.0) {
				up += t.w * (1.0 - r * 0.7) * exp(-r) * delta;
				foam += m.z * exp(-r * 1.4) * delta;
			}
		} else {
			// Something that goes along: it pushes water up in front and leaves a hole behind.
			way /= fast;
			float along = dot(d, way);
			float aside = dot(d, vec2(-way.y, way.x));
			float half_ = m.w;
			float a = max(abs(along) - half_, 0.0);
			float r = (a * a + aside * aside) / (t.z * t.z);
			if (r < 8.0) {
				up += t.w * exp(-r) * clamp(along / (half_ + t.z), -1.0, 1.0) * delta;
				float rim = exp(-pow(abs(sqrt(r) - 1.05), 2.0) * 7.0);
				foam += m.z * delta * (rim * 0.55 * smoothstep(-0.2, 1.0, along / half_) + 1.3 * exp(-aside * aside / (t.z * t.z * 0.30)) * exp(-pow(abs((along + half_ + t.z * 0.6) / (t.z * 0.7)), 2.0)));
			}
		}
	}
	if (rain > 0.01) {
		vec2 spot = floor(at / 0.32);
		float beat = floor(time * 9.0 + roll(spot) * 9.0);
		if (roll(spot + beat * 1.7) < rain * 0.035 && fract(time * 9.0 + roll(spot) * 9.0) < 0.35) {
			vec2 mid = (spot + 0.5) * 0.32;
			up -= 9.0 * exp(-dot(at - mid, at - mid) / 0.010) * delta;
		}
	}
	float solid = 0.0;
	for (int i = 0; i < post_count; i++) {
		vec2 d = at - posts[i].xy;
		solid = max(solid, step(dot(d, d), posts[i].z * posts[i].z));
	}
	if (texture(ground, (at + 500.0) / 1000.0 * (400.0 / 401.0) + 0.5 / 401.0).r > -0.02) { solid = 1.0; }
	float high = (me.r + up * delta) * (1.0 - solid);
	// It ends softly at the rim, so nothing comes back from there.
	vec2 rim = smoothstep(vec2(0.5), vec2(0.42), abs(UV - 0.5));
	float in_ = mix(0.90, 1.0, rim.x * rim.y);
	COLOR = vec4(clamp(high * in_, -0.6, 0.6), clamp(up * in_ * (1.0 - solid), -8.0, 8.0), clamp(foam, 0.0, 1.0) * in_, solid);
}
