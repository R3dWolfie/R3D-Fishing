class_name Weather
extends Node3D
## A day's showers are part of the clock. Only the nearby rain effects are local.

const SIDE := 49
const DROP_COUNT := 3400             # half of them on a slow computer
const SPLASH_COUNT := 1300
const DRIP_COUNT := 900
const VEILS := [9.0, 14.0, 21.0]     # metres round us: curtains of finer rain
const FAR_CLOTHS := 64               # and upright veils over the sea further out

static var _current: WeakRef

var world: World
var amount := 0.0
var snow := 0.0                  # 1 while showers fall as snow
var _roof_tops: Dictionary = {}
var _origin := Vector2i(9999, 9999)
var _map := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RF)
var _heights: ImageTexture
var _rain: MultiMeshInstance3D
var _rain_mat: ShaderMaterial
var _veil: MeshInstance3D
var _veil_mat: ShaderMaterial
var _far: MultiMeshInstance3D
var _far_mat: ShaderMaterial
var _drips := 0.0
var _lid: MeshInstance3D            # the low clouds of a heavy shower
var _lid_mat: ShaderMaterial
var _white_gone := false
var _bow: MeshInstance3D
var _bow_mat: ShaderMaterial
var _outside: AudioStreamPlayer
var _inside: AudioStreamPlayer
var _indoor_mix := 0.0
var _sound_level := 0.0
var _step_left := 0.0


static func _roll(day: int, salt: int) -> float:
	var n := (day * 747796405 + salt * 2891336453) & 0xffffffff
	n = ((n ^ (n >> 16)) * 0x45d9f3b) & 0xffffffff
	n = ((n ^ (n >> 16)) * 0x45d9f3b) & 0xffffffff
	return float(n ^ (n >> 16)) / 4294967296.0


static func _shower(day: int, length: float, second: int, rule: float) -> Vector3:
	var wet := _roll(day, 1)
	var usual := 0.5 if rule < 1.5 else 0.89
	if day < 0 or wet >= usual + Seasons.spring_showers(day):
		return Vector3.ZERO
	var two := length >= 240.0 and _roll(day, 2) < (0.13 if rule < 1.5 else 0.48)
	if second == 1 and not two:
		return Vector3.ZERO
	var offset := second * 6
	var span := lerpf(60.0, clampf(length * (0.43 if two else 0.82), 60.0, 170.0), _roll(day, 3 + offset))
	var first := length * (Clock.NIGHT_AT * 0.5 if day == 0 else 0.015)
	if second == 1:
		first = length * 0.55
	var last := length * (0.55 if two and second == 0 else 0.98) - span
	if day > 0 and not two and _roll(day, 18) < 0.28:
		first = maxf(first, length * 0.59 - span)
		last = maxf(first, length * 0.65 - span)
	var start := length * day + lerpf(first, maxf(first, last), _roll(day, 4 + offset))
	# The seasons: extra spring showers are light ones, summer evenings stay clear.
	if start > length * (day + Seasons.last_shower(day)):
		return Vector3.ZERO
	var light := 0.55 if wet >= usual else 1.0
	return Vector3(start, start + span, lerpf(0.43, 1.0, _roll(day, 5 + offset)) * light)


static func strength(now: float, day_length: float) -> float:
	return _strength(now, day_length, 1.0)


static func intensity(at: float) -> float:
	return _strength(at, Clock.DAY, Rules.much("rain"))


static func _strength(at: float, length: float, rule: float) -> float:
	if rule < 0.5 or not is_finite(at) or not is_finite(length) or length <= 0.0 or at < 0.0:
		return 0.0
	var day := floori(at / length)
	var value := 0.0
	for d in range(day - 1, day + 1):
		for i in 2:
			var q := _shower(d, length, i, rule)
			if at > q.x and at < q.y:
				value = maxf(value, q.z * smoothstep(q.x, q.x + 11.0, at) * (1.0 - smoothstep(q.y - 13.0, q.y, at)))
	return value


