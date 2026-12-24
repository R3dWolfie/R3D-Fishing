// Lamps can all go dark for a while, from one place outwards: xy is where (x and z), z how
// many metres round it are dark by now. Nothing is switched off for that.
global uniform vec4 lamp_hush;

float awake(vec3 at) {
	return lamp_hush.z <= 0.0 ? 1.0 : smoothstep(lamp_hush.z - 2.0, lamp_hush.z + 2.0, distance(at.xz, lamp_hush.xy));
}
