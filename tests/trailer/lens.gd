extends CanvasLayer
## Water on the glass of the camera: a wash that comes over it and runs off, and drops that stay,
## bend what's behind them, and slide down.

const CODE := """
shader_type canvas_item;
uniform sampler2D seen : hint_screen_texture, filter_linear, repeat_disable;
uniform float wash = 0.0;         // 0 to 1: comes up over the glass, 1 to 2: runs off it
uniform float drops = 0.0;        // how many stay
uniform float age = 0.0;
uniform float wide = 1.7778;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
// One layer of drops: where the light bends, and how deep inside a drop we are.
vec3 layer(vec2 p, float cells, float seed, float many) {
	vec2 g = p * cells;
	vec2 c = floor(g);
	vec3 best = vec3(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 q = c + vec2(float(x), float(y));
		float r = hash(q + seed);
		if (r > many) continue;
		float size = mix(0.07, 0.24, hash(q + seed + 7.0) * hash(q + seed + 9.0) + 0.1);
		float slides = smoothstep(0.05, 0.12, size);
		vec2 at = q + 0.5 + 0.55 * (vec2(hash(q + seed + 1.0), hash(q + seed + 2.0)) - 0.5);
		at.y += slides * (age * 0.9 + age * age * mix(5.0, 13.0, hash(q + seed + 3.0)));
		vec2 d = g - at;
		d.y *= d.y < 0.0 ? 1.0 / (1.0 + slides * age * 9.0) : 1.0;       // the faster it runs, the longer its tail
		d += 0.05 * vec2(sin(d.y * 9.0 + r * 30.0), 0.0);
		float in_ = 1.0 - length(d) / size;
		if (in_ > best.z) best = vec3(d / size, in_);
	}
	return best;
}
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 p = vec2(uv.x * wide, uv.y);
	vec2 bend = vec2(0.0);
	float rim = 0.0;
	float shine = 0.0;
	if (drops > 0.0) {
		vec3 a = layer(p, 3.6, 3.0, drops * 0.34);
		vec3 b = layer(p, 8.0, 41.0, drops * 0.26);
		vec3 o = a.z > 0.0 ? a : b;
		if (o.z > 0.0) {
			bend = -o.xy * (a.z > 0.0 ? 0.105 : 0.055) * smoothstep(0.0, 0.25, o.z);
			rim = smoothstep(0.30, 0.0, o.z) * smoothstep(0.0, 0.06, o.z) * 0.10;
			shine = smoothstep(0.26, 0.10, length(o.xy - vec2(-0.30, -0.36))) * 0.8;
		}
	}
	float sheet = 0.0;
	float froth = 0.0;
	if (wash > 0.0 && wash < 2.0) {
		float edge = wash < 1.0 ? noise(vec2(p.x * 3.2 + 5.0, 1.0 + wash)) * 0.32 + noise(vec2(p.x * 9.0, 7.0 + wash * 2.0)) * 0.10 : noise(vec2(p.x * 1.7 + 5.0, 3.0)) * 0.42;
		// up from below, then off again downwards
		float line = wash < 1.0 ? 1.25 - wash * 1.75 + edge : (wash - 1.0) * 1.75 - 0.42 + edge;
		float soft = wash < 1.0 ? 0.015 : 0.05;
		sheet = smoothstep(-soft, soft, uv.y - line);
		float near = uv.y - line;
		vec2 flow = vec2(noise(vec2(p.x * 6.0, uv.y * 2.5 - age * 5.0)), noise(vec2(p.x * 5.0 + 9.0, uv.y * 2.0 - age * 4.0))) - 0.5;
		bend = mix(bend, flow * 0.16 + vec2(0.0, 0.05), sheet);
		rim *= 1.0 - sheet;
		shine *= 1.0 - sheet;
		// lace: bubbles between bubbles, drawn out by the way it runs
		float lace = noise(vec2(p.x * 26.0, uv.y * 11.0 - age * 9.0)) * 0.6 + noise(vec2(p.x * 11.0 + 3.0, uv.y * 5.0 - age * 7.0)) * 0.4;
		float thin = wash < 1.0 ? 1.0 : 0.25;                 // running off it is clear water with a bright rim
		froth = sheet * thin * max(smoothstep(0.10, 0.0, near + 0.05 * lace) * 0.95, smoothstep(0.58, 0.80, lace) * 0.55 + smoothstep(0.35, 0.0, near) * smoothstep(0.42, 0.62, lace) * 0.6);
	}
	vec3 c = textureLod(seen, clamp(uv + bend, vec2(0.002), vec2(0.998)), 0.0).rgb;
	c = mix(c, c * vec3(0.72, 0.98, 1.0) + vec3(0.03, 0.12, 0.13), sheet * 0.75);
	c = mix(c, vec3(0.93, 0.985, 0.98), froth);
	c *= 1.0 - rim;
	c = mix(c, vec3(1.0), shine * 0.85);
	COLOR = vec4(c, 1.0);
}
"""

var _pane := ColorRect.new()
var _look := ShaderMaterial.new()
var _since := -1.0
var _rush := 0.0
var _many := 0.0


func _init() -> void:
	layer = 40
	var shader := Shader.new()
	shader.code = CODE
	_look.shader = shader
	_pane.material = _look
	_pane.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pane)
	hide()


## Drops hit the glass. With `rush` seconds a whole wave goes over it first.
func splash(many := 0.6, rush := 0.0) -> void:
	_since = 0.0
	_many = many
	_rush = rush


func _process(delta: float) -> void:
	visible = _since >= 0.0
	if not visible:
		return
	_since += delta
	var size := get_viewport().get_visible_rect().size
	_look.set_shader_parameter("wide", size.x / size.y)
	_look.set_shader_parameter("age", _since)
	_look.set_shader_parameter("wash", 0.0 if _rush <= 0.0 else clampf(_since / _rush, 0.0, 1.0) if _since < _rush else 1.0 + minf((_since - _rush) / 0.30, 1.0))
	_look.set_shader_parameter("drops", _many * (1.0 - smoothstep(0.16, 0.62, _since - _rush)))
	if _since > 2.4:
		_since = -1.0
