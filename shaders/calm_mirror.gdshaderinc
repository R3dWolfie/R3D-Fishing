// Where still water shows a star: the look goes down there and bounces off towards it. The spot on
// the water comes back in `spot`, how far it is in `far`. `rings_` is x, z and how much: rings that
// run over the mirror and move everything in it a little. Needs wave_time and calm_patch.gdshaderinc.
vec3 calm_bounce(vec3 d, vec3 eye, float high_, vec4 rings_, out vec2 spot, out float far) {
	float up = max(d.y, 0.004);
	vec3 way_ = vec3(d.x, -up, d.z);
	far = max(eye.y - high_, 0.05) / up;
	spot = eye.xz + way_.xz * far;
	vec2 off = spot - rings_.xy;
	float r = length(off) + 0.01;
	float swing = rings_.z * sin(r * 3.1 - wave_time * 4.2) * exp(-r * 0.16);
	far = min(far, 700.0) * 0.985;
	return normalize(way_ + vec3(off.x / r, 0.0, off.y / r) * swing * 0.03);
}

// How much of it there is: only where the water lies still, and less where it's darker.
float calm_shows(vec2 spot, vec3 eye, float high_) {
	vec3 to_eye = normalize(eye - vec3(spot.x, high_, spot.y));
	return smoothstep(0.55, 0.95, calm_at(spot)) * (1.0 - smoothstep(0.12, 0.55, calm_dark(spot, to_eye)));
}
