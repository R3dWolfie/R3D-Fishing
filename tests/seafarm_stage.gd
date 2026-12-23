extends Bot
## tools/shots.sh /folder seafarm[:name,name]: the sea farm on the shelf south of home,
## its crops step by step, one that droops, the animals, a shelf garden in a pod, wild
## barley, kelp over a fire and the dishes, with the words on screen where that matters.

const SCENES := ["farm", "crops", "kelp", "planter", "droop", "ropes", "pen", "snail", "shelf", "light", "wild", "words-bed", "words-pen", "words-place", "words-fire", "dishes", "items", "ideas", "shop", "build", "slope"]
var out := ""
var only := ""
var shot := Camera3D.new()
var lamp := OmniLight3D.new()
var spot := Vector3.ZERO
var words := false
var extra: Array[Node] = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if out.is_empty():
		get_tree().quit(1)
		return
	seed(7)
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.pixels = 0
	main._fit_pixels()
	get_viewport().msaa_3d = Viewport.MSAA_2X
	Settings.now.shake = 0.0
	Settings.now.shadows = 1
	Net.play_solo()
	for rule: Array in [["scary", false], ["hunger", 0.0], ["thirst", 0.0], ["free_ideas", true]]:
		Net.set_rule(rule[0], rule[1])
	world.lurker.set_physics_process(false)
	Clock.now = Clock.DAY * 9.33
	await wait(0.3)
	world.add_child(shot)
	shot.far = 400.0
	lamp.light_color = Color("fff1cf")
	lamp.omni_range = 9.0
	lamp.light_energy = 0.7
	lamp.position = Vector3(1.0, 1.2, 0.4)
	shot.add_child(lamp)
	spot = _flat(-6.0, -9.0)
	print("SPOT  ", spot)
	for scene: String in SCENES:
		if only and scene not in only.split(","):
			continue
		words = scene.begins_with("words")
		if Clock.part() > 0.4 or Clock.part() < 0.3:
			world.clock._set_now.rpc(Clock.DAY * 9.33)
		main.hud.panels.close()
		me().hold("rod")
		main.hud._root.visible = words
		main.hud.set_process(words)
		Controls.clean = not words
		lamp.show()
		if not words:
			me().hide()
			shot.make_current()
		await call("_" + scene.replace("-", "_"))
		await _snap(scene)
		press("reel", false)
	Net.leave()
	await get_tree().process_frame
	finish()


func _snap(scene: String) -> void:
	for f in 5:
		await RenderingServer.frame_post_draw
	var path := out.path_join(scene + ".png")
	for n in extra:
		n.queue_free()
	extra.clear()
	print("PICTURE  %s (%s)" % [path, error_string(get_viewport().get_texture().get_image().save_png(path))])


## The flattest open patch of sea floor on the Kelp Shelf between two depths.
func _flat(high: float, low: float) -> Vector3:
	var best := Vector3(10, -8, 110)
	var least := INF
	for x in range(-50, 80, 3):
		for z in range(70, 215, 3):
			var y := world.terrain.height(x, z)
			if y > high or y < low:
				continue
			var rough := 0.0
			for dx in range(-7, 8, 2):
				for dz in range(-7, 8, 2):
					rough += absf(world.terrain.height(x + dx, z + dz) - y)
			if rough < least and not world.harvest.covers(Vector3(x, y, z), 5.0) and not world.reef.blocks_build(Vector3(x, y, z), Vector3(9, 2, 9), 0.0):
				least = rough
				best = Vector3(x, y, z)
	return best


## A pod's own room is not ours to clear (the rooms do that), so its pictures stand where nothing grows.
func _bare() -> void:
	var middle := spot
	for x in range(-60, 90, 3):
		for z in range(60, 215, 3):
			var at := Vector3(x, world.terrain.height(x, z), z)
			if at.y > -6.0 or at.y < -9.5 or world.terrain.slope(x, z) > 0.12:
				continue
			var free := true
			for f: Array in world.scenery.sea_fields:
				free = free and not f[1].any(func(t: Transform3D) -> bool: return absf(t.origin.x - x - 1.5) < 5.5 and absf(t.origin.z - z) < 4.0)
			if free:
				spot = at
				return
	spot = middle


