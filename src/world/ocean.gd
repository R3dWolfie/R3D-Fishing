class_name Ocean
extends Node3D
## The water surface. The shader and height() use the same waves and the same clock.

const FAR := 4200.0             # from up in a balloon you see a long way, until the haze has it all

static var clock := 0.0
static var level := Vector4(0, 0, 0, 1)       # x: how far it has sunk, w: how rough it is. See shaders/sea_level.gdshaderinc

var mat: ShaderMaterial
var mood: Mood                                # for the light on it
var rain := 0.0                               # on the water round us
var _sheet: MeshInstance3D
var _near := []                               # half of its smallest squares, how wide they are, how far it goes
var _wide := false
var _rows := 30


## The long waves of the open sea: which way each runs, and two pi over its length. Longest first.
## The same as SEA_ROWS in shaders/sea_level.gdshaderinc.
const ROWS := [Vector3(0.819, -0.574, 0.101), Vector3(0.518, -0.855, 0.146), Vector3(0.985, -0.174, 0.203), Vector3(0.707, -0.707, 0.273), Vector3(0.259, -0.966, 0.370), Vector3(0.996, 0.087, 0.503), Vector3(0.643, -0.766, 0.698), Vector3(0.906, -0.423, 0.967)]
const TALL := [0.74, 0.68, 0.59, 0.46, 0.315, 0.195, 0.110, 0.050]           # metres, in a storm
const WAKES := [0.40, 0.30, 0.20, 0.10, 0.0, 0.0, 0.0, 0.0]                  # the long ones only come when it has blown harder than this

static var lively := 0.0                      # how much the sea moves: the wind, and more in a storm
static var _high := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])             # how high each is just now
static var _where := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])            # and where in its swing
static var _sharp := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])
static var _some := false


## Surface height at a spot. Keep in step with sea_high() in shaders/sea_level.gdshaderinc.
static func height(x: float, z: float) -> float:
	var sum := level.w * CalmPatch.rough(x, z) * (0.16 * sin(x * 0.23 + clock * 0.9)
		+ 0.12 * sin(z * 0.31 - clock * 1.1 + x * 0.1)
		+ 0.06 * sin((x + z) * 0.6 + clock * 1.7)) + level.x
	if _some:
		sum += roll(x, z)
	if GreatSea.on:
		sum += GreatSea.height(x, z)
	return GreatNest.water(x, z, sum) if GreatNest.open else sum          # still in there


## Only the long waves: nothing at home, and up to more than a metre far out in a storm.
static func roll(x: float, z: float) -> float:
	var quiet := SeaBed.quiet_at(x, z) * CalmPatch.rough(x, z)
	if GreatNest.open:
		quiet *= 1.0 - GreatNest.within(x, z)
	if quiet <= 0.004:
		return 0.0
	var sum := 0.0
	for i in 8:
		var row: Vector3 = ROWS[i]
		var c := cos((x * row.x + z * row.y) * row.z - _where[i])
		sum += _high[i] * (c + _sharp[i] * (2.0 * c * c - 1.0))
	return sum * quiet


## Where a boat lies: on the water, or on the sand when the sea is out (src/surprises/tide_day.gd).
static func rides(x: float, z: float) -> float:
	var at := height(x, z)
	if level.x > -0.5 or SeaBed.ground == null or SeaBed.ground.get_ref() == null:
		return at
	return maxf(at, (SeaBed.ground.get_ref() as Terrain).height(x, z) + 0.05)


## How far it is to something in the water. When the sea is out it's that much further down from a pier
## or a deck, and a net on a longer pole doesn't mind.
static func reach(from: Vector3, at: Vector3) -> float:
	var gap := at - from
	if level.x < -0.5 and gap.y < 0.0:
		gap.y = minf(gap.y - level.x, 0.0)
	return gap.length()


## Between two steep waves a swimmer hangs in the air for a moment, and is still swimming.
static func leeway(at: Vector3) -> float:
	return 0.45 * lively * SeaBed.quiet_at(at.x, at.z) if _some else 0.0


static var _lifted := 0.0
static var _lifted_when := -100

## Whoever swims goes up and down with the long waves, less and less further down.
static func carry(p: Player) -> void:
	if not p.local or not _some:
		return
	var now := Engine.get_physics_frames()
	var high := roll(p.global_position.x, p.global_position.z)
	if now - _lifted_when < 9 and absf(high - _lifted) < 1.0:
		p.move_and_collide(Vector3.UP * (high - _lifted) * exp(-maxf(p.depth, 0.0) * 0.10))
	_lifted = high
	_lifted_when = now


## How steep the water is there: how much higher it stands a metre further along x and along z.
static func slope(x: float, z: float, reach := 0.6) -> Vector2:
	return Vector2(height(x + reach, z) - height(x - reach, z), height(x, z + reach) - height(x, z - reach)) / (reach * 2.0)


