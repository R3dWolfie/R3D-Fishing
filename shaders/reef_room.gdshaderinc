// Rooms under water: vertex colour paint like everything else (alpha below 1 glows), and
// the light of the waves moving over floors and hoops while the sun is up. Deeper down
// it fades and only the lamps are left.
global uniform float wave_time;
global uniform float daylight;
uniform float glow_strength = 2.5;
#ifdef MANY
// Many rooms in one mesh: x is its paint (0 for none), y how bright its lamps burn.
uniform vec4 paints[16] : source_color;
varying flat vec4 own;
#else
instance uniform vec4 paint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform float lamps = 1.0;                  // how bright the lamps in it burn
#endif
varying vec3 at;
varying vec3 up;

void vertex() {
#ifdef MANY
	own = CUSTOM0;
#endif
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Nets of light sliding over each other.
float caustic(vec2 p) {
	float a = sin(p.x * 1.7 + 1.3 * sin(p.y * 1.1 + wave_time * 0.45) + wave_time * 0.32);
	float b = sin(p.y * 1.9 + 1.4 * sin(p.x * 1.2 - wave_time * 0.38) - wave_time * 0.27);
	float c = sin((p.x + p.y) * 1.3 + 1.2 * sin((p.x - p.y) * 0.9 + wave_time * 0.3) + wave_time * 0.4);
	float net = 1.0 - min(abs(a + b), min(abs(b + c), abs(a - c)));
	return pow(clamp(net, 0.0, 1.0), 7.0);
}

void fragment() {
#ifdef MANY
	vec4 first = own.x > 0.5 ? vec4(paints[int(own.x) - 1].rgb, 0.88) : vec4(0.0);
	vec4 second = own.z > 0.5 ? vec4(paints[int(own.z) - 1].rgb, 0.88) : vec4(0.0);
	float lamps = own.y;
#else
	vec4 first = paint;
	vec4 second = paint;
#endif
	// The last steps of alpha say which brush reaches this bit, everything below glows.
	float tag = floor((1.0 - COLOR.a) * 255.0 + 0.5);
	float glow = tag < 3.0 ? 0.0 : 1.0 - COLOR.a;
	vec4 coat = tag < 0.5 ? first : (tag < 1.5 ? second : vec4(0.0));
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float grain = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, coat.rgb * clamp(0.45 + grain * 1.35, 0.0, 1.15), coat.a);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	float sun = daylight * exp(at.y * 0.045) * smoothstep(-0.2, 0.9, up.y);
	// By day, near the surface, a lamp is a warm spot of colour. Burning full it was only white.
	float dim = mix(1.0, 0.42, clamp(daylight * exp(at.y * 0.025), 0.0, 1.0));
	EMISSION = c * glow * glow_strength * lamps * dim
		+ c * vec3(0.72, 1.0, 0.94) * caustic(at.xz) * sun * 0.8;
}
