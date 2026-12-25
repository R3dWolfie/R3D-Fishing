shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The walls of the hall: old smooth layers, damp, and over them the light that comes off the water.
#include "nest_light.gdshaderinc"
uniform vec3 day = vec3(0.0);          // the light at the mouth of the way in
varying vec3 w;
varying vec3 wn;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (flip < 0.0) {
		// The same hall upside down, trembling a little.
		vec3 p = w;
		p.y = 0.84 - p.y;
		p.xz += vec2(sin(p.y * 0.40 + wave_time * 0.7), sin(p.y * 0.33 + wave_time * 0.55)) * 0.016 * clamp(-p.y, 0.0, 70.0);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	}
}

float height_(vec3 p, float far) {
	float h = n3(p * 0.21) * 2.2;
	h += n3(p * vec3(0.50, 0.85, 0.50)) * 1.1;
	if (far < 150.0) { h += n3(p * 2.1) * 0.24 * (1.0 - smoothstep(60.0, 150.0, far)); }
	if (far < 36.0) { h += n3(p * 7.0) * 0.06 * (1.0 - smoothstep(12.0, 36.0, far)); }
	return h;
}

void fragment() {
	float far = length(VERTEX);
	// What's below the water one doesn't see from above: there it mirrors.
	float out_there = outside(w);
	if (w.y < -0.4 && CAMERA_POSITION_WORLD.y > 0.4 && out_there < -56.0) { discard; }
	if (flip < 0.0 && (out_there > -40.0 || w.y < -0.4)) { discard; }
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	eye.y *= flip;
	vec3 n = normalize(wn);
	if (dot(n, eye) > 0.0) { n = -n; }
	float e = mix(0.10, 0.9, smoothstep(10.0, 160.0, far));
	float h = height_(w, far);
	vec3 g = vec3(height_(w + vec3(e, 0, 0), far) - h, height_(w + vec3(0, e, 0), far) - h, height_(w + vec3(0, 0, e), far) - h) / e;
	vec3 smooth_ = n;
	n = normalize(n - 0.42 * (g - n * dot(g, n)));
	// Layers of warm stone, darker in the hollows.
	float layer = w.y * 0.16 + n3(w * 0.045) * 3.0;
	vec3 stone = mix(vec3(0.44, 0.265, 0.20), vec3(0.30, 0.175, 0.165), smoothstep(0.35, 0.65, fract(layer)));
	stone = mix(stone, vec3(0.50, 0.34, 0.24), 0.55 * smoothstep(0.55, 0.75, n3(w * 0.13 + 7.0)));
	stone *= 0.62 + 0.42 * smoothstep(0.7, 2.6, h);
	float damp = smoothstep(9.0, 0.5, w.y) ;
	stone *= mix(1.0, 0.50, damp);
	vec3 c = stone * nest_light(w, n, mix(0.42, 0.10, smoothstep(3.0, 14.0, w.y))) * 1.15;
	// Daylight gets a little way in, along the floor and the walls that look out.
	c += stone * day * exp(min(out_there, 0.0) / 24.0) * (0.55 + 0.45 * dot(n.xz, outwards.xy) + 0.15 * n.y);
	// Off the water, up onto the walls and the ceiling: small close to it, wide and slow high up.
	float up = clamp(-n.y * 0.6 + 0.45, 0.0, 1.0);
	float size = mix(0.22, 0.075, smoothstep(4.0, 90.0, w.y));
	vec2 on = abs(smooth_.y) > 0.6 ? w.xz : abs(smooth_.x) > abs(smooth_.z) ? w.zy : w.xy;
	float net = water_net(on * size, wave_time * 0.8);
	float reach = hers(vec3(w.x, min(w.y, 10.0), w.z), vec3(0, 1, 0), 1.0) * 0.9 + hers(w, n, 0.6);
	c += vec3(1.0, 0.46, 0.15) * net * up * reach * mix(0.20, 0.13, smoothstep(10.0, 110.0, w.y));
	// Damp stone gleams.
	float shine = pow(1.0 - clamp(abs(dot(n, eye)), 0.0, 1.0), 4.0);
	c += vec3(0.9, 0.42, 0.18) * shine * reach * (0.04 + 0.16 * damp);
	// The air in there is thick and warm: far walls sink into violet.
	float air = 1.0 - exp(-far * 0.0030);
	c = mix(c, AIR + vec3(0.30, 0.105, 0.045) * hers(w, n, 1.0) * 0.55, air * 0.62);
	ALBEDO = c;
	FOG = outside_air(w, CAMERA_POSITION_WORLD);
}