## The sea of this moment, from the shared clock and the weather everybody has: calm in the
## morning and at night, lively by day, and big in a storm.
static func stir(now: float) -> void:
	clock = now
	var blows := clampf((Wind.weather(now, Clock.DAY).z - 0.22) / 0.80, 0.0, 1.0)
	lively = clampf(0.10 + 0.52 * blows + 0.55 * Weather.intensity(now), 0.0, 1.0) * (1.0 - Great.calm)
	_some = lively > 0.02
	for i in 8:
		var row: Vector3 = ROWS[i]
		_high[i] = float(TALL[i]) * pow(lively, 1.25) * smoothstep(float(WAKES[i]) - 0.12, float(WAKES[i]) + 0.35, lively)
		_where[i] = fposmod(now * sqrt(9.8 * row.z), TAU)
		_sharp[i] = minf(1.5 * row.z * _high[i], 0.24)


static var _brought := {}

## Another swimmer: what comes over the line is a moment old, but the sea is the same here.
static func bring(p: Player) -> void:
	if not _some or not p.swimming:
		_brought.erase(p.id)
		return
	var high := roll(p.global_position.x, p.global_position.z)
	var by: float = high - float(_brought.get(p.id, high))
	_brought[p.id] = high
	if by != 0.0 and absf(by) < 1.0:
		by *= exp(-maxf(height(p.global_position.x, p.global_position.z) - p.global_position.y - Player.EYE, 0.0) * 0.10)
		p.global_position.y += by
		p.net_position.y += by


func _ready() -> void:
	SeaBed.ground = weakref(get_parent().get_node_or_null("Terrain"))
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/water.gdshader")
	_sheet = MeshInstance3D.new()
	_sheet.material_override = mat
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.extra_cull_margin = 60.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_sheet)
	if DisplayServer.get_name() != "headless":
		_lay()
		var ripples := SeaRipples.new()
		ripples.ocean = self
		add_child(ripples)


## Small squares round the camera, wider ones further out. Finer ones for that one night.
func widen(on: bool, rows := 30) -> void:
	_wide = on
	_rows = rows
	_lay()


func _lay() -> void:
	var low := float(Settings.now.distance) < 0.9 or _rows < 20
	var size := ([64.0, 2.0] if low else [64.0, 1.0]) if _wide else ([48.0, 2.0] if low else [32.0, 1.0])
	if size == _near:
		return
	_near = size
	mat.set_shader_parameter("squares", Vector2(size[1], size[0]))
	mat.set_shader_parameter("plain", low)
	_sheet.mesh = SeaSheet.make(size[0], size[1], FAR)


func _process(delta: float) -> void:
	stir(Clock.now if Net.active else clock + delta)      # shared time, so everyone sees the same waves
	# The sheet follows the camera in whole steps of its squares, so the waves don't slide.
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		position = Vector3(snappedf(cam.global_position.x, 8.0), 0, snappedf(cam.global_position.z, 8.0))
	if DisplayServer.get_name() != "headless":
		_lay()                                 # somebody may have changed the picture settings
	SeaBed.settle(get_parent() as World, delta)
	tell()
	light()


## Hands the sea of this moment to the shaders.
func tell() -> void:
	RenderingServer.global_shader_parameter_set("wave_time", clock)
	RenderingServer.global_shader_parameter_set("sea_waves", Projection(
		Vector4(_high[0], _where[0], _high[1], _where[1]), Vector4(_high[2], _where[2], _high[3], _where[3]),
		Vector4(_high[4], _where[4], _high[5], _where[5]), Vector4(_high[6], _where[6], _high[7], _where[7])))


## How much it's day for the water. Behind the clouds of a storm the sun is weak, but it isn't night.
static func daytime(of: Mood) -> float:
	return smoothstep(0.16, 0.6, of.sun.light_energy / of.veiled)


## What the water mirrors.
func light() -> void:
	if mood == null:
		mood = get_parent().get_node_or_null("Mood") as Mood
		if mood == null:
			return
	var to := mood.sun.global_basis.z
	var sky := mood.env.sky.sky_material as ProceduralSkyMaterial
	var c := mood.sun.light_color.srgb_to_linear()
	var day := daytime(mood)
	var top := sky.sky_top_color.srgb_to_linear()
	var low := sky.sky_horizon_color.srgb_to_linear()
	RenderingServer.global_shader_parameter_set("sea_sky", Projection(
		Vector4(to.x, to.y, to.z, mood.sun.light_energy), Vector4(c.r, c.g, c.b, 1.0 - day),
		Vector4(top.r, top.g, top.b, 0), Vector4(low.r, low.g, low.b, 0)))
