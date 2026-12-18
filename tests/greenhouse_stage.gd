extends Bot
## tools/shots.sh docs/garden greenhouse[:name,name]: the greenhouse outside on a sunny day,
## inside with cocoa ripening, in winter snow with green plants inside, and at dusk with a lamp.

const SCENES := ["greenhouse-sunny", "greenhouse-inside", "greenhouse-winter", "greenhouse-dusk"]

var folder := ""
var only := ""
var cam := Camera3D.new()
var spot := Vector3.ZERO
var yaw := 0.6


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if folder.is_empty():
		finish()
		return
	seed(47)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 2
	get_window().content_scale_size = Vector2i(900, 600)
	Net.play_solo()
	await wait(0.2)
	world.lurker.set_physics_process(false)
	world.add_child(cam)
	cam.far = 900.0
	me().set_physics_process(false)
	me().hands.set_physics_process(false)
	Controls.clean = true
	Ideas.grant("greenhouse")
	spot = _flat_spot()
	print("SPOT ", spot)
	for scene: String in SCENES:
		if only.is_empty() or scene in only.split(","):
			await call("_" + scene.trim_prefix("greenhouse-"))
	Net.leave()
	await get_tree().process_frame
	finish()


## A level grassy place near the spawn with room for the greenhouse.
func _flat_spot() -> Vector3:
	var best := Vector3(4.0, world.terrain.height(4.0, -27.0), -27.0)
	var worst := INF
	for x in range(-40, 40, 2):
		for z in range(-40, 20, 2):
			var y := world.terrain.height(x, z)
			if y < 2.0 or Vector2(x - Scenery.SHOP.x, z - Scenery.SHOP.z).length() < 9.0:
				continue
			var low := INF
			var high := -INF
			for dx: float in [-2.0, 0.0, 2.0]:
				for dz: float in [-2.5, 0.0, 2.5]:
					var h := world.terrain.height(x + dx, z + dz)
					low = minf(low, h)
					high = maxf(high, h)
			var at := Vector3(x, y, z)
			var why := world.base.why_not(Greenhouse.KIND, Vector3i.ZERO, 0, at, yaw)
			if high - low < worst and why.is_empty():
				worst = high - low
				best = at
	return best


func _plots(crops: Array, grown: Array) -> Array:
	var out: Array = []
	for i in 6:
		out.append(Garden.plant(crops[i], 0, grown[i], grown[i] * 0.92))
	return out


func _place(plots: Array, open: bool, extra: Array = []) -> void:
	var rows: Array = [[1, Greenhouse.KIND, Vector3i.ZERO, 0, spot, yaw, {"plots": plots, "moisture": 0.68, "rich": 2, "open": open}]]
	world.base.load_state(rows + extra)
	await wait(0.4)


func _time(at: float) -> void:
	world.clock._set_now.rpc(at)
	world.festivals._tick = 0.0
	world.seasons._left = 0.0
	await wait(0.6)


## A dry moment in this season at this part of the day.
func _clear(season: int, part: float, snow := false) -> float:
	for year in 8:
		for day in 7:
			var t := (year * 28 + season * 7 + day + part) * Clock.DAY
			if Weather.intensity(t) > 0.01 or Weather.intensity(t - 60.0) > 0.01:
				continue
			if not snow or Seasons.snow_cover(t) > 0.55:
				return t
	return (season * 7 + 2 + part) * Clock.DAY


func _sunny() -> void:
	await _time(_clear(Seasons.SUMMER, 0.2))
	var crops := ["tomato", "cocoa", "pea", "tomato", "cocoa", "sunflower"]
	await _place(_plots(crops, [0.85, 0.6, 0.7, 1.0, 0.8, 0.55]), true, [[2, "flower_bed", Vector3i.ZERO, 0, spot + Basis(Vector3.UP, yaw) * Vector3(2.9, 0, -0.4), yaw + PI / 2, {}]])
	_pose(_out(Vector3(-3.2, 2.1, -4.6)), spot + Vector3(0, 1.05, 0), 50.0)
	await _snap("greenhouse-sunny")


func _inside() -> void:
	await _time(_clear(Seasons.SPRING, 0.24))
	var crops := ["cocoa", "cocoa", "cocoa", "tomato", "cocoa", "cocoa"]
	await _place(_plots(crops, [1.0, 0.82, 0.95, 0.9, 1.0, 0.7]), true)
	_pose(_out(Vector3(0.0, 1.45, -1.3)), spot + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.5, 0.75), 62.0)
	await _snap("greenhouse-inside")


## Snow falling lightly on a snowy winter day, the sun still up.
func _snowy() -> float:
	for year in 12:
		for step in 7 * 84:
			var t := (year * 28 + Seasons.WINTER * 7 + step / 84.0) * Clock.DAY
			var snow := Weather.intensity(t)
			if snow > 0.3 and snow < 0.75 and Clock.sun(t) > 0.45 and Seasons.snow_cover(t) > 0.5:
				return t
	return _clear(Seasons.WINTER, 0.22, true)


func _winter() -> void:
	await _time(_snowy())
	var crops := ["tomato", "pea", "cocoa", "tomato", "pumpkin", "cocoa"]
	await _place(_plots(crops, [0.8, 0.7, 0.65, 0.92, 0.6, 0.85]), false)
	_pose(_out(Vector3(3.3, 1.75, -2.9)), _out(Vector3(0, 0.85, 0.1)), 50.0)
	await _snap("greenhouse-winter")


func _dusk() -> void:
	var day := 9
	await _time((day - 1 + 0.655) * Clock.DAY)
	var crops := ["cocoa", "tomato", "sunflower", "cocoa", "pea", "tomato"]
	var lamp := spot + Basis(Vector3.UP, yaw) * Vector3(-1.05, 0, -2.25)
	lamp.y = world.terrain.height(lamp.x, lamp.z)
	await _place(_plots(crops, [0.9, 1.0, 0.75, 0.6, 0.8, 0.95]), true, [[2, "lamp", Vector3i.ZERO, 0, lamp, yaw, {"on": true}]])
	_pose(_out(Vector3(1.7, 1.75, -4.3)), spot + Vector3(0, 0.95, 0), 52.0)
	await _snap("greenhouse-dusk")


## A point around the greenhouse, turned with it.
func _out(local: Vector3) -> Vector3:
	return spot + Basis(Vector3.UP, yaw) * local


func _pose(at: Vector3, target: Vector3, wide: float) -> void:
	me().teleport(spot + Basis(Vector3.UP, yaw) * Vector3(0, 0, -9))
	cam.make_current()
	cam.global_position = at
	cam.look_at(target)
	cam.fov = wide
	cam.reset_physics_interpolation()


func _snap(name_: String) -> void:
	await wait(0.4)
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var at := folder.path_join(name_ + ".webp")
	var err := image.save_webp(at, true, 0.91)
	if err == OK:
		print("PICTURE ", at, " ", image.get_size(), " day ", Clock.day(), " ", Seasons.corner_text(Clock.day()))
	else:
		check(false, "could not save %s (%s)" % [at, error_string(err)])