func _on_floor(x: float, z: float) -> Vector3:
	var at := spot + Vector3(x, 0, z)
	at.y = world.terrain.height(at.x, at.z)
	return at


static func row(id: int, kind: String, at: Vector3, data := {}, yaw := 0.0) -> Array:
	return [id, kind, Vector3i.ZERO, 0, at, yaw, data]


static func bed(crops: Array, grown: Array, extra := {}) -> Dictionary:
	var plots: Array = []
	for i in crops.size():
		plots.append(Garden.empty() if str(crops[i]).is_empty() else Garden.plant(crops[i], 0, grown[i % grown.size()], grown[i % grown.size()] * 0.9))
	var d := {"plots": plots, "moisture": 0.6, "rich": 0, "garden_turn": 1 << 40}
	d.merge(extra, true)
	return d


func _look(at: Vector3, to: Vector3, fov := 60.0) -> void:
	shot.position = at
	shot.look_at(to)
	shot.fov = fov
	me().set_physics_process(false)
	me().global_position = at + Vector3(0, -1.35, 0)
	me().under = true
	await wait(0.7)


func _farm_rows() -> Array:
	var now := Clock.now
	return [
		row(1, "reef_planter", _on_floor(-2.6, -0.4), bed(["noodle_kelp", "noodle_kelp", "noodle_kelp", "noodle_kelp", "noodle_kelp", "noodle_kelp"], [1.0, 1.0, 0.9, 1.0, 0.8, 1.0], {"rich": 3}), 0.25),
		row(2, "reef_planter", _on_floor(0.4, 0.5), bed(["sea_grapes", "sea_grapes", "noodle_kelp", "sea_grapes", "sea_grapes", "sea_grapes"], [1.0, 0.6, 0.4, 1.0, 1.0, 1.0]), -0.15),
		row(3, "mussel_rope", _on_floor(-3.0, -2.9), {"out": {"mussel": 6, "sea_pearl": 1}}, 0.2),
		row(4, "fish_pen", _on_floor(3.9, -2.9), {"fish": [{"id": 1, "species": 0, "weight": 0.4}, {"id": 2, "species": 1, "weight": 1.4}, {"id": 3, "species": 1, "weight": 2.0}, {"id": 4, "species": 2, "weight": 3.0}, {"id": 5, "species": 7, "weight": 1.4}], "fed": SeaAnimals.today(), "fed_at": now - 4.0, "out": {"roe": 5}}),
		row(5, "reef_planter", _on_floor(3.3, 1.0), bed(["pearl_barley", "", "sea_grapes", "pearl_barley", "pearl_barley", ""], [0.8, 1.0, 1.0]), 0.35),
		row(7, "clam_light", _on_floor(1.8, 1.7), {}, 0.5),
		row(8, "clam_light", _on_floor(-1.3, 1.9), {}, -0.4),
	]


func _farm() -> void:
	world.base.load_state(_farm_rows())
	await _look(spot + Vector3(0.4, 2.5, 5.2), spot + Vector3(0.4, 0.55, -1.2), 66.0)


func _crops() -> void:
	var rows: Array = []
	var kinds := SeaCrops.CROPS.keys()
	for i in kinds.size():
		rows.append(row(i + 1, "reef_planter", _on_floor(-2.4 + 2.4 * i, 0), bed([kinds[i], kinds[i], kinds[i], kinds[i], kinds[i], kinds[i]], [0.1, 0.3, 0.6, 1.0, 1.0, 0.85]), PI))
	world.base.load_state(rows)
	await _look(spot + Vector3(0, 1.9, 3.5), spot + Vector3(0, 0.6, 0), 68.0)


