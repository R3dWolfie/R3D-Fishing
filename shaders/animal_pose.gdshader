shader_type spatial;
render_mode diffuse_lambert;

global uniform vec3 homely_sky;
instance uniform vec4 posture; // motion, phase, pet time, reaction
instance uniform bool otter = false;

mat2 spin(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}

void vertex() {
	float mode = posture.x;
	float now = homely_sky.x;
	float t = now + posture.y;
	float since = now - posture.z;
	float reaction = mod(posture.w, 3.0);
	float hungry = step(3.0, posture.w);
	float touch = step(0.0, since) * (1.0 - smoothstep(0.19 + hungry * 0.25, 1.3 + hungry * 0.9, since));
	float sleep = float(mode == 3.0);
	float wet = float(mode == 1.0 || mode == 2.0 || mode == 5.0 || mode == 6.0);
	float walk = float(mode == 0.0);
	float shake = float(mode == 4.0);
	vec3 pivot = CUSTOM0.xyz;
	float part = CUSTOM0.w;
	if (part >= 0.19 && part < 0.25) {
		if (part > 0.22) {
			float eye = 1.0 - max(sleep * 0.85, 0.92 * smoothstep(0.956, 0.998, cos(t * 1.69)));
			float line = otter ? 0.379 : 0.611;
			VERTEX.y = line + (VERTEX.y - line) * eye;
		}
		float angle = 0.075 * sin(t * 2.6) + 0.12 * walk * cos(t * 8.0);
		angle += touch * (reaction == 0.0 ? 0.46 : 0.27) + shake * sin(t * 32.0) * 0.2;
		VERTEX.yz = pivot.yz + spin(angle) * (VERTEX.yz - pivot.yz);
		NORMAL.yz = spin(angle) * NORMAL.yz;
		float peek = sin(t * 1.18) * (walk > 0.0 ? 0.07 : 0.27) * (1.0 - sleep);
		float turn = peek + sleep * (otter ? 0.98 : 2.7) + 0.28 * touch * sin(since * 7.0);
		VERTEX.xz = pivot.xz + spin(turn) * (VERTEX.xz - pivot.xz);
		NORMAL.xz = spin(turn) * NORMAL.xz;
		VERTEX.y -= sleep * (otter ? 0.05 : 0.105);
		if (otter && (mode == 5.0 || mode == 6.0)) {
			// The nose and ears stay above the water during a back float.
			VERTEX.y -= 0.21;
			VERTEX.yz = (pivot.yz - vec2(0.21, 0.0)) + spin(0.30) * (VERTEX.yz - pivot.yz + vec2(0.21, 0.0));
			NORMAL.yz = spin(0.30) * NORMAL.yz;
		}
	} else if (part > 0.39 && part < 0.45) {
		float sign_of_foot = sign(pivot.x);
		float step_at = sin(t * 13.2 + sign_of_foot * 1.5708);
		VERTEX.y += walk * max(step_at, 0.0) * 0.078;
		VERTEX.z += walk * step_at * 0.073;
		VERTEX.yz = pivot.yz + spin(wet * (1.05 + 0.36 * step_at) + 0.78 * sleep) * (VERTEX.yz - pivot.yz);
	} else if (part > 0.59 && part < 0.65) {
		float flutter = 0.084 * sin(t * 4.0) + shake * (0.32 + sin(t * 25.0) * 0.22);
		if (otter) {
			float crack = mode == 6.0 ? pow(max(0.0, sin(t * 7.0)), 8.0) : 0.0;
			float play = mode == 7.0 ? sin(t * 6.2) * 0.026 : 0.0;
			VERTEX.x -= sign(pivot.x) * (0.045 * wet + 0.045 * sleep + 0.036 * float(mode == 6.0));
			VERTEX.y += crack * 0.084 + play + sleep * 0.063 - 0.064 * float(mode == 6.0)
				- max(0.0, sin(t * 13.2 + sign(pivot.x) * 1.57)) * walk * 0.06;
			VERTEX.z -= 0.11 * sleep + 0.035 * wet + 0.047 * float(mode == 6.0);
		}
		float wing = flutter * sign(pivot.x) * (1.0 - sleep);
		VERTEX.xy = pivot.xy + spin(wing) * (VERTEX.xy - pivot.xy);
		NORMAL.xy = spin(wing) * NORMAL.xy;
	} else if (part > 0.79 && part < 0.85) {
		float tail = sin(t * (wet > 0.0 ? 6.0 : 2.1)) * (wet > 0.0 ? 0.53 : 0.23);
		float tip = clamp((pivot.z - VERTEX.z) * 2.0, 0.0, 1.0);
		tail = mix(tail, 1.1 + tip * 1.8, sleep);
		VERTEX.xz = pivot.xz + spin(tail) * (VERTEX.xz - pivot.xz);
		NORMAL.xz = spin(tail) * NORMAL.xz;
		VERTEX.y -= sleep * 0.14 * tip;
	} else if (part > 0.89) {
		float prop = float(mode == 6.0 || mode == 7.0);
		VERTEX = pivot + (VERTEX - pivot) * prop;
		VERTEX.y += mode == 7.0 ? 0.045 + abs(sin(t * 6.2)) * 0.16 : -0.019;
		VERTEX.z += mode == 7.0 ? 0.10 : 0.0;
		VERTEX.x += mode == 7.0 ? cos(t * 6.2) * 0.14 : 0.0;
	}
	float bob = sin(t * 4.3) * 0.022 * wet + walk * abs(sin(t * 12.1)) * 0.030;
	float bounce = sin(since * 6.283) * touch * float(reaction == 2.0);
	float tilt = sin(t * 6.1) * walk * 0.085 + sin(t * 30.0) * shake * 0.14;
	VERTEX.xy = spin(tilt) * VERTEX.xy;
	NORMAL.xy = spin(tilt) * NORMAL.xy;
	VERTEX.y = (VERTEX.y + bob + 0.068 * bounce) * (1.0 - sleep * 0.30);
	VERTEX.y *= 1.0 + sin(t * 2.25) * (0.014 + sleep * 0.016);
}

void fragment() {
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ROUGHNESS = 0.83;
}
