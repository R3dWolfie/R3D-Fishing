extends Bot
## tools/shots.sh /tmp/water water

const DECK := Vector3(0, 1.3, -48.0)
const CLEAR := 194.0
const SHOWER := 4.0 * 840.0 + 408.0

var out := "/tmp"
var group := ""
var camera := Camera3D.new()
var b: Base


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--group="):
			group = arg.trim_prefix("--group=")
	await start()
	b = world.base
	Net.play_solo()
	world.clock.set_process(false)
	world.lurker.set_physics_process(false)
	b.set_physics_process(false)
	me().set_physics_process(false)
	me().teleport(Vector3(0.0, 0.0, 16.0))
	Controls.clean = true
	Settings.put("haze", false)
	Settings.put("pixels", 420 if group in ["pieces", "rainbow"] else 300)
	Settings.put("shadows", 1)
	camera.fov = 52.0
	camera.far = 1600.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(camera)
	camera.make_current()
	if group in ["", "pieces"]:
		await _pieces()
	if group != "pieces":
		await _weather()
	finish()


func _add(kind: String, at: Vector3, d := {}, yaw := 0.0, dir := 0) -> void:
	b._add(b._next_id, kind, Pieces.cell_of(at + Vector3.UP * 0.04), dir, at, yaw, d, false)


func _pieces() -> void:
	for x in range(-2, 3):
		for z in range(-17, -14):
			if x != 0:
				_add("floor", Pieces.center(Vector3i(x, 0, z)))
	var tank := DECK + Vector3(-3.1, 0, -1.0)
	var solar := DECK + Vector3(-0.95, 0, -0.50)
	var barrel := DECK + Vector3(1.13, 0, -1.45)
	var kettle := DECK + Vector3(3.38, 0, -1.24)
	var filter := DECK + Vector3(5.75, 0, -0.93)
	_add("water_tank", tank, {"water": 55}, 0.12)
	_add("sun_still", solar, {"water": 5, "brine": 10.0, "working": true}, -0.11)
	_add("barrel", barrel, {"water": 15}, -0.1)
	_add("kettle_still", kettle, {"water": 8, "brine": 11.0, "wood": 1, "working": true}, 0.12)
	_add("water_filter", filter, {"water": 10, "media": 37.5, "working": true}, -0.17)
	_add("spark_jar", DECK + Vector3(5.6, 0, -2.55), {"sparks": 136.0})
	_add("planter", DECK + Vector3(-3.5, 0, 1.22), {"crop": "potato", "grown": 0.84, "water": 120.0}, -0.1)
	_add("sprinkler", DECK + Vector3(-4.4, 0, -0.34))
	_add("planter", DECK + Vector3(3.4, 0, -2.91), {"crop": "tomato", "grown": 0.75, "water": 90.0}, 0.24)
	_add("flower_bed", DECK + Vector3(-1.9, 0, -2.7))
	await _shot("barrel", barrel + Vector3(0.94, 2.29, 2.34), barrel + Vector3(0, 0.57, 0), SHOWER)
	await _shot("tank", tank + Vector3(0.76, 1.67, 3.15), tank + Vector3(0, 0.70, 0), CLEAR)
	await _shot("sun_still", solar + Vector3(0.96, 1.76, 2.72), solar + Vector3(0.07, 0.43, 0), CLEAR + 0.83)
	await _shot("kettle_still", kettle + Vector3(0.62, 1.52, 3.23), kettle + Vector3(0.02, 0.77, 0), 587.3)
	await _shot("water_filter", filter + Vector3(-0.67, 1.64, 3.55), filter + Vector3(-0.07, 0.83, 0), CLEAR + 2.4)


func _weather() -> void:
	b.reset()
	if _wants("rain_sea"):
		var eye := Vector3(3.95, 2.85, -63.1)
		await _shot("rain_sea", eye, eye + Vector3(-10.0, -3.9, -17.0), SHOWER + 0.8, 61.0)
	if _wants("rain_island"):
		var eye := Vector3(12.0, 2.9, -30.0)
		eye.y = maxf(eye.y, world.terrain.height(eye.x, eye.z) + 1.5)
		await _shot("rain_island", eye, Vector3(8.0, 1.72, -10.0), SHOWER + 1.47, 60.0)
	if _wants("rain_window"):
		await _window()
	if _wants("rainbow"):
		await _bow()


func _wants(title: String) -> bool:
	return group in ["", "weather", title] or (group == "rain_outside" and title in ["rain_sea", "rain_island"])


func _window() -> void:
	for x in range(-1, 2):
		var cell := Vector3i(x, 0, -17)
		if x != 0:
			_add("floor", Pieces.center(cell))
		_add("roof", Pieces.center(cell + Vector3i.UP))
		_add("window" if x == 0 else "wall", Pieces.center(cell), {}, 0.0, 3)
	_add("wall", Pieces.center(Vector3i(-1, 0, -17)), {}, 0.0, 2)
	_add("wall", Pieces.center(Vector3i(1, 0, -17)), {}, 0.0, 0)
	_add("wall", Pieces.center(Vector3i(0, 0, -17)), {}, 0.0, 1)
	_add("lamp", Vector3(1.10, 1.30, -50.02), {"on": true})
	_add("stool", Vector3(-0.94, 1.3, -51.56))
	_add("table", Vector3(-0.94, 1.3, -51.91))
	_add("vase", Vector3(-0.79, 2.08, -51.80), {"flower": "poppy"})
	_add("flower_bed", Vector3(0.0, 1.3, -53.48))
	await _shot("rain_window", Vector3(0.04, 2.65, -49.87), Vector3(0.08, 2.38, -57.0), SHOWER + 1.14, 63.0)


func _bow() -> void:
	b.reset()
	var bow_at := _rainbow_time()
	var from := Vector3(-2.5, 3.05, -56.0)
	Clock.now = bow_at
	world.mood.apply(from)
	var away := -world.mood.sun.basis.z
	away.y = 0
	away = away.normalized()
	await _shot("rainbow", from, from + away * 18.0 + Vector3.UP * 2.5, bow_at, 74.0)


static func _rainbow_time() -> float:
	for d in 120:
		for i in range(15, 558, 2):
			var at := float(d * 840 + i)
			if Weather.rainbow(at, 840.0, 1.0) > 0.99 and Clock.sun(at) > 0.19 and Clock.sun(at) < 0.38:
				return at
	return 0.0


func _shot(title: String, from: Vector3, to: Vector3, at: float, fov := 47.0) -> void:
	camera.fov = fov
	camera.position = from
	camera.look_at(to)
	Clock.now = at
	for i in 2:
		await RenderingServer.frame_post_draw
	var pic := get_viewport().get_texture().get_image()
	var file := out.path_join(title + ".webp")
	check(pic.save_webp(file, true, 0.91) == OK, "saved " + title)