func _kelp() -> void:
	world.base.load_state([row(1, "reef_planter", _on_floor(0, 0), bed(["noodle_kelp", "noodle_kelp", "noodle_kelp", "noodle_kelp", "noodle_kelp", "noodle_kelp"], [1.0]), 0.2)])
	await _look(spot + Vector3(0.6, 1.2, 2.7), spot + Vector3(0, 0.75, 0), 55.0)


func _planter() -> void:
	world.base.load_state([row(1, "reef_planter", _on_floor(0, 0), bed(["sea_grapes", "", "noodle_kelp", "sea_grapes", "sea_grapes", ""], [1.0, 1.0, 0.55], {"rich": 2}), 0.0)])
	await _look(spot + Vector3(0.3, 1.5, 2.1), spot + Vector3(0.05, 0.4, 0), 55.0)


## The same two crops in the sun and in the dark, side by side: which one hangs its head?
func _droop() -> void:
	var rows: Array = [row(1, "reef_planter", _on_floor(0, 0), bed(["noodle_kelp", "pearl_barley", "noodle_kelp", "pearl_barley", "noodle_kelp", "pearl_barley"], [0.85]), 0.0)]
	world.base.load_state(rows)
	await _look(spot + Vector3(0.3, 1.4, 2.5), spot + Vector3(0, 0.55, 0), 55.0)


func _ropes() -> void:
	world.base.load_state([row(1, "mussel_rope", _on_floor(-1.3, 0), {"out": {"mussel": 6, "sea_pearl": 1}}, 0.2), row(2, "mussel_rope", _on_floor(1.4, -0.5), {"out": {"mussel": 2}}, -0.2)])
	await _look(spot + Vector3(0, 1.4, 3.9), spot + Vector3(0, 1.0, 0), 58.0)


func _pen() -> void:
	world.base.load_state([_farm_rows()[3]])
	var at := _on_floor(3.9, -2.9)
	await _look(at + Vector3(-1.2, 2.5, 4.2), at + Vector3(0, 0.55, 0), 58.0)


func _pod_rows() -> Array:
	var cell := Pieces.cell_of(spot + Vector3(0, 1.6, 0))
	var floor_ := Pieces.center(cell)
	return [
		[1, "pod", cell, 0, Vector3.ZERO, 0.0, {}],
		[2, "pod", cell + Vector3i(1, 0, 0), 0, Vector3.ZERO, 0.0, {}],
		row(3, "grow_shelf", floor_ + Vector3(-0.2, 0, 1.05), bed(["tomato", "carrot", "pea", "daisy", "radish", "potato"], [1.0, 1.0, 0.8, 1.0, 1.0, 0.7]), PI),
		row(4, "snail_house", floor_ + Vector3(-1.0, 0, -1.0), {}, 0.6),
		row(5, "spark_jar", floor_ + Vector3(1.6, 0, 1.0), {"sparks": 170.0}),
		row(6, "water_tank", floor_ + Vector3(3.2, 0, 0.6), {"water": 60}, PI),
	]


func _shelf() -> void:
	lamp.hide()
	var farm := spot
	_bare()
	world.base.load_state(_pod_rows())
	await wait(1.4)
	var at := Pieces.center(Pieces.cell_of(spot + Vector3(0, 1.6, 0)))
	await _look(at + Vector3(1.0, 1.55, -1.2), at + Vector3(-0.35, 1.0, 1.05), 68.0)
	spot = farm


func _snail() -> void:
	lamp.hide()
	var farm := spot
	_bare()
	world.base.load_state(_pod_rows())
	await wait(1.8)
	var at := Pieces.center(Pieces.cell_of(spot + Vector3(0, 1.6, 0)))
	await _look(at + Vector3(0.7, 1.5, 0.35), at + Vector3(-1.4, 1.15, -0.5), 68.0)
	spot = farm


