class_name SeasonSky
extends Node3D
## What the seasons look like: shader colours, the sea, the sun's height, fog banks,
## northern lights, drifting leaves and breath on cold mornings. Everything comes
## from the shared clock; only the bits near this player's camera are made here.

const TICK := 0.25
const DRIFT_COUNT := 160
const PUFFS := 14
const PUFF_EVERY := 2.8

## Last values given to the shaders, for tests and the dedicated server.
static var weights := Vector4(1, 0, 0, 0)
static var snow := 0.0
static var fog := 0.0
static var lights := 0.0
static var look: Array[Color] = Seasons.sky(weights)
static var haze := 0.0

var world: World
var _left := 0.0
var _aurora: MeshInstance3D
var _aurora_mat: ShaderMaterial
var _drift: MultiMeshInstance3D
var _drift_mat: ShaderMaterial
var _puffs: Array[MeshInstance3D] = []
var _next_puff := 0
var _breath_left := {}
var _breath_check := 0.0
var _open_air := true


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_aurora = MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = 560.0
	dome.height = 1120.0
	dome.radial_segments = 64
	dome.rings = 24
	_aurora.mesh = dome
	_aurora_mat = ShaderMaterial.new()
	_aurora_mat.shader = preload("res://shaders/aurora.gdshader")
	_aurora.material_override = _aurora_mat
	_aurora.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aurora.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_aurora.hide()
	add_child(_aurora)
	_drift = MultiMeshInstance3D.new()
	_drift_mat = ShaderMaterial.new()
	_drift_mat.shader = preload("res://shaders/season_drift.gdshader")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = DRIFT_COUNT
	for i in DRIFT_COUNT:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	_drift.multimesh = mm
	_drift.custom_aabb = AABB(Vector3(-22, -8, -22), Vector3(44, 22, 44))
	_drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drift.material_override = _drift_mat
	_drift.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_drift.hide()
	add_child(_drift)
	var puff_mat := ShaderMaterial.new()
	puff_mat.shader = preload("res://shaders/season_breath.gdshader")
	var kit := Soft.new()
	kit.ball(Vector3.ZERO, Vector3(0.07, 0.06, 0.07), Color("f4f8ff"), Basis.IDENTITY, 8)
	kit.ball(Vector3(0.05, 0.03, -0.03), Vector3(0.05, 0.045, 0.05), Color("f4f8ff"), Basis.IDENTITY, 7)
	var mesh := kit.commit()
	for i in PUFFS:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = puff_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_instance_shader_parameter("born", -100.0)
		mi.hide()
		add_child(mi)
		_puffs.append(mi)


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_left = TICK
		_tick()
	if _aurora == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	var dry := world.mood.depth <= 0.0
	_aurora.visible = lights > 0.005 and dry
	if _aurora.visible:
		_aurora.position = at
		_aurora_mat.set_shader_parameter("strength", lights)
	_leaves(at, dry)
	_breath(delta, at)


## Colours and light from the clock, a few times a second.
func _tick() -> void:
	var now := Clock.now
	weights = Seasons.blend(now)
	var rain := Rules.much("rain")
	snow = Seasons.snow_cover(now) if rain > 0.5 else 0.32 * weights.w
	fog = Seasons.fog_bank(now, rain) if Net.active else 0.0
	lights = Seasons.aurora(now) if Net.active else 0.0
	RenderingServer.global_shader_parameter_set("season", weights)
	RenderingServer.global_shader_parameter_set("season_snow", snow)
	var sea := Seasons.sea(weights)
	if world.ocean.mat != null:
		world.ocean.mat.set_shader_parameter("shallow", sea[0])
		world.ocean.mat.set_shader_parameter("deep", sea[1])
	world.mood.season_arc = Seasons.sun_arc(weights)
	world.mood.season_tint = Seasons.light_tint(weights)
	world.mood.fog_bank = fog
	look = Seasons.sky(weights)
	haze = Seasons.haze(weights, now)


## Mood calls this every frame in open air: the season's sky, haze and shade on
## top of the time of day, from the colours of the last tick.
static func dress(env: Environment, sky: ProceduralSkyMaterial, day: float, dusk: float, rain: float) -> void:
	var clear := day * (1.0 - dusk * 0.8) * (1.0 - rain * 0.7)
	sky.sky_top_color = sky.sky_top_color.lerp(look[0], look[0].a * clear)
	sky.sky_horizon_color = sky.sky_horizon_color.lerp(look[1], look[1].a * clear)
	sky.ground_horizon_color = sky.sky_horizon_color
	env.fog_light_color = env.fog_light_color.lerp(look[2], look[2].a * day)
	env.fog_density = maxf(env.fog_density + haze * 0.0014 * day, 0.0006)
	env.ambient_light_color = env.ambient_light_color.lerp(look[3], look[3].a * day)


## Autumn leaves, and petals in spring. Only near the camera, moved by the shader.
func _leaves(at: Vector3, dry: bool) -> void:
	var amount := 1.0 if Seasons.festival_now() == Seasons.SPRING else weights.z * 0.45 + weights.x * 0.12
	var petals := weights.x > 0.5
	if _left == TICK:          # a new tick: is the camera out under the sky
		_open_air = world.cover_at(at) < 0.4 and world.weather.exposed(at)       # no leaves under a roof or an awning
	_drift.visible = dry and amount > 0.01 and Settings.now.wildlife and _open_air
	if not _drift.visible:
		return
	var center := Vector3(at.x, snappedf(at.y, 4.0), at.z)
	_drift.position = center
	_drift_mat.set_shader_parameter("drift_center", center)
	_drift_mat.set_shader_parameter("drift_time", world.wind.now)
	_drift_mat.set_shader_parameter("amount", amount)
	_drift_mat.set_shader_parameter("petals", petals)


## Little clouds of breath in front of faces on cold mornings and nights.
func _breath(delta: float, at: Vector3) -> void:
	_breath_check -= delta
	if _breath_check > 0.0:
		return
	_breath_check = 0.2
	var cold := Seasons.breath(weights)
	if cold < 0.3:
		return
	var time: float = world.wind._steps_time
	for p: Player in world.players.values():
		if p.under or p.asleep or not p.visible or p.global_position.distance_squared_to(at) > 400.0:
			continue
		var left: float = _breath_left.get(p.id, randf() * PUFF_EVERY) - 0.2
		_breath_left[p.id] = left
		if left > 0.0:
			continue
		_breath_left[p.id] = PUFF_EVERY * randf_range(0.85, 1.2) / clampf(cold, 0.5, 1.0)
		var puff := _puffs[_next_puff]
		_next_puff = (_next_puff + 1) % _puffs.size()
		var forward := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
		# Our own is a bit further off: right in front of our eyes it was a big glass ball.
		puff.position = p.eye() + forward * (0.62 if p == world.me else 0.32) - Vector3(0, 0.26 if p == world.me else 0.12, 0)
		puff.set_instance_shader_parameter("born", time)
		puff.show()
