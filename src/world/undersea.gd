class_name Undersea
extends Node3D
## The water itself, from inside. Its colour comes from how deep things are and the time of day:
## bright and warm under the waves, then blue-green, deep blue and ink. Mood asks for the haze;
## this node lays the veil over the picture that knows which way you look (sea_veil.gdshader),
## and keeps the specks round the camera.

const DEPTHS: Array[float] = [0.0, 3.0, 8.0, 15.0, 25.0, 40.0, 65.0, 110.0]      # the same as in sea_veil.gdshader
const DAY: Array[Color] = [Color("84e6cc"), Color("45cdc2"), Color("22a9b6"), Color("1582a3"), Color("105c8b"), Color("0b3c6e"), Color("07264e"), Color("04142f")]
const NIGHT: Array[Color] = [Color("4d78bd"), Color("2b4f95"), Color("193470"), Color("0f2250"), Color("0a173b"), Color("07102b"), Color("050b20"), Color("030716")]
const DUSK := Color("f0a07c")
const SPECKS := 520
const AFTER := 2                      # render priority of bubbles, steam and lights that float in front of the veil
const THIN := 0.12                    # of the haze is the engine's own, for what the veil doesn't reach: glass, bubbles
const HAZE := 0.55                    # the engine's own haze is this much darker than the darkest water in view

static var thickness := 0.055             # how fast the water closes
static var ahead := Color("1a86a2")      # what the water looks like straight on, for windows that paint it
static var _here: Undersea
static var _cared: Array[ShaderMaterial] = []

var world: World
var _specks := MultiMeshInstance3D.new()
var _look := ShaderMaterial.new()
var _veil := MeshInstance3D.new()
var _paint := ShaderMaterial.new()
var _ramp: Array[Color] = []
var _told := Vector2(-9, -9)
var _on := false
var _was := Vector3.ZERO
var _stir := 0.0


## The water at each of DEPTHS. The evening gets in from the top.
static func ramp(day: float, dusk: float) -> Array[Color]:
	var out: Array[Color] = []
	for i in DEPTHS.size():
		out.append(NIGHT[i].lerp(DAY[i], day).lerp(DUSK, dusk * 0.62 * exp(-DEPTHS[i] * 0.11)))
	return out


static func at_depth(depth: float, colours_: Array[Color]) -> Color:
	var c := colours_[0]
	for i in DEPTHS.size() - 1:
		c = c.lerp(colours_[i + 1], smoothstep(DEPTHS[i], DEPTHS[i + 1], depth))
	return c


## Overhead, ahead and below for somebody this deep, day from 0 to 1.
static func colours(depth: float, day: float, dusk: float) -> Array[Color]:
	var all := ramp(day, dusk)
	return [at_depth(depth * 0.25, all), at_depth(depth + 6.0, all), at_depth(depth + 22.0, all)]


## Paint that leaves out the finer light on the light picture settings (its `simple`).
static func care(mat: ShaderMaterial) -> ShaderMaterial:
	if not mat in _cared:
		_cared.append(mat)
	mat.set_shader_parameter("simple", float(Settings.now.distance) < 1.0)
	return mat


func _settings_changed(key: String) -> void:
	if key == "distance":
		for mat in _cared:
			care(mat)


## Haze for a camera this deep.
static func dress(env: Environment, depth: float, day: float, dusk: float) -> void:
	var c := colours(depth, day, dusk)
	ahead = c[1]
	var veiled := is_instance_valid(_here)
	env.fog_light_color = (c[2] * HAZE if veiled else c[1])
	env.fog_light_color.a = 1.0
	# Clear close by, closed at thirty metres or so, a bit sooner in the deep. The veil does that;
	# without one the engine's haze has to, and that begins right in front of you.
	thickness = lerpf(0.052, 0.074, smoothstep(0.0, 45.0, depth))
	env.fog_density = thickness * (THIN if veiled else 0.45)
	env.fog_sky_affect = 1.0
	if veiled:
		_here._put_on(day, dusk)