func _light() -> void:
	world.clock._set_now.rpc(Clock.DAY * 9.86)
	await wait(1.0)
	world.base.load_state(_farm_rows())
	await _look(spot + Vector3(-0.6, 1.5, 4.6), spot + Vector3(0.1, 0.4, 0), 60.0)


func _wild_at(kind: String) -> Vector3:
	var h := world.harvest
	var n := h.kinds.find(kind)
	print("NOTE  %s x%d, first at %s" % [kind, Array(h.kinds).count(kind), h.spots[n] if n >= 0 else Vector3.INF])
	return h.spots[n]


func _wild() -> void:
	world.base.load_state([])
	var at := _wild_at(SeaCrops.WILD_BARLEY)
	await _look(at + Vector3(0.6, 1.1, 2.4), at + Vector3(0, 0.45, 0), 55.0)


## Stands the player somewhere for real and lets the hands say what they say.
func _stand(at: Vector3, to: Vector3, hold := "") -> void:
	me().show()
	me().camera.make_current()
	me().set_physics_process(true)
	me().teleport(at)
	if hold:
		me().hold_item(hold)
	for i in 14:
		face(to)
		me().velocity = Vector3.ZERO
		await get_tree().physics_frame
	await wait(0.4)
	print("PROMPT  ", me().hands.prompt.replace("\n", " / "), "  KEYS  ", me().hands.keys)


func _words_bed() -> void:
	world.base.load_state(_farm_rows())
	Save.give({"seed_pearl_barley": 4})
	var p: Base.Piece = world.base.pieces[5]
	await _stand(p.pos + Vector3(0.1, 0.6, 1.7), Garden.at(p, 1), "seed_pearl_barley")


func _words_pen() -> void:
	var rows := _farm_rows()
	rows[3][6].erase("out")
	rows[3][6].fed = 2
	world.base.load_state(rows)
	Save.give({"weed": 3})
	Save.bag = [{"species": 1, "weight": 1.2, "value": 14}, {"species": 0, "weight": 0.3, "value": 6}]
	var p: Base.Piece = world.base.pieces[4]
	await _stand(p.pos + Vector3(-0.3, 1.0, 2.9), p.pos + Vector3(-0.1, 0.7, 1.4), "weed")


func _words_fire() -> void:
	var at := world.scenery.shop_spot
	var least := INF
	for x in range(-20, 21):
		for z in range(-20, 21):
			var here := world.scenery.shop_spot + Vector3(x, 0, z)
			here.y = world.terrain.height(here.x, here.z)
			if here.y > 1.0 and Vector2(x, z).length() > 9.0 and world.terrain.slope(here.x, here.z) < least and not world.harvest.covers(here, 3.0):
				least = world.terrain.slope(here.x, here.z)
				at = here
	world.base.load_state([row(1, "campfire", at)])
	Save.give({"noodle_kelp": 3})
	await _stand(at + Vector3(0.2, 0.1, 1.9), at + Vector3(0, 0.55, 0), "noodle_kelp")
	press("reel")
	await until(func() -> bool: return me().hands.prompt == "Ready", 6.0)
	print("PROMPT  ", me().hands.prompt, "  KEYS  ", me().hands.keys)


func _words_place() -> void:
	world.base.load_state([])
	Save.tools = ["rod", "hammer"]
	Save.give({"stone": 12, "sand": 8})
	me().hold("hammer")
	me().hands.builder.choose("reef_planter")
	await _stand(spot + Vector3(0, 1.0, 2.6), spot + Vector3(0, 0.1, 0))