static func rainbow(at: float, length: float, rule: float) -> float:
	if rule < 0.5 or not is_finite(at) or not is_finite(length) or length <= 0.0 or at < 0.0:
		return 0.0
	var day := floori(at / length)
	for d in range(day - 2, day + 1):
		for i in 2:
			var q := _shower(d, length, i, rule)
			var after := at - q.y
			if q.z > 0.0 and after >= 0.0 and after < 60.0 and _roll(d, 14 + i) < 0.7:
				return smoothstep(0.0, 7.0, after) * (1.0 - smoothstep(37.0, 60.0, after))
	return 0.0


func is_raining() -> bool:
	return intensity(Clock.now) > 0.12


static func rain_at(pos: Vector3, in_world: World = null, at := Clock.now) -> float:
	var weather: Weather = in_world.weather if in_world != null else (_current.get_ref() if _current != null else null)
	var rain := intensity(at)
	return rain if rain > 0.0 and weather != null and weather.exposed(pos) else 0.0


func exposed(at: Vector3) -> bool:
	if GreatNest.roofed(at):
		return false
	if world.base.is_wet(at) or world.sheltered(at) or world.wind_sheltered(at):
		return false
	if Greenhouse.covers(world.base, at) or Tower.inside(world.base, at):
		return false
	var cell := Pieces.cell_of(at)
	return at.y >= _roof(Vector2i(cell.x, cell.z)) - 0.04


func invalidate() -> void:
	_roof_tops.clear()
	_origin = Vector2i(9999, 9999)


func _roof(column: Vector2i) -> float:
	if not _roof_tops.has(column):
		var height := -120.0
		# Rain ends at the sea, so rooms further down don't matter to it.
		for y in range(Base.TOP_LEVEL, -3, -1):
			var cell := Vector3i(column.x, y, column.y)
			var plane := world.base.kind_in(Base.key(cell, 0))
			var room := world.base.kind_in(Base.key(cell, 1))
			if room in ["roof", "skylight", "dug", "boathouse"] or ReefHome.is_room(room):
				height = Pieces.level_y(y) + (1.05 if room in ["roof", "skylight"] else Pieces.LEVEL)
				break
			if plane in ["floor", "hatch", "walnut_pool"]:
				height = Pieces.level_y(y)
				break
		_roof_tops[column] = maxf(height, world.outings.roof(column))      # a barrel with somebody in it
	return _roof_tops[column]


func _ready() -> void:
	_current = weakref(self)
	if DisplayServer.get_name() == "headless":
		return
	_rain = MultiMeshInstance3D.new()
	_rain_mat = ShaderMaterial.new()
	_bow = MeshInstance3D.new()
	_bow_mat = ShaderMaterial.new()
	_outside = AudioStreamPlayer.new()
	_inside = AudioStreamPlayer.new()
	_rain_mat.shader = preload("res://shaders/rain.gdshader")
	var part := 0.5 if float(Settings.now.distance) < 0.9 else 1.0
	_rain_mat.set_shader_parameter("drop_count", roundi(DROP_COUNT * part))
	_rain_mat.set_shader_parameter("splash_count", roundi(SPLASH_COUNT * part))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = roundi(DROP_COUNT * part) + roundi(SPLASH_COUNT * part) + DRIP_COUNT
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	_rain.multimesh = mm
	_rain.custom_aabb = AABB(Vector3(-32, -24, -32), Vector3(64, 50, 64))
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.material_override = _rain_mat
	_rain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rain.hide()
	add_child(_rain)
	_make_veils()
	var sphere := SphereMesh.new()
	sphere.radius = 335.0
	sphere.height = 670.0
	sphere.radial_segments = 48
	sphere.rings = 24
	_bow.mesh = sphere
	_bow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bow_mat.shader = preload("res://shaders/rainbow.gdshader")
	_bow.material_override = _bow_mat
	_bow.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_bow.hide()
	add_child(_bow)
	for pair: Array in [[_outside, preload("res://assets/sounds/rain.wav")], [_inside, preload("res://assets/sounds/rain_inside.wav")]]:
		var player: AudioStreamPlayer = pair[0]
		var stream: AudioStreamWAV = pair[1].duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		player.stream = stream
		player.bus = "Nature"
		player.volume_db = -80.0
		add_child(player)