## Back in the air.
static func leave() -> void:
	if is_instance_valid(_here):
		_here._take_off()


func _enter_tree() -> void:
	_here = self


func _exit_tree() -> void:
	_take_off()
	if _here == self:
		_here = null


func _ready() -> void:
	Settings.changed.connect(_settings_changed)
	care(world.terrain.mat)
	care(KelpLooks.material())
	care(Reef.stone_look())
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = quad
	many.instance_count = SPECKS
	for i in SPECKS:
		many.set_instance_transform(i, Transform3D.IDENTITY)
	_look.shader = preload("res://shaders/sea_specks.gdshader")
	_look.render_priority = AFTER
	_specks.multimesh = many
	_specks.material_override = _look
	# The shader keeps them round the camera, wherever the mesh itself is.
	_specks.custom_aabb = AABB(Vector3.ONE * -9.0, Vector3.ONE * 18.0)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2, 2)
	_veil.mesh = sheet
	_paint.shader = preload("res://shaders/sea_veil.gdshader")
	_paint.render_priority = AFTER - 1     # over the underside of the waves
	_veil.material_override = _paint
	_veil.custom_aabb = AABB(Vector3.ONE * -9.0, Vector3.ONE * 18.0)
	_veil.layers = HookView.NOT_OURS       # the hook glass has a haze of its own
	for node: GeometryInstance3D in [_specks, _veil]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		node.visible = false
		add_child(node)


func _put_on(day: float, dusk: float) -> void:
	if not _on:
		_on = true
		_veil.visible = true
	if absf(_told.x - day) > 0.003 or absf(_told.y - dusk) > 0.003:
		_told = Vector2(day, dusk)
		_ramp = ramp(day, dusk)
		var flat := PackedVector3Array()
		for c in _ramp:
			var on := c.srgb_to_linear()
			flat.append(Vector3(on.r, on.g, on.b))
		_paint.set_shader_parameter("ramp", flat)


func _take_off() -> void:
	if _on:
		_on = false
		_veil.visible = false


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		_specks.visible = false
		return
	var at := cam.global_position
	var day := smoothstep(-0.12, 0.28, Clock.sun())
	if _on:
		_veil.global_position = at
		var env := world.mood.env
		var haze := env.fog_light_color.srgb_to_linear()
		var sun := world.mood.sun.global_basis.z
		var tone := world.mood.sun.light_color.srgb_to_linear()
		_paint.set_shader_parameter("base", Vector3(haze.r, haze.g, haze.b))
		_paint.set_shader_parameter("thin", env.fog_density)
		_paint.set_shader_parameter("thick", minf(env.fog_density / THIN, thickness))
		_paint.set_shader_parameter("much", 1.0 - clampf(world._cover * 1.2, 0.0, 1.0))
		_paint.set_shader_parameter("to_sun", sun)
		_paint.set_shader_parameter("sun_paint", Vector3(tone.r, tone.g, tone.b))
		_paint.set_shader_parameter("beams", (0.075 * smoothstep(0.03, 0.5, Clock.sun())) if Settings.now.haze and at.y > -45.0 else 0.0)
	_specks.visible = at.y < -0.2 and world.base.is_wet(at)
	if not _specks.visible:
		_was = at
		return
	var speed := at.distance_to(_was) / maxf(delta, 0.001)
	_was = at
	_stir = lerpf(_stir, clampf(speed * 0.22, 0.0, 1.0), 1.0 - exp(-2.0 * delta))
	_specks.global_position = at
	_specks.multimesh.visible_instance_count = ceili(SPECKS * clampf(float(Settings.now.plants), 0.35, 1.0))
	var light := exp(at.y * 0.05) * lerpf(0.16, 1.0, day)
	_look.set_shader_parameter("tone", at_depth(-at.y * 0.5, ramp(day, 0.0)).lightened(0.25))
	_look.set_shader_parameter("much", lerpf(0.20, 0.55, light))
	_look.set_shader_parameter("night", 1.0 - smoothstep(0.10, 0.42, light))
	_look.set_shader_parameter("stir", _stir)
