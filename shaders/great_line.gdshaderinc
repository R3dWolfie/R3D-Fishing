// The line of points she's laid along (GreatBody.pose), for everything that follows her body.
const int BONES = 64;
uniform vec4 bone_at[64];
uniform vec4 bone_up[64];
uniform float gap = 40.0;         // metres from one to the next
uniform float unit = 10.5;
uniform float lit_from = -1000.0;   // the stripes in front of this are still dark, metres behind the head

void frame_at(float s, out vec3 middle, out mat3 turn) {
	float most = gap * float(BONES - 4);
	float over = max(s - most, 0.0);
	float f = clamp(s, 0.0, most) / gap;
	int i = min(int(f), BONES - 5);
	float t = f - float(i);
	vec4 q = vec4((1.0 - t) * (1.0 - t) * (1.0 - t), 3.0 * t * t * t - 6.0 * t * t + 4.0, -3.0 * t * t * t + 3.0 * t * t + 3.0 * t + 1.0, t * t * t) / 6.0;
	vec3 d = vec3(-0.5 * (1.0 - t) * (1.0 - t), 1.5 * t * t - 2.0 * t, -1.5 * t * t + t + 0.5);
	vec3 a = bone_at[i].xyz;
	vec3 b = bone_at[i + 1].xyz;
	vec3 c = bone_at[i + 2].xyz;
	vec3 e = bone_at[i + 3].xyz;
	vec3 way = normalize(a * d.x + b * d.y + c * d.z + e * 0.5 * t * t);
	vec3 up = bone_up[i].xyz * q.x + bone_up[i + 1].xyz * q.y + bone_up[i + 2].xyz * q.z + bone_up[i + 3].xyz * q.w;
	up = normalize(up - way * dot(up, way));
	turn = mat3(cross(up, way), up, way);
	middle = a * q.x + b * q.y + c * q.z + e * q.w + way * over;
}

// The same as GreatMeshes.radius(), in units.
const float THICK[12] = {2.4, 3.7, 4.7, 5.0, 5.0, 4.9, 4.7, 4.4, 3.9, 3.2, 2.1, 0.9};

float thick_at(float share) {
	float f = pow(clamp(share, 0.0, 1.0), 0.9) * 11.0;
	int i = min(int(f), 10);
	return mix(THICK[i], THICK[i + 1], f - float(i));
}
