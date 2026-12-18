extends Bot
## tools/shots.sh docs/animals bees: the bee suit on several animals, a bee house in a flower
## garden, the row of honey jars, and a bee resting on a veiled hat.

const SPOT := Vector3(0.0, Scenery.DECK, -51.0)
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
	seed(41)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 1
	Net.play_solo()
	await get_tree().process_frame
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	Net.set_rule("rain", 0)
	world.add_child(cam)
	cam.far = 900.0
	for scene: String in ["bee-suits", "bee-shapes", "bee-house", "honey-jars", "bee-on-hat"]:
		if only.is_empty() or scene in only.split(","):
			await call("_" + scene.replace("-", "_"))
	Net.leave()
	await get_tree().process_frame
	finish()


func _suited(animal: String, body: String, at: Vector3, turn: float, hair := "") -> Critter:
	var look := Wardrobe.of_animal(animal)
	look.body = body
	if hair:
		look.hair = hair
	for id: String in BeeWear.CLOTHES:
		look.wear[BeeWear.CLOTHES[id].slot] = [id, BeeWear.CLOTHES[id].dye]
	var c := Critter.new()
	c.look = look
	world.add_child(c)
	c.position = at
	c.rotation.y = PI + turn
	return c


func _row(sets: Array) -> Array[Critter]:
	var out: Array[Critter] = []
	for i in sets.size():
		var x := (i - (sets.size() - 1) * 0.5) * 1.15
		out.append(_suited(sets[i][0], sets[i][1], SPOT + Vector3(x, 0, 0), 0.12 * (i - (sets.size() - 1) * 0.5) * -1.0))
	return out


func _bee_suits() -> void:
	Clock.now = Clock.DAY * 0.24
	world.base.load_state([])
	me().teleport(SPOT + Vector3(0, 0, 9))
	Controls.clean = true
	var row := _row([["otter", "chubby"], ["cat", "slim"], ["rabbit", "rounder"], ["sheep", "ball"], ["dragon", "normal"]])
	cam.make_current()
	_pose(SPOT + Vector3(0, 1.45, 4.6), SPOT + Vector3(0, 0.85, 0), 46.0)
	await wait(0.6)
	await _snap("bee-suits")
	for c in row:
		c.queue_free()


func _bee_shapes() -> void:
	Clock.now = Clock.DAY * 0.26
	world.base.load_state([])
	me().teleport(SPOT + Vector3(0, 0, 9))
	Controls.clean = true
	var row := _row([["human", "slim"], ["lion", "ball"], ["fox", "chubby"], ["rhino", "rounder"], ["wolf", "normal"], ["dog", "ball"]])
	cam.make_current()
	_pose(SPOT + Vector3(0, 1.5, 5.0), SPOT + Vector3(0, 0.85, 0), 50.0)
	await wait(0.6)
	await _snap("bee-shapes")
	for c in row:
		c.queue_free()


func _bee_house() -> void:
	Clock.now = Clock.DAY * 12.28
	var house := AnimalHome.fresh(BeeHouse.KIND)
	house.boxes = 2
	house.paint = 6
	house.combs = [0, 1, 2, 0, 1, 0]
	house.tastes = ["lavender_honey", "lavender_honey", "honey", "lavender_honey", "lavender_honey", "lavender_honey"]
	var plots: Array = []
	for i in 6:
		plots.append(Garden.plant(["lavender", "sunflower", "lavender", "bluebell", "lavender", "honey_spire"][i], 0, 1.0, 1.0))
	var carrots: Array = []
	for i in 6:
		carrots.append(Garden.plant("carrot", 0, 0.7, 0.6))
	world.base.load_state([
		[1, BeeHouse.KIND, Vector3i.ZERO, 0, SPOT, 0.0, house],
		[2, "planter", Vector3i.ZERO, 0, SPOT + Vector3(-2.6, 0, 0.6), 0.0, {"plots": plots, "moisture": 0.7, "rich": 0}],
		[3, "flower_bed", Vector3i.ZERO, 0, SPOT + Vector3(2.4, 0, 0.9), 0.3, {}],
		[4, "pot", Vector3i.ZERO, 0, SPOT + Vector3(-0.9, 0, 1.4), 0.0, {"flower": "sunflower"}],
		[5, "pot", Vector3i.ZERO, 0, SPOT + Vector3(1.0, 0, 1.5), 0.0, {"flower": "lavender"}],
		[6, "planter", Vector3i.ZERO, 0, SPOT + Vector3(0.2, 0, -3.2), 0.0, {"plots": carrots, "moisture": 0.7, "rich": 0}],
	])
	await get_tree().physics_frame
	world.base.animals._bees(world.base.pieces[1])
	me().teleport(SPOT + Vector3(0, 0, 9))
	Controls.clean = true
	cam.make_current()
	_pose(SPOT + Vector3(1.3, 1.9, 4.2), SPOT + Vector3(-0.2, 0.7, 0), 52.0)
	await wait(1.2)
	world.base.animals.refresh_view(cam.global_position)
	await wait(0.3)
	await _snap("bee-house")
	_pose(SPOT + Vector3(0.35, 0.75, 1.35), SPOT + Vector3(0, 0.5, 0.3), 40.0)
	await wait(0.3)
	await _snap("bee-house-door")


func _honey_jars() -> void:
	Clock.now = Clock.DAY * 0.22
	world.base.load_state([])
	var row := Node3D.new()
	world.add_child(row)
	var names: Array = Honey.kinds() + [BeeWear.FOLDED]
	for i in names.size():
		var mesh := Items.mesh_of(names[i])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = Scenery.material()
		var box := mesh.get_aabb()
		var fit := 0.3 / maxf(box.get_longest_axis_size(), 0.01)
		mi.scale = Vector3.ONE * fit
		mi.rotation.y = -0.2
		mi.position = SPOT + Vector3(-1.05 + i * 0.35, 0.02 - box.position.y * fit, 0) - Basis(Vector3.UP, -0.2) * Vector3(box.get_center().x, 0, box.get_center().z) * fit
		row.add_child(mi)
	me().teleport(SPOT + Vector3(0, 0, 8))
	Controls.clean = true
	cam.make_current()
	_pose(SPOT + Vector3(0, 0.75, 1.65), SPOT + Vector3(0, 0.12, 0), 52.0)
	await wait(0.3)
	await _snap("honey-jars")
	row.queue_free()


func _bee_on_hat() -> void:
	Clock.now = Clock.DAY * 0.3
	world.base.load_state([])
	me().teleport(SPOT + Vector3(0, 0, 9))
	Controls.clean = true
	var c := _suited("cat", "chubby", SPOT, 0.35)
	await get_tree().process_frame
	BeeWear.rest_on(c, Clock.now - 3.0)
	cam.make_current()
	_pose(SPOT + Vector3(0.5, 1.75, 1.75), SPOT + Vector3(0, 1.3, 0), 40.0)
	await wait(0.5)
	await _snap("bee-on-hat")
	c.queue_free()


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
