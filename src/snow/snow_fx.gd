class_name SnowFx
extends Node3D
## What snow does where it's thrown, rolled and slid on: crumbs in the air, tracks and paw prints on
## the ground, a white dab on somebody's fur for a while, and a few on your own eyelashes. Only for
## the eye, so each computer makes its own.

const CRUMBS := 360
const TRACKS := 900
const DAB_LASTS := 45.0
const DABS_MOST := 4
const PRINT_EVERY := 0.42            # metres between two paw prints
const PRINT_NEAR := 34.0

var snow: Snow
var _crumbs := MultiMeshInstance3D.new()
var _crumb_next := 0
var _tracks := MultiMeshInstance3D.new()
var _track_next := 0
var _dabs := {}                      # critter -> [[node, until]]
var _eyes: Array = []                # [node, since, where, which way] on our own view
var _feet := {}                      # peer -> [where the last print is, which foot]


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		add_child(_crumbs)               # empty, so they go when we go
		add_child(_tracks)
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = SnowLooks.crumb()
	many.instance_count = CRUMBS
	for i in CRUMBS:
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, -50, 0)))
		many.set_instance_custom_data(i, Color(0, 0, 0, -100.0))
	_crumbs.multimesh = many
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/snow_puff.gdshader")
	_crumbs.material_override = paint
	var quad := PlaneMesh.new()
	quad.size = Vector2(1, 1)
	var lines := MultiMesh.new()
	lines.transform_format = MultiMesh.TRANSFORM_3D
	lines.use_custom_data = true
	lines.mesh = quad
	lines.instance_count = TRACKS
	for i in TRACKS:
		lines.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, -50, 0)))
		lines.set_instance_custom_data(i, Color(-1000.0, 0, 0, 0))
	_tracks.multimesh = lines
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://shaders/snow_track.gdshader")
	_tracks.material_override = ground
	for node: MultiMeshInstance3D in [_crumbs, _tracks]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-4000, -200, -4000), Vector3(8000, 600, 8000))
		add_child(node)


func clear() -> void:
	for critter: Variant in _dabs.keys():
		for row: Array in _dabs[critter]:
			if is_instance_valid(row[0]):
				row[0].queue_free()
	_dabs.clear()
	for row: Array in _eyes:
		if is_instance_valid(row[0]):
			row[0].queue_free()
	_eyes.clear()
	_feet.clear()


func _clock() -> float:
	return snow.world.wind.air.w


## `n` crumbs from here, most of them along `way`.
func puff(at: Vector3, n: int, way := Vector3.UP, wide := 1.6, size := 0.040) -> void:
	if _crumbs.multimesh == null:
		return
	var now := _clock()
	for i in n:
		var out := Vector3(randf_range(-1, 1), randf_range(-0.4, 1), randf_range(-1, 1)).limit_length(1.0) * wide + way
		var big := size * randf_range(0.45, 1.35)
		_crumbs.multimesh.set_instance_transform(_crumb_next, Transform3D(Basis.from_scale(Vector3.ONE * big), at + out * 0.03))
		_crumbs.multimesh.set_instance_custom_data(_crumb_next, Color(out.x, out.y, out.z, now - randf() * 0.05))
		_crumb_next = (_crumb_next + 1) % CRUMBS


## A mark on something: `up` is its normal, `along` the way it was made, size across and along.
func mark(at: Vector3, up: Vector3, along: Vector3, size: Vector2, kind: int, deep: float) -> void:
	if _tracks.multimesh == null:
		return
	var z := (along - up * along.dot(up)).normalized()
	if z.length_squared() < 0.5:
		z = up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.FORWARD).normalized()
	var basis_ := Basis(up.cross(z).normalized() * size.x, up, z * size.y)
	_tracks.multimesh.set_instance_transform(_track_next, Transform3D(basis_, at + up * (0.012 + 0.008 * fposmod(_track_next * 0.618, 1.0))))
	_tracks.multimesh.set_instance_custom_data(_track_next, Color(_clock(), kind, deep, 0))
	_track_next = (_track_next + 1) % TRACKS


## The same on the ground, where there's snow.
func groove(at: Vector3, along: Vector3, size: Vector2, deep := 0.75, kind := 0) -> void:
	if snow.on_ground(at):
		var terrain := snow.world.terrain
		mark(Vector3(at.x, terrain.height(at.x, at.z), at.z), terrain.lean(at.x, at.z, 0.3).y, along, size, kind, deep)


# ------------------------------------------------------------------ on fur