func _table(meshes: Array, wide: int, gap: float, size: float) -> void:
	world.base.load_state([])
	var at := Vector3(0, 60, 0)
	var holder := Node3D.new()
	world.add_child(holder)
	holder.position = at
	var rows := ceili(meshes.size() / float(wide))
	for i in meshes.size():
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[i]
		mi.material_override = SeaFarmLooks.material(SeaFarmLooks.Mode.STILL)
		mi.scale = Vector3.ONE * size
		mi.position = Vector3((i % wide - (wide - 1) * 0.5) * gap, 0, (i / wide - (rows - 1) * 0.5) * gap)
		holder.add_child(mi)
	# On a board, so nothing seems to hang in the air.
	var k := MeshKit.new()
	Homely._soft(k, Vector3(0, -0.09, 0), Vector3(wide * gap + 0.25, 0.12, rows * gap + 0.35), 0.05, Pieces.WOOD)
	for i in 3:
		Homely._soft(k, Vector3(0, -0.028, (i - 1) * (rows * gap) / 3.0), Vector3(wide * gap + 0.1, 0.02, rows * gap / 3.0), 0.009, Pieces.PALE.darkened(0.06 * (i % 2)))
	var board := MeshInstance3D.new()
	board.mesh = k.commit()
	board.material_override = SeaFarmLooks.material(SeaFarmLooks.Mode.STILL)
	holder.add_child(board)
	extra.append(holder)
	lamp.hide()
	world.clock._set_now.rpc(Clock.DAY * 9.63)         # low sun, so pale food keeps its colour
	await wait(0.6)
	await _look(at + Vector3(0, 0.62 * wide * gap, 0.62 * wide * gap), at, 50.0)


func _dishes() -> void:
	var meshes: Array = []
	for id: String in ["grape_prawns", "roe_barley", "reef_pot"]:
		meshes.append(DishLooks.mesh(id))
	meshes.push_front(Items.mesh_of("kelp_noodles"))
	await _table(meshes, 4, 1.1, 1.0)


func _items() -> void:
	var meshes: Array = []
	for id: String in SeaFarmLooks.ITEMS:
		meshes.append(Items.mesh_of(id))
	await _table(meshes, 4, 1.25, 1.0)


## Everything on the steepest ground it may stand on: nothing may float or sink.
func _slope() -> void:
	var at := spot
	for x in range(-60, 90, 3):
		for z in range(70, 215, 3):
			var y := world.terrain.height(x, z)
			var steep := world.terrain.slope(x, z)
			if y < -5.0 and y > -12.0 and steep > 0.2 and steep < 0.28 and world.terrain.slope(x + 4, z) > 0.18 and world.terrain.slope(x - 4, z) > 0.18:
				at = Vector3(x, y, z)
	var farm := spot
	spot = at
	var rows := _farm_rows()
	world.base.load_state(rows)
	await _look(_on_floor(0.4, 6.4) + Vector3(0, 2.2, 0), _on_floor(0.2, -1.2) + Vector3(0, 0.4, 0), 66.0)
	spot = farm


func _windows() -> void:
	main.hud._root.show()
	main.hud.set_process(true)
	me().show()
	me().camera.make_current()


func _shop() -> void:
	_windows()
	Save.money = 200
	me().teleport(world.scenery.shop_spot + Vector3(0, 0.1, 0))
	await wait(0.3)
	main.hud.panels.open("shop")
	await wait(0.5)
	var lists: Array = main.hud.panels.find_children("*", "ScrollContainer", true, false)
	if not lists.is_empty():
		lists[-1].scroll_vertical = 520
	await wait(0.3)


func _build() -> void:
	_windows()
	Save.tools = ["rod", "hammer"]
	me().hold("hammer")
	main.hud.panels.tab = "Garden"
	main.hud.panels.open("build")
	await wait(0.6)
	var lists: Array = main.hud.panels.find_children("*", "ScrollContainer", true, false)
	if not lists.is_empty():
		lists[-1].scroll_vertical = 100000
	await wait(0.5)


func _ideas() -> void:
	_windows()
	Net.set_rule("free_ideas", false)
	Save.money = 500
	main.hud.panels.open_idea("sea_beds")
	await wait(0.4)
	var scroll: ScrollContainer = main.hud.panels._scroll
	if scroll != null:
		scroll.scroll_vertical = 640
	await wait(0.4)
	Net.set_rule("free_ideas", true)
