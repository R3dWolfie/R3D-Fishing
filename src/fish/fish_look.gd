class_name FishLook
## The paint every fish wears. Close by, its fins are drawn a second time over it and let the
## water show through; far away, and on the light picture settings, one pass is enough.

const NEAR := 11.5
const NEAR_LIGHT := 4.5            # on the light picture settings

static var _near: ShaderMaterial
static var _far: ShaderMaterial


## For fish you can walk up to: in a tank, on a wall, as a pet. `glow` is how strongly their
## lights shine.
static func skin(glow := 3.0, dry := false, wild_ := false) -> ShaderMaterial:
	var body := ShaderMaterial.new()
	body.shader = preload("res://shaders/fish.gdshader")
	body.set_shader_parameter("glow_strength", glow)
	body.set_shader_parameter("dry_light", 1.0 if dry else 0.0)
	body.set_shader_parameter("thin_fins", true)
	var fins := ShaderMaterial.new()
	fins.shader = preload("res://shaders/fish_fins.gdshader")
	fins.set_shader_parameter("glow_strength", glow)
	fins.set_shader_parameter("dry_light", 1.0 if dry else 0.0)
	# A wild one's are only see-through when you're in the water with it: over the haze behind them.
	# In a tank they come before the glass and the sea, which lie in front of them.
	fins.render_priority = Undersea.AFTER if wild_ else -1
	body.next_pass = fins
	return body


## One for all wild fish: `close` with thin fins.
static func wild(close: bool) -> ShaderMaterial:
	if _near == null:
		_near = skin(3.0, false, true)
		_far = ShaderMaterial.new()
		_far.shader = _near.shader
	return _near if close and float(Settings.now.distance) >= 1.0 else _far
