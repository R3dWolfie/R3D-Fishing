extends Bot
## tools/shots.sh docs/cooking baking: the oven at dusk, a honey cake with two slices gone,
## the mill puffing flour, a spread of bakes, wheat in a bed and the bowl mid-mix.

const AT := Vector3(0.0, Scenery.DECK, -47.0)
var folder := ""
var only := ""
var cam := Camera3D.new()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if folder.is_empty():
		finish()
		return
	seed(23)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 1
	Net.play_solo()
	await get_tree().process_frame
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	world.clock.set_process(false)
	world.add_child(cam)
	cam.far = 900.0
	for scene: String in ["oven-dusk", "honey-cake", "mill-flour", "bakes", "fruit-bakes", "wheat-bed", "mixing-bowl", "spark-mill"]:
		if only.is_empty() or only == scene:
			await call("_" + scene.replace("-", "_"))
	Net.leave()
	await get_tree().process_frame
	finish()


static func row(id: int, kind: String, at: Vector3, data := {}, yaw := 0.0) -> Array:
	return [id, kind, Vector3i.ZERO, 0, at, yaw, data]


func _lit(heat: float, bake := "") -> Dictionary:
	var d := {"fire_start": Clock.now - 4.0, "fire_until": Clock.now + 90.0, "fire_heat": 0.0}
	if not bake.is_empty():
		d.tin = {"bake": bake, "heat": 4.0 - heat}
	return d


func _top(kind: String, at: Vector3) -> Vector3:
	return at + Vector3.UP * (Pieces.LIST[kind].get("top", Pieces.LIST[kind].size.y))


func _oven_dusk() -> void:
	Clock.now = Clock.DAY * 1.668
	world.base.load_state([
		row(1, "oven", AT, _lit(24.0, "honey_cake")),
		row(2, "kitchen", AT + Vector3(2.0, 0, -0.2), {}, 0.0),
		row(3, "flour_mill", _top("kitchen", AT + Vector3(2.0, 0, -0.2)) + Vector3(0.58, 0, 0.21), {"mill": {"flour": 6}}),
	])
	me().teleport(AT + Vector3(0, 0, 12))
	Controls.clean = true
	cam.make_current()
	_pose(AT + Vector3(-1.2, 1.55, 3.3), AT + Vector3(0.25, 0.85, 0.0), 50.0)
	await wait(0.6)
	await _snap("oven-dusk")
	_pose(AT + Vector3(-0.25, 1.05, 1.65), AT + Vector3(0.0, 0.86, 0.85), 34.0)
	await wait(0.3)
	await _snap("oven-window")


func _honey_cake() -> void:
	Clock.now = Clock.DAY * 1.32
	var cake := Baking.item("honey_cake", 3)
	var slice := Baking.slice_item("honey_cake", 3)
	world.base.load_state([row(1, "dinner_table", AT, {"plates": {0: cake, 1: slice, 2: Baking.slice_item("honey_cake", 3)}, "slices": {0: 4}})])
	me().teleport(AT + Vector3(0, 0, 12))
	Controls.clean = true
	cam.make_current()
	var spot := AT + KitchenRules.spots(world.base.pieces[1])[0]
	_pose(spot + Vector3(0.55, 0.62, 0.95), spot + Vector3(0.12, 0.04, 0.0), 40.0)
	await wait(0.5)
	await _snap("honey-cake")


func _mill_flour() -> void:
	Clock.now = Clock.DAY * 1.30
	var counter := AT + Vector3(0, 0, -0.5)
	var mill_at := _top("kitchen", counter) + Vector3(0.58, 0, 0.21)
	world.base.load_state([row(1, "kitchen", counter), row(2, "flour_mill", mill_at, {"mill": {"wheat": 2, "flour": 5}})])
	me().teleport(AT + Vector3(0, 0, 12))
	Controls.clean = true
	cam.make_current()
	_pose(mill_at + Vector3(0.55, 0.42, 0.78), mill_at + Vector3(0.04, 0.12, 0.0), 38.0)
	await wait(0.4)
	var p: Base.Piece = world.base.pieces[2]
	p.data.mill.puff_at = Clock.now - 0.35
	p.data.mill.turn_at = Clock.now - 0.05
	p.data.mill.spin = 1.2
	p.data.mill.spin_was = 0.9
	world.base._tell(p)
	await _snap("mill-flour")


