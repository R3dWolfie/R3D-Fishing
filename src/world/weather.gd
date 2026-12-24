class_name Weather
extends Node3D
## A day's showers are part of the clock. Only the nearby rain effects are local.

const SIDE := 49
const DROP_COUNT := 2400
const SPLASH_COUNT := 540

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
	if world.base.is_wet(at) or world.sheltered(at) or world.wind_sheltered(at):
		return false
	if Greenhouse.covers(world.base, at):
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
	_rain_mat.set_shader_parameter("drop_count", DROP_COUNT)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = DROP_COUNT + SPLASH_COUNT
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	_rain.multimesh = mm
	_rain.custom_aabb = AABB(Vector3(-32, -24, -32), Vector3(64, 50, 64))
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.material_override = _rain_mat
	_rain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rain.hide()
	add_child(_rain)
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


func advance(delta: float, at: Vector3, dry: bool) -> void:
	var current := intensity(Clock.now) * (1.0 - Great.calm) if Net.active else 0.0
	var flakes := 1.0 if Seasons.snowing() else 0.0
	if current != amount or flakes != snow:
		amount = current
		snow = flakes
		if world.ocean.mat != null:
			world.ocean.mat.set_shader_parameter("rain_amount", amount * (1.0 - snow * 0.85))
	if _rain == null:
		return
	_rain.visible = amount > 0.001 and dry
	if _rain.visible:
		var center := Vector3(at.x, snappedf(at.y, 8.0), at.z)
		_rain.position = center
		_update_heights(at)
		_rain_mat.set_shader_parameter("rain_amount", amount)
		_rain_mat.set_shader_parameter("rain_time", Clock.now)
		_rain_mat.set_shader_parameter("rain_center", center)
		WillowRain.cover(world, _rain_mat, center)        # houseboat roofs, which move
		_rain_mat.set_shader_parameter("snow", snow)
	var bow := rainbow(Clock.now, Clock.DAY, Rules.much("rain")) if Net.active and dry else 0.0
	bow *= smoothstep(0.0, 0.13, Clock.sun()) * (1.0 - smoothstep(0.0, 0.25, amount)) * (1.0 - snow)
	_bow.visible = bow > 0.001
	if _bow.visible:
		_bow.position = at
		_bow_mat.set_shader_parameter("antisolar", -world.mood.sun.global_basis.z)
		_bow_mat.set_shader_parameter("strength", bow)
	_sound(delta, dry and not exposed(at), dry)
	_run_splashes(delta)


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
			_map.set_pixel(x, z, Color(maxf(maxf(ground, _roof(column)), top), 0, 0))
	if _heights == null:
		_heights = ImageTexture.create_from_image(_map)
		_rain_mat.set_shader_parameter("rain_floor", _heights)
	else:
		_heights.update(_map)
	_rain_mat.set_shader_parameter("rain_origin", Vector2(origin))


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
