shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// The balloon: patches sewn together, fat like a quilt. It breathes, and the flame in its mouth
// lights it from inside. UV.x goes once round, UV.y from the mouth to the crown.
#include "answer.gdshaderinc"
global uniform float daylight;
const float GORES = 16.0;
const float ROWS = 9.0;
instance uniform vec4 first : source_color = vec4(1.0, 1.0, 1.0, 0.0);      // a says it was chosen
instance uniform vec4 second : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform vec4 third : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform vec4 paint : source_color = vec4(1.0, 1.0, 1.0, 0.0);      // the flower paint of the dock
instance uniform int quilt = 0;
instance uniform float heat = 0.15;
instance uniform float fill = 1.0;          // 0 lies flat, 1 stands up round
instance uniform float beat = 0.0;          // each breathes in its own time
uniform float middle = 8.0;                 // the height it's widest at, and of its mouth
uniform float mouth = 3.5;
varying vec3 local;
varying vec3 where;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030) + 0.17);
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void vertex() {
	float up = clamp(UV.y, 0.0, 1.0);
	// It breathes: a slow swell that runs from the mouth to the crown, and a little more under the flame.
	float swell = sin(TIME * 1.15 + beat - up * 3.0) * 0.011 + sin(TIME * 0.61 + beat * 2.0 + UV.x * 12.566) * 0.007;
	float belly = sin(up * 3.14159);
	vec3 out_ = normalize(vec3(VERTEX.x, 0.0001, VERTEX.z));
	float r = length(VERTEX.xz);
	VERTEX.xz += out_.xz * r * (swell * belly + heat * 0.012 * belly);
	// The skirt round the mouth flaps in the draught.
	VERTEX.xz += out_.xz * (1.0 - smoothstep(0.0, 0.06, up)) * sin(TIME * 5.3 + UV.x * 62.8) * 0.018 * (0.4 + heat);
	if (fill < 1.0) {
		// Half empty it hangs in folds and sags to one side.
		float slack = 1.0 - fill;
		float folds = sin(UV.x * 6.2832 * 8.0 + up * 5.0) * 0.5 + 0.5;
		VERTEX.xz *= mix(1.0, 0.30 + 0.20 * folds, slack * smoothstep(0.02, 0.35, up));
		VERTEX.y = mix(VERTEX.y, mouth + (VERTEX.y - mouth) * (0.22 + 0.10 * folds), slack);
		VERTEX.x += slack * slack * up * 1.5;
	}
	local = VERTEX;
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 warm(int i) {
	if (i == 0) { return vec3(0.964, 0.866, 0.690); }     // cream
	if (i == 1) { return vec3(0.929, 0.541, 0.427); }     // coral
	if (i == 2) { return vec3(0.965, 0.796, 0.435); }     // butter
	if (i == 3) { return vec3(0.447, 0.690, 0.647); }     // sea
	if (i == 4) { return vec3(0.941, 0.690, 0.710); }     // rose
	if (i == 5) { return vec3(0.561, 0.698, 0.427); }     // moss
	if (i == 6) { return vec3(0.545, 0.702, 0.835); }     // sky
	return vec3(0.831, 0.420, 0.373);                      // poppy
}

// One of our own three, or of the warm ones when nobody chose.
vec3 colour(int i) {
	if (first.a + second.a + third.a < 0.5) {
		return pow(warm(i), vec3(2.2));
	}
	vec3 a = first.a > 0.5 ? first.rgb : pow(vec3(0.964, 0.866, 0.690), vec3(2.2));
	vec3 b = second.a > 0.5 ? second.rgb : mix(a, vec3(1.0, 0.90, 0.72), 0.62);
	vec3 c = third.a > 0.5 ? third.rgb : mix(a, vec3(0.80, 0.42, 0.28), 0.30);
	int n = i - (i / 3) * 3;
	return n == 0 ? a : (n == 1 ? b : c);
}

int pick(vec2 cell) {
	int g = int(cell.x + 0.5);
	int r = int(cell.y + 0.5);
	bool ours = first.a + second.a + third.a > 0.5;
	if (quilt == 1) { return ours ? g : (g % 2 == 0 ? 0 : (g % 4 == 1 ? 1 : 3)); }            // stripes
	if (quilt == 2) { return ours ? r : (r % 2 == 0 ? 0 : (r % 4 == 1 ? 6 : 2)); }            // rings
	if (quilt == 3) { int s = (g + r) % (ours ? 3 : 4); return ours ? s : (s == 0 ? 0 : (s == 1 ? 1 : (s == 2 ? 2 : 3))); }   // a swirl
	if (quilt == 4) { return (g + r) % 2 == 0 ? 0 : (ours ? 1 + (r / 2) % 2 : (r % 4 < 2 ? 4 : 5)); }                          // checks
	return int(hash(cell + 3.0) * 7.99);
}

void fragment() {
	vec2 grid = vec2(UV.x * GORES, UV.y * ROWS);
	vec2 cell = floor(grid);
	cell.x = mod(cell.x, GORES);
	vec2 q = fract(grid);
	vec3 c = colour(pick(cell));
	// Some patches have a print of their own.
	float round_ = clamp(length(local.xz) * 0.30, 0.16, 1.2);         // how wide a strip of cloth is here, in rows
	vec2 cloth = vec2((q.x - 0.5) * round_, q.y - 0.5);          // about square on the cloth
	float print = hash(cell + 11.0);
	float near = 1.0 - smoothstep(0.010, 0.05, fwidth(cloth.y));        // from far off it's one colour
	vec3 light = mix(c, vec3(1.0, 0.95, 0.84), 0.42);
	float drawn = 0.0;
	if (print < 0.20) {
		vec2 d = fract(cloth * 5.0 + 0.5) - 0.5;
		drawn = 1.0 - smoothstep(0.17, 0.23, length(d));
	} else if (print < 0.36) {
		drawn = smoothstep(0.30, 0.36, abs(fract(cloth.x * 5.0) - 0.5));
	} else if (print < 0.50) {
		drawn = 0.45 * (step(0.5, fract(cloth.x * 4.0)) + step(0.5, fract(cloth.y * 4.0)));
	}
	float roomy = smoothstep(0.35, 0.65, round_);                         // none on the narrow bits round the mouth
	c = mix(c, light, drawn * 0.62 * mix(0.35, 1.0, near) * roomy);
	c = mix(c, paint.rgb * (0.55 + 0.6 * dot(c, vec3(0.3, 0.59, 0.11))), paint.a * 0.7);
	// Seams, and the stitches beside them.
	vec2 edge = min(q, 1.0 - q) * vec2(round_, 1.0);
	float seam = min(edge.x, edge.y);
	float w = fwidth(seam) + 0.0005;
	c *= mix(1.0, 0.72, 1.0 - smoothstep(0.010, 0.030 + w, seam));
	float beside = 1.0 - smoothstep(0.012, 0.012 + w, abs(seam - 0.075));
	float along = edge.x < edge.y ? cloth.y : cloth.x;
	float dash = smoothstep(0.35, 0.42, abs(fract(along * 9.0) - 0.5) * 2.0);
	c = mix(c, vec3(1.0, 0.94, 0.82), beside * dash * 0.75 * near * roomy);
	// Each patch is filled, so its light falls like on a cushion.
	vec2 puff = (q - 0.5) * 2.0;
	puff = sign(puff) * pow(abs(puff), vec2(3.0));
	vec3 n = NORMAL;
	vec3 side = normalize(cross((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, n) + vec3(0.0001));
	vec3 rise = cross(n, side);
	n = normalize(n + (side * puff.x + rise * puff.y) * 0.30 * (FRONT_FACING ? 1.0 : -1.0));
	NORMAL = n;
	// The flame lights it from inside, most of all round the mouth.
	float far = length(local - vec3(0.0, mouth - 0.2, 0.0));
	float lit = heat * (0.55 + 1.5 * exp(-far * 0.23));
	float dark = 1.0 - clamp(daylight, 0.0, 1.0);
	vec3 fire = c * mix(vec3(1.0, 0.80, 0.55), vec3(1.0, 0.62, 0.30), 0.5);
	if (!FRONT_FACING) {
		// Inside you see the day through it.
		ALBEDO = c * 0.72;
		EMISSION = c * daylight * 0.26 + fire * lit * (0.55 + 1.1 * dark);
	} else {
		ALBEDO = c;
		EMISSION = fire * lit * (0.10 + 1.35 * dark);
	}
	ROUGHNESS = 1.0;
	EMISSION += answer_light(where, c);
}