func _bakes() -> void:
	Clock.now = Clock.DAY * 1.30
	var left := AT + Vector3(-1.05, 0, 0)
	var right := AT + Vector3(1.05, 0, 0)
	world.base.load_state([
		row(1, "dinner_table", left, {"plates": {0: Baking.item("bread_loaf", 3), 1: Baking.item("chocolate_cake", 3), 2: Baking.item("pumpkin_pie", 3), 3: Baking.item("honey_buns", 3)}}),
		row(2, "dinner_table", right, {"plates": {0: Baking.item("carrot_cake", 3), 1: Baking.item("fish_pie", 3), 2: Baking.item("cocoa_cookies", 3), 3: Baking.item("coconut_macaroons", 3)}}),
	])
	me().teleport(AT + Vector3(0, 0, 12))
	Controls.clean = true
	cam.make_current()
	_pose(AT + Vector3(0.0, 2.2, 2.15), AT + Vector3(0, 0.72, -0.1), 60.0)
	await wait(0.5)
	await _snap("bakes")


func _fruit_bakes() -> void:
	Clock.now = Clock.DAY * 1.30
	world.base.load_state([
		row(1, "dinner_table", AT, {"plates": {0: Baking.item("apple_pie", 3), 1: Baking.item("cherry_tart", 3), 2: Baking.item("lemon_cake", 3), 3: Baking.item("corn_bread", 3)}}),
	])
	me().teleport(AT + Vector3(0, 0, 12))
	Controls.clean = true
	cam.make_current()
	_pose(AT + Vector3(0.0, 1.75, 1.45), AT + Vector3(0, 0.72, -0.05), 55.0)
	await wait(0.5)
	await _snap("fruit-bakes")


func _wheat_bed() -> void:
	Clock.now = Clock.DAY * 1.30
	var plots: Array = []
	for grown: float in [0.05, 0.3, 0.55, 0.8, 1.0, 1.0]:
		plots.append(Garden.plant(Baking.CROP, 0, grown, grown * 0.9))
	world.base.load_state([row(1, "planter", AT, {"plots": plots, "moisture": 0.35, "rich": 0})])
	me().teleport(AT + Vector3(0, 0, 12))
	Controls.clean = true
	cam.make_current()
	_pose(AT + Vector3(0.2, 1.6, 1.8), AT + Vector3(0, 0.45, -0.05), 44.0)
	await wait(0.4)
	await _snap("wheat-bed")


func _mixing_bowl() -> void:
	Clock.now = Clock.DAY * 1.30
	var counter := AT + Vector3(0, 0, -0.5)
	var bowl_at := _top("kitchen", counter) + Vector3(0.58, 0, 0.21)
	var food := [{"id": "flour"}, {"id": "egg"}, {"id": "honey"}]
	world.base.load_state([row(1, "kitchen", counter), row(2, "mixing_bowl", bowl_at, {"bowl": {"food": food, "turns": 1}, "card": "honey_cake"})])
	me().teleport(AT + Vector3(0, 0, 12))
	Controls.clean = true
	cam.make_current()
	_pose(bowl_at + Vector3(0.3, 0.5, 0.75), bowl_at + Vector3(0.0, 0.08, 0.0), 40.0)
	await wait(0.4)
	await _snap("mixing-bowl")
	var p: Base.Piece = world.base.pieces[2]
	p.data.bowl.turns = BakeRules.MIX_TURNS
	world.base._tell(p)
	await wait(0.2)
	await _snap("mixing-ready")


## The spark mill on a counter beside the hand mill, grinding on a jar's sparks.
func _spark_mill() -> void:
	Clock.now = Clock.DAY * 1.32
	Ideas.grant("first_sparks")
	var counter := AT + Vector3(0, 0, -0.5)
	var top := _top("kitchen", counter)
	var mill_at := top + Vector3(0.58, 0, 0.21)
	var hand_at := top + Vector3(-0.5, 0, 0.21)
	world.base.load_state([row(1, "kitchen", counter), row(2, SparkMill.KIND, mill_at, {"mill": {"wheat": 6, "flour": 5}}),
		row(3, "flour_mill", hand_at, {"mill": {"flour": 2}}), row(4, "spark_jar", counter + Vector3(-1.1, 0, -1.7), {"sparks": 150.0})])
	me().teleport(AT + Vector3(0, 0, 12))
	Controls.clean = true
	cam.make_current()
	await wait(2.2)
	_pose(mill_at + Vector3(-0.35, 0.55, 1.05), mill_at + Vector3(-0.03, 0.2, 0.0), 36.0)
	await wait(0.4)
	await _snap("spark-mill")
	_pose(counter + Vector3(1.0, 1.7, 3.2), counter + Vector3(0.6, 0.9, 0.0), 44.0)
	await wait(0.3)
	await _snap("spark-mill-wide")


func _pose(at: Vector3, target: Vector3, wide: float) -> void:
	cam.position = at
	cam.look_at(target)
	cam.fov = wide
	cam.reset_physics_interpolation()


func _snap(name_: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var at := folder.path_join(name_ + ".webp")
	var err := image.save_webp(at, true, 0.91)
	if err == OK:
		print("PICTURE ", at, " ", image.get_size())
	else:
		check(false, "could not save %s (%s)" % [at, error_string(err)])
