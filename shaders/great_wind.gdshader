shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// Air and water that shoot past whoever sits on her nose. Each streak has a place in a long box round our
// eyes, and moves through it as fast as we fly. Custom: where in the box, how far along, its own number.
uniform vec3 eye;
uniform vec3 way;                      // which way we go
uniform float fast = 0.0;              // metres a second
uniform float come = 0.0;              // how far we've come
uniform float spray = 0.0;             // 0 to 1: water in the air
varying float strong;
varying float wet;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	wet = step(own.w, 0.70);
	vec3 side = normalize(cross(way, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(side, way);
	const float LONG = 72.0;
	float along = (fract(own.z - come / LONG) - 0.35) * LONG;
	// Not through our own face: they pass round us.
	vec2 off = (own.xy - 0.5) * vec2(38.0, 26.0);
	off += normalize(off + vec2(0.001)) * 2.4;
	if (wet > 0.5) { off.y = -7.0 + own.y * 13.0 - 0.0035 * along * along; }
	vec3 at = eye + way * along + side * off.x + up * off.y;
	float quick = smoothstep(30.0, 115.0, fast);
	float stretch = mix(0.5, 3.6, quick) * (wet > 0.5 ? 0.13 : 1.0);
	float thick = wet > 0.5 ? 0.012 + 0.030 * fract(own.w * 57.0) : 0.006;
	vec3 look = normalize(at - eye);
	vec3 across = normalize(cross(way, look) + vec3(0.0001));
	// Never thinner than most of a dot of the picture.
	float full = thick;
	thick = max(thick, 0.40 * distance(at, eye) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y));
	at += way * VERTEX.x * stretch + across * VERTEX.y * 2.0 * thick;
	strong = (wet > 0.5 ? spray * 1.05 : 0.26 * quick) * smoothstep(-24.0, -12.0, along) * smoothstep(46.0, 22.0, along) * mix(1.0, clamp(full / thick, 0.0, 1.0), 0.75);
	// Not right before our eyes: there it would be a white bar.
	strong *= smoothstep(3.0, 11.0, distance(eye + way * along + side * off.x + up * off.y, eye)) * smoothstep(0.0, 5.0, along + 3.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	if (strong < 0.004) { VERTEX = vec3(0.0); }
}

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float y = abs(UV.y * 2.0 - 1.0);
	float glow = (1.0 - x * x) * (1.0 - y) * strong;
	ALBEDO = mix(vec3(0.55, 0.68, 1.0), vec3(0.80, 0.90, 1.0), wet) * glow;
	FOG = vec4(0.0);
}
