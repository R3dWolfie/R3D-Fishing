// One soft body, bent along a line of points, so that it follows its own head round every
// corner. CUSTOM0 says how a point sways and when, CUSTOM1 where it goes with its fin folded.
const int BONES = 16;
uniform vec3 spine[16];
uniform vec3 rights[16];
uniform float from = 0.1;                    // the head, up to here, is stiff
uniform float to = 1.0;
uniform float beat = 0.0;                    // the tail
uniform float wag = 0.0;                     // metres
uniform float drift = 0.0;                   // the fins' own slow time
uniform float flutter = 1.0;
uniform float flare = 1.0;                   // 0 fins folded, 1 open
uniform vec3 hang = vec3(0.0);               // out of the water thin things hang down

vec3 bone(int i) {
	return spine[clamp(i, 0, BONES - 1)];
}

void bend(inout vec3 v, inout vec3 n) {
	if (v.z <= from) {
		return;
	}
	float along = (v.z - from) / (to - from);
	v.x += sin(beat - along * 4.4) * wag * along * along;
	float f = clamp(along, 0.0, 1.0) * float(BONES - 1);
	int i = min(int(f), BONES - 2);
	float t = f - float(i);
	vec3 b = bone(i);
	vec3 c = bone(i + 1);
	vec3 a = i == 0 ? b * 2.0 - c : bone(i - 1);
	vec3 d = i == BONES - 2 ? c * 2.0 - b : bone(i + 2);
	vec3 e = 2.0 * a - 5.0 * b + 4.0 * c - d;
	vec3 g = 3.0 * b - a - 3.0 * c + d;
	vec3 middle = 0.5 * (2.0 * b + (c - a) * t + e * t * t + g * t * t * t);
	vec3 back = normalize((c - a) + 2.0 * e * t + 3.0 * g * t * t);
	vec3 right = mix(rights[i], rights[i + 1], t);
	right = normalize(right - back * dot(right, back));
	mat3 turn = mat3(right, cross(back, right), back);
	v = middle + turn * vec3(v.xy, max(along - 1.0, 0.0) * (to - from));
	n = turn * n;
}
