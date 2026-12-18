extends Bot
## tools/shots.sh docs/garden farming[:name,name]: an orchard in spring blossom, the same
## trees heavy with fruit, in autumn and winter, the farm stand with full baskets, and
## sweetcorn with the other new crops in a bed.

const SCENES := ["orchard-spring", "orchard-summer", "orchard-autumn", "orchard-winter", "farm-stand", "new-crops"]
const TREES := [["tree_apple", Vector3(-2.3, 0, 0.4)], ["tree_cherry", Vector3(0.3, 0, -0.6)], ["tree_lemon", Vector3(2.8, 0, 0.5)], ["tree_cherry", Vector3(-0.9, 0, 2.7)], ["tree_apple", Vector3(1.9, 0, 3.0)]]

var folder := ""
var only := ""
var cam := Camera3D.new()
var spot := Vector3.ZERO
var yaw := 0.4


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
	for idea: String in ["orchard", "farm_stand", "flowers"]:
		Ideas.grant(idea)
	spot = _flat_spot()
	print("SPOT ", spot)
	for scene: String in SCENES:
		if only.is_empty() or scene in only.split(","):
			await call("_" + scene.replace("-", "_"))
	Net.leave()
	await get_tree().process_frame
	finish()


## A level grassy place near the spawn with room for a few trees and the camera.
func _flat_spot() -> Vector3:
	var best := Vector3(4.0, world.terrain.height(4.0, -27.0), -27.0)
	var worst := INF
	for x in range(-44, 44, 2):
		for z in range(-44, 24, 2):
			var y := world.terrain.height(x, z)
			if y < 1.8 or y > 7.0 or Vector2(x - Scenery.SHOP.x, z - Scenery.SHOP.z).length() < 12.0:
				continue
			var rough := 0.0
			for dx in range(-8, 9, 2):
				for dz in range(-10, 9, 2):
					var at := Vector3(x, 0, z) + Basis(Vector3.UP, yaw) * Vector3(dx, 0, dz)
					rough += absf(world.terrain.height(at.x, at.z) - y)
			if rough >= worst:
				continue
			var clear := true
			for dz: float in [-8.0, -4.0, 0.0, 4.0]:
				var at := Vector3(x, y, z) + Basis(Vector3.UP, yaw) * Vector3(0, 0, dz)
				clear = clear and not world.harvest.covers(at, 5.0)
			if clear:
				worst = rough
				best = Vector3(x, y, z)
	return best


func _ground(local: Vector3) -> Vector3:
	var at := spot + Basis(Vector3.UP, yaw) * Vector3(local.x, 0, local.z)
	at.y = world.terrain.height(at.x, at.z) + local.y
	return at


func _orchard(season: int, fruit: bool) -> Array:
	var rows: Array = []
	for i in TREES.size():
		var kind: String = TREES[i][0]
		var n: int = Orchard.MOST[kind] if fruit and Orchard.fruits_in(kind, season) else 0
		rows.append([i + 1, kind, Vector3i.ZERO, 0, _ground(TREES[i][1]), yaw + i * 1.3, {"grown": 1.0, "season": season, "fruit": n}])
	return rows


func _place(rows: Array) -> void:
	world.base.load_state(rows)
	await wait(0.5)


func _time(at: float) -> void:
	world.clock._set_now.rpc(at)
	world.festivals._tick = 0.0
	world.seasons._left = 0.0
	await wait(0.6)


## A dry moment in this season at this part of the day, away from the festival.
func _clear(season: int, part: float, snow := false) -> float:
	for year in 8:
		for day in 7:
			if day == Seasons.FESTIVAL_DAY - 1:
				continue
			var t := (year * 28 + season * 7 + day + part) * Clock.DAY
			if Weather.intensity(t) > 0.01 or Weather.intensity(t - 60.0) > 0.01:
				continue
			if not snow or Seasons.snow_cover(t) > 0.45:
				return t
	return (season * 7 + 2 + part) * Clock.DAY