## Three rings of rain round us, and cloths of it that stand over the sea.
func _make_veils() -> void:
	var verts := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	const ROUND := 40
	for k in VEILS.size():
		var start := verts.size()
		var tall: float = VEILS[k] * 2.4
		for i in ROUND + 1:
			var a := TAU * i / ROUND
			for y: float in [-tall, tall]:
				verts.append(Vector3(cos(a), y, sin(a)))
				uv2.append(Vector2(k * 13.0, VEILS[k]))
		for i in ROUND:
			var a := start + i * 2
			index.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_veil = MeshInstance3D.new()
	_veil.mesh = mesh
	_veil_mat = _veil_material(0.0, 2)
	_veil.material_override = _veil_mat
	_far = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = FAR_CLOTHS
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in FAR_CLOTHS:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf_range(0.55, 1.0)))
	_far.multimesh = mm
	_far_mat = _veil_material(1.0, 1)
	_far.material_override = _far_mat
	for node: GeometryInstance3D in [_veil, _far]:
		node.custom_aabb = AABB(-Vector3.ONE * 900.0, Vector3.ONE * 1800.0)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		node.hide()
		add_child(node)


## Dark clouds hang low while it pours, and the white ones are gone meanwhile.
func _low_sky(at: Vector3, dry: bool, heavy: float) -> void:
	if _lid == null and heavy > 0.0:
		_lid = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(5200, 5200)
		_lid.mesh = plane
		_lid_mat = ShaderMaterial.new()
		_lid_mat.shader = preload("res://shaders/storm_sky.gdshader")
		_lid_mat.render_priority = -20             # before everything else one sees through
		_lid.material_override = _lid_mat
		_lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lid.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_lid)
	if _lid != null:
		_lid.visible = heavy > 0.01 and dry
		_lid.position = Vector3(at.x, at.y + 118.0 if not GreatNest.roofed(at) else GreatNest.HIGH + 70.0, at.z)
		_lid_mat.set_shader_parameter("heavy", heavy)
	var gone := heavy > 0.5
	if gone != _white_gone and is_inside_tree():
		_white_gone = gone
		for cloud: Node3D in get_tree().get_nodes_in_group("clouds"):
			cloud.visible = not gone