## `on` is the critter, `at` where it was hit, in the world.
func dab(on: Critter, at: Vector3, seconds := DAB_LASTS) -> void:
	if on == null or on.fig == null or DisplayServer.get_name() == "headless":
		return
	var list: Array = _dabs.get_or_add(on, [])
	if list.size() >= DABS_MOST:
		var old: Array = list.pop_front()
		if is_instance_valid(old[0]):
			old[0].queue_free()
	var node := MeshInstance3D.new()
	node.mesh = SnowLooks.dab()
	node.material_override = SnowLooks.skin()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var high := on.head.to_local(at)
	if on.seen == Critter.Seen.WHOLE and high.y > 0.05:
		# On the forehead or a cheek, never over an eye.
		var d := (high - Figure.HEAD) / on.fig.skull
		var yaw := atan2(d.x, -d.z)
		var pitch := clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.25, 0.85)
		if absf(absf(yaw) - 0.44) < 0.34 and pitch < 0.42:
			pitch = 0.62
		var hair := Critter.shape_of(on.look, "hair")
		var puffy := 0.085 if hair in ["wool", "curls", "mane", "spiky"] else (0.062 if hair not in ["none", "tuft"] else (0.040 if on.look.wear.has("hat") else 0.008))
		node.transform = on.fig.on_head(yaw, pitch, puffy)
		on.head.add_child(node)
	else:
		var low := on._body.to_local(at)
		var a := atan2(low.x, -low.z)
		var y := clampf(low.y, 0.28, 0.54)
		var p := on.fig.on_body(a, y, 0.045 if on.look.wear.has("top") else 0.014)
		node.transform = Transform3D(Basis.looking_at(Vector3(p.x, (y - 0.35) * 0.5, p.z).normalized(), Vector3.UP), p)
		on._body.add_child(node)
		if on.seen == Critter.Seen.INSIDE:
			node.layers = RodModel.HELD_LAYER
	node.rotate_object_local(Vector3.BACK, randf() * TAU)
	list.append([node, Clock.now + seconds])


## Some on our own lashes. It slides down and is gone.
func in_our_eyes(cam: Camera3D) -> void:
	if DisplayServer.get_name() == "headless" or cam == null:
		return
	for i in 6:
		var side := -1.0 if i % 2 else 1.0
		var node := MeshInstance3D.new()
		node.mesh = SnowLooks.dab()
		node.material_override = SnowLooks.skin()
		node.layers = RodModel.HELD_LAYER
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cam.add_child(node)
		var at := Vector3(side * randf_range(0.17, 0.30), randf_range(0.02, 0.16) - 0.07 * (i / 2), -0.24)
		node.transform = Transform3D(Basis(Vector3.BACK, randf() * TAU).scaled(Vector3.ONE * randf_range(0.22, 0.50)), at)
		_eyes.append([node, Clock.now, at, node.basis])


func _age() -> void:
	var now := Clock.now
	for critter: Variant in _dabs.keys():
		if not is_instance_valid(critter):
			_dabs.erase(critter)
			continue
		var wet: bool = (critter as Critter).swimming
		for row: Array in (_dabs[critter] as Array).duplicate():
			var left := (float(row[1]) - now) / DAB_LASTS
			if not is_instance_valid(row[0]) or left <= 0.0 or left > 1.5:
				if is_instance_valid(row[0]):
					row[0].queue_free()
				_dabs[critter].erase(row)
				continue
			if wet:
				row[1] = minf(row[1], now + 0.6)
			var node: MeshInstance3D = row[0]
			var size := smoothstep(0.0, 0.55, left)
			node.basis = node.basis.orthonormalized().scaled_local(Vector3(size, size, lerpf(0.5, 1.0, size)))
			node.set_instance_shader_parameter("wet", 1.0 - size)
		if (_dabs[critter] as Array).is_empty():
			_dabs.erase(critter)
	for row: Array in _eyes.duplicate():
		var t := now - float(row[1])
		if t > 1.7 or t < -1.0 or not is_instance_valid(row[0]):
			if is_instance_valid(row[0]):
				row[0].queue_free()
			_eyes.erase(row)
			continue
		var node: MeshInstance3D = row[0]
		node.position = row[2] + Vector3.DOWN * 0.12 * smoothstep(0.3, 1.7, t) * (1.0 + absf(row[2].x))
		node.basis = (row[3] as Basis).scaled(Vector3.ONE * (1.0 - smoothstep(0.8, 1.7, t)) + Vector3.ONE * 0.001)


# ------------------------------------------------------------------ paw prints

func _prints() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or SeasonSky.snow < 0.05:
		return
	for p: Player in snow.world.players.values():
		if p.swimming or p.sitting or p.asleep or p.global_position.distance_squared_to(cam.global_position) > PRINT_NEAR ** 2:
			continue
		var at := p.global_position
		var last: Array = _feet.get_or_add(p.id, [at, 0])
		var way: Vector3 = (at - (last[0] as Vector3)) * Vector3(1, 0, 1)
		if way.length() < PRINT_EVERY:
			continue
		last[0] = at
		last[1] = 1 - int(last[1])
		if way.length() > 2.0 or absf(at.y - snow.world.terrain.height(at.x, at.z)) > 0.14:
			continue
		way = way.normalized()
		groove(at + way.cross(Vector3.UP) * (0.13 if last[1] else -0.13), way, Vector2(0.27, 0.32), 0.55, 1)


func _process(_delta: float) -> void:
	if not Net.active or Net.dedicated:
		return
	_age()
	_prints()