func _orchard_spring() -> void:
	await _time(_clear(Seasons.SPRING, 0.22))
	await _place(_orchard(Seasons.SPRING, false))
	_pose(_ground(Vector3(-1.4, 1.7, -6.8)), _ground(Vector3(0.3, 1.7, 1.0)), 56.0)
	await _snap("orchard-spring")


func _orchard_summer() -> void:
	await _time(_clear(Seasons.SUMMER, 0.25))
	await _place(_orchard(Seasons.SUMMER, true))
	_pose(_ground(Vector3(-1.4, 1.7, -6.8)), _ground(Vector3(0.3, 1.7, 1.0)), 56.0)
	await _snap("orchard-summer")


func _orchard_autumn() -> void:
	await _time(_clear(Seasons.AUTUMN, 0.3))
	await _place(_orchard(Seasons.AUTUMN, true))
	_pose(_ground(Vector3(2.0, 1.6, -5.6)), _ground(Vector3(-0.4, 1.5, 0.6)), 55.0)
	await _snap("orchard-autumn")


func _orchard_winter() -> void:
	await _time(_clear(Seasons.WINTER, 0.24, true))
	await _place(_orchard(Seasons.WINTER, true))
	_pose(_ground(Vector3(-1.4, 1.7, -6.8)), _ground(Vector3(0.3, 1.7, 1.0)), 56.0)
	await _snap("orchard-winter")


func _farm_stand() -> void:
	await _time(_clear(Seasons.SUMMER, 0.28))
	var full := FarmStand.fresh()
	full.baskets = [
		{"item": "apple", "n": 6, "owner": "a", "name": "Red", "price": 6},
		{"item": "sweetcorn", "n": 5, "owner": "a", "name": "Red", "price": 6},
		{"item": "honey", "n": 4, "owner": "b", "name": "Briar", "price": 7},
	]
	full.tin = {"a": 34}
	var rows: Array = [[1, FarmStand.KIND, Vector3i.ZERO, 0, _ground(Vector3.ZERO), yaw + PI, full]]
	rows.append([2, "tree_apple", Vector3i.ZERO, 0, _ground(Vector3(-2.6, 0, 2.2)), yaw, {"grown": 1.0, "season": Seasons.SUMMER, "fruit": 4}])
	rows.append([3, "planter", Vector3i.ZERO, 0, _ground(Vector3(2.4, 0, 1.6)), yaw + 0.3, {"plots": _plots(["sweetcorn", "sweetcorn", "radish", "kale", "sweetcorn", "radish"], [1.0, 0.9, 1.0, 0.8, 1.0, 0.7]), "moisture": 0.6, "rich": 0}])
	await _place(rows)
	_pose(_ground(Vector3(0.9, 1.75, 3.6)), _ground(Vector3(0.0, 1.0, 0.0)), 56.0)
	await _snap("farm-stand")


func _plots(crops: Array, grown: Array) -> Array:
	var out: Array = []
	for i in 6:
		out.append(Garden.plant(crops[i], 0, grown[i], grown[i] * 0.92))
	return out


func _new_crops() -> void:
	await _time(_clear(Seasons.SUMMER, 0.26))
	var rows: Array = []
	rows.append([1, "planter", Vector3i.ZERO, 0, _ground(Vector3(-0.9, 0, 0)), yaw, {"plots": _plots(["sweetcorn", "sweetcorn", "sweetcorn", "sweetcorn", "sweetcorn", "sweetcorn"], [1.0, 0.8, 0.55, 1.0, 0.3, 0.9]), "moisture": 0.6, "rich": 2}])
	rows.append([2, "planter", Vector3i.ZERO, 0, _ground(Vector3(1.0, 0, 0)), yaw, {"plots": _plots(["radish", "radish", "kale", "kale", "radish", "kale"], [1.0, 0.6, 1.0, 0.7, 0.85, 0.45]), "moisture": 0.6, "rich": 2}])
	await _place(rows)
	_pose(_ground(Vector3(0.1, 1.55, -2.7)), _ground(Vector3(0.05, 0.55, 0.1)), 50.0)
	await _snap("new-crops")


func _pose(at: Vector3, target: Vector3, wide: float) -> void:
	me().teleport(spot + Basis(Vector3.UP, yaw) * Vector3(0, 0, -14))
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