static func _veil_material(wall: float, priority: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/rain_veil.gdshader")
	m.set_shader_parameter("wall", wall)
	m.render_priority = priority
	return m


func advance(delta: float, at: Vector3, dry: bool) -> void:
	var fallen := maxf(GreatSea.rain_at(at) if GreatSea.leaping else 0.0, Great.wet)          # what somebody threw up comes down
	var current := maxf(intensity(Clock.now) * (1.0 - Great.calm), fallen) if Net.active else 0.0
	var flakes := 1.0 if Seasons.snowing() and Great.calm <= 0.0 else 0.0
	if current != amount or flakes != snow:
		amount = current
		snow = flakes
		if world.ocean.mat != null:
			world.ocean.rain = amount * (1.0 - snow * 0.85)
			world.ocean.mat.set_shader_parameter("rain_amount", world.ocean.rain)
	if _rain == null:
		return
	draw(delta, at, dry, Clock.now, fallen)
	if _rain.visible:
		WillowRain.cover(world, _rain_mat, _rain.position)        # houseboat roofs, which move
	if not GreatSea.on:
		RenderingServer.global_shader_parameter_set("sea_rain", Vector4(at.x, at.z, 9000.0, amount * 0.55 * (1.0 - snow)))
	var bow := rainbow(Clock.now, Clock.DAY, Rules.much("rain")) if Net.active and dry else 0.0
	bow *= smoothstep(0.0, 0.13, Clock.sun()) * (1.0 - smoothstep(0.0, 0.25, amount)) * (1.0 - snow)
	_bow.visible = bow > 0.001
	if _bow.visible:
		_bow.position = at
		_bow_mat.set_shader_parameter("antisolar", -world.mood.sun.global_basis.z)
		_bow_mat.set_shader_parameter("strength", bow)
	var covered := dry and not exposed(at)
	_veil_mat.set_shader_parameter("under_roof", float(covered))
	_sound(delta, covered, dry and not GreatNest.in_hall(at))
	_run_splashes(delta)


## What's to be seen of the rain at that moment. Also called by hand, for pictures.
func draw(delta: float, at: Vector3, dry: bool, now: float, fallen := 0.0) -> void:
	_drips = maxf(move_toward(_drips, 0.0, delta / 40.0), minf(amount * 2.0, 1.0) * (1.0 - snow))
	var rock := GreatNest.roofed(at)            # from the way in one still sees it rain outside
	_rain.visible = (amount > 0.001 or _drips > 0.02) and dry and not rock
	_veil.visible = amount > 0.05 and dry and snow < 0.5 and not rock
	_far.visible = (amount > 0.05 or GreatSea.rain.w > 0.01) and dry and snow < 0.5 and not GreatNest.in_hall(at)
	_low_sky(at, dry, smoothstep(0.55, 0.92, amount) * (1.0 - snow) if fallen <= 0.0 else 0.0)
	if not _rain.visible and not _far.visible:
		return
	var center := Vector3(at.x, snappedf(at.y, 8.0), at.z)
	_rain.position = center
	_update_heights(at)
	var heavy := clampf(fallen * 1.4, 0.35 * amount, 1.0) if fallen > 0.0 else 0.35 * amount
	for m: ShaderMaterial in [_rain_mat, _veil_mat, _far_mat]:
		m.set_shader_parameter("rain_amount", amount)
		m.set_shader_parameter("rain_time", now)
	_rain_mat.set_shader_parameter("rain_center", center)
	_rain_mat.set_shader_parameter("snow", snow)
	_rain_mat.set_shader_parameter("heavy", maxf(heavy, GreatSea.first))
	_rain_mat.set_shader_parameter("drips", _drips)


func _update_heights(at: Vector3) -> void:
	var center := Vector2i(roundi(at.x / 3.0) * 3, roundi(at.z / 3.0) * 3)
	var origin := center - Vector2i.ONE * (SIDE / 2)
	if origin == _origin:
		return
	_origin = origin
	var glass := Greenhouse.near(world.base, Vector3(center.x, 0, center.y), SIDE * 0.5)
	# The outside surface also stops the rain when a window is the view.
	for z in SIDE:
		for x in SIDE:
			var px := float(origin.x + x)
			var pz := float(origin.y + z)
			var column := Vector2i(roundi(px / Pieces.CELL), roundi(pz / Pieces.CELL))
			var ground := world.terrain.height(px, pz)
			var top := Greenhouse.rain_stop(glass, px, pz) if not glass.is_empty() else -INF
			top = maxf(top, Tower.rain_stop(world.base, px, pz))
			_map.set_pixel(x, z, Color(maxf(maxf(ground, _roof(column)), top), 0, 0))
	if _heights == null:
		_heights = ImageTexture.create_from_image(_map)
		_rain_mat.set_shader_parameter("rain_floor", _heights)
		_veil_mat.set_shader_parameter("rain_floor", _heights)
	else:
		_heights.update(_map)
	_rain_mat.set_shader_parameter("rain_origin", Vector2(origin))
	_veil_mat.set_shader_parameter("rain_origin", Vector2(origin))


func _sound(delta: float, covered: bool, dry: bool) -> void:
	var blend := 1.0 - exp(-4.0 * delta)
	_sound_level = lerpf(_sound_level, amount * (1.0 - snow * 0.9) if dry else 0.0, blend)
	_indoor_mix = lerpf(_indoor_mix, float(covered), blend)
	if _sound_level > 0.002 and not _outside.playing:
		_outside.play()
		_inside.play()
	_outside.volume_db = -19.0 + linear_to_db(maxf(0.0001, _sound_level * (1.0 - _indoor_mix)))
	_inside.volume_db = -29.0 + linear_to_db(maxf(0.0001, _sound_level * _indoor_mix))
	if _sound_level < 0.001 and _outside.playing:
		_outside.stop()
		_inside.stop()


func _run_splashes(delta: float) -> void:
	_step_left -= delta
	var p := world.me
	if _step_left > 0.0 or amount < 0.2 or snow > 0.5 or p == null or p.swimming or not p.is_on_floor():
		return
	var speed := Vector2(p.velocity.x, p.velocity.z).length()
	if speed >= 5.5 and exposed(p.global_position + Vector3.UP * 0.08):
		_step_left = 0.29
		WaterLooks.splash(self, p.global_position + Vector3.UP * 0.04, 0.38)
