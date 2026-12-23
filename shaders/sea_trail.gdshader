shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// The clean, shining stripe a snail leaves on the glass. UV.x is the angle round its
// path, UV.y across it. The sums are the snail's in sea_farm.gdshader.
global uniform float wave_time;
instance uniform vec4 sea = vec4(0.0);

void fragment() {
	float beat = wave_time * 0.11 + sea.z;
	float a = (floor(beat) + smoothstep(0.1, 0.95, fract(beat))) * 0.42;
	float behind = mod(a - UV.x * 6.283185, 6.283185);
	float edge = 1.0 - abs(UV.y * 2.0 - 1.0);
	float shine = 0.6 + 0.4 * sin(UV.x * 90.0 + wave_time * 0.9);
	ALBEDO = vec3(0.86, 1.0, 0.97);
	ALPHA = smoothstep(5.4, 0.2, behind) * smoothstep(0.0, 0.5, edge) * shine * 0.34 * step(0.05, behind);
}
