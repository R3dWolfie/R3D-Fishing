shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// Dandelion seeds in the air round the balloon. Each keeps its height and rides the wind there
// (see Winds), so you see which way it goes further up and further down.
global uniform float daylight;
uniform vec3 pads = vec3(64.0, 46.0, 64.0);
uniform vec3 eyes;
uniform float since = 0.0;
uniform float start = 0.0;
uniform float much = 1.0;
uniform float low = 10.0;
uniform float top = 70.0;
uniform vec2 pace = vec2(3.8, 6.6);
varying float seen;
varying float lean;

float hash(float n) { return fract(sin(n * 91.3458) * 47453.5453); }

void vertex() {
	float id = float(INSTANCE_ID) + 1.0;
	vec3 home = vec3(hash(id), hash(id + 31.7), hash(id + 77.1)) * pads;
	// Its height first: it stays at that height while we go up past it.
	float y = mod(home.y - eyes.y + pads.y * 0.5, pads.y) - pads.y * 0.5 + eyes.y;
	float part = clamp((y - low) / (top - low), 0.0, 1.0);
	float way = start + part * 6.283185;
	vec2 blow = vec2(sin(way), -cos(way)) * mix(pace.x, pace.y, part);
	vec2 at = home.xz + blow * since + vec2(sin(since * 0.31 + id), cos(since * 0.27 + id * 2.0)) * 0.8;
	at = mod(at - eyes.xz + pads.xz * 0.5, pads.xz) - pads.xz * 0.5;
	vec3 rel = vec3(at.x, y - eyes.y + sin(since * 0.6 + id) * 0.4, at.y);
	float edge = max(max(abs(rel.x) / pads.x, abs(rel.z) / pads.z), abs(rel.y) / pads.y) * 2.0;
	float far = length(rel);
	seen = (1.0 - smoothstep(0.78, 1.0, edge)) * smoothstep(3.0, 5.0, far) * much * step(1.0, y);
	lean = sin(since * 0.9 + id * 3.0) * 0.35;
	float size = 0.62 * (0.75 + 0.5 * hash(id + 5.0)) * step(0.02, seen);
	// Always turned to us, and lying a little over in the wind.
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec2 q = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * VERTEX.xy;
	vec3 world = eyes + rel + (right * q.x + up * q.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0);
	// A half round of fine rays with a tuft on each, over a stem with the seed on it.
	vec2 q = p - vec2(0.0, 0.10);
	float r = length(q);
	float a = atan(q.x, q.y);
	float ray = abs(fract(a / 6.283185 * 14.0) - 0.5) * 2.0;
	float upper = smoothstep(-0.22, 0.05, q.y);
	float w = fwidth(r) + 0.02;
	float d = smoothstep(0.55, 0.95, ray) * (1.0 - smoothstep(0.62, 0.66 + w, r)) * upper * 0.55;
	vec2 tuft = vec2((ray - 1.0) * r * 0.22, r - 0.66);
	d = max(d, (1.0 - smoothstep(0.03, 0.13 + w, length(tuft))) * upper);
	d = max(d, (1.0 - smoothstep(0.02, 0.035 + w, abs(q.x))) * step(q.y, 0.02) * step(-0.78, q.y) * 0.8);
	float grain = 1.0 - smoothstep(0.7, 1.0 + w, length((q + vec2(0.0, 0.80)) / vec2(0.055, 0.13)));
	d = max(d, grain);
	vec3 c = mix(vec3(1.0, 0.98, 0.92), vec3(0.62, 0.42, 0.24), grain);
	ALBEDO = c * mix(0.34, 1.0, daylight);
	ALPHA = d * seen * 0.92;
	if (ALPHA < 0.02) { discard; }
}
