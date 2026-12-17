extends Node3D
## Close views use the same dish meshes and world-time poses as play.

var base := Base.new()
var camera := Camera3D.new()
var room := Environment.new()
var key := DirectionalLight3D.new()
var fill := DirectionalLight3D.new()
var _set := Node3D.new()
var _out := ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	if _out.is_empty():
		get_tree().quit(1)
		return
	get_viewport().msaa_3d = Viewport.MSAA_2X
	add_child(base)
	base.set_process(false)
	base.set_physics_process(false)
	base.power.set_process(false)
	base.kitchen.set_process(false)
	add_child(_set)
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.10
	camera.make_current()
	room.background_mode = Environment.BG_COLOR
	room.background_color = Color("95756f")
	room.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	room.ambient_light_color = Color("fff0dc")
	room.ambient_light_energy = 0.53
	var env := WorldEnvironment.new()
	env.environment = room
	add_child(env)
	key.rotation_degrees = Vector3(-44, -28, 0)
	key.light_color = Color("ffe1b9")
	key.light_energy = 0.94
	key.shadow_enabled = true
	add_child(key)
	fill.rotation_degrees = Vector3(-31, 132, 0)
	fill.light_color = Color("cce1ff")
	fill.light_energy = 0.42
	add_child(fill)
	await _room()
	await _board()
	await _flip()
	await _stir()
	await _dinner()
	get_tree().quit()


func _floor(col: Color, wall: bool) -> void:
	var k := MeshKit.new()
	for j in 26:
		var z := -9.0 + j * 0.68
		Homely._soft(k, Vector3(0, -0.12, z), Vector3(23.0, 0.20, 0.674), 0.045, col.lightened(0.037 * (j % 4)))
		for x: float in [-2.03, 0.97, 3.97]:
			var at := Vector3(x + 0.72 * (j % 3), -0.011, z + 0.22)
			k.blob(at, Vector3(0.026, 0.010, 0.024), col.darkened(0.26), 4, 7)
	if wall:
		for i in 17:
			var at := Vector3(-6.25 + i * 0.76, 1.78, -1.28)
			Homely._soft(k, at, Vector3(0.755, 3.55, 0.23), 0.041, Color("aaad91").lightened((i % 4) * 0.045))
		Homely._soft(k, Vector3(0, 0.12, -1.105), Vector3(18.0, 0.19, 0.16), 0.05, Color("eed8b0"))
		Homely._soft(k, Vector3(0, 1.77, -1.14), Vector3(15.0, 0.09, 0.14), 0.039, Color("dbbe98"))
	base._mesh(_set, k.commit())


func _room() -> void:
	Clock.now = 120.4
	_floor(Color("ae7858"), true)
	var stove := _piece("stove", Vector3(0.31, 0, -0.37), -0.11)
	var counter := _piece("kitchen", Vector3(-2.09, 0, -0.48), -0.02)
	var board := _piece("chopping_board", Vector3(-1.56, 0.93, -0.31), -0.07)
	board.data.board = {"id": "carrot", "cuts": 3, "cut_at": 118.9}
	KitchenLooks.dress(base, board)
	_stove(stove, false)
	var table := _piece("dinner_table", Vector3(1.96, 0, 1.31), 0.25)
	table.data.plates = {1: Cookbook.meal("glowcap_omelette", 3), 2: Cookbook.meal("garden_soup", 3), 3: Cookbook.meal("tide_skewers", 2)}
	KitchenLooks.dress(base, table)
	_cup(Vector3(1.78, 0.899, 1.36), Color("ebb985"))
	_cup(Vector3(2.22, 0.899, 1.48), Color("8caaa2"))
	_piece("stool", Vector3(2.7, 0, 2.27), 0.2)
	_piece("stool", Vector3(1.26, 0, 2.40), -0.13)
	var hanging := base._mesh(_set, Homely.sample("wall_shelf"))
	hanging.position = Vector3(-1.93, 0.06, -0.78)
	var pot := base._mesh(_set, Pieces.sample("vase"))
	pot.position = Vector3(-1.49, 1.52, -0.76)
	pot.scale = Vector3.ONE * 0.65
	_herbs(Vector3(-2.34, 1.50, -0.71))
	_herbs(Vector3(1.64, 0, -0.69))
	_mat(Vector3(0, 0, 1.18))
	_window(Vector3(1.83, 2.09, -1.04))
	Homely.dress(base, counter)
	_look(Vector3(0.01, 0.95, 0.38), Vector3(2.01, 2.92, 8.0), 4.28)
	await _photo("clay-kitchen")
	_clear()


func _board() -> void:
	Clock.now = 132.0
	_floor(Color("aa775a"), false)
	var table := _piece("dinner_table", Vector3.ZERO, 0)
	var board := _piece("chopping_board", Vector3(0, Base.top_of(table), 0), -0.08)
	board.data.board = {"id": "carrot", "cuts": 2, "cut_at": 131.65}
	KitchenLooks.dress(base, board)
	_herbs(Vector3(-0.53, 0.884, -0.28), 0.55)
	for i in 3:
		var item: String = ["tomato", "pea", "egg"][i]
		var ingredient := base._mesh(_set, KitchenLooks.ingredient_mesh(item))
		var box := ingredient.mesh.get_aabb()
		var size := (0.22 + 0.023 * i) / box.size.length()
		ingredient.scale = Vector3.ONE * size
		ingredient.position = Vector3(0.28 - i * 0.20, 0.89 + box.size.y * size * 0.48, -0.41 + 0.027 * i) - box.get_center() * size
	_look(Vector3(0, 0.97, -0.05), Vector3(0.55, 1.20, 1.93), 1.28)
	await _photo("chopping-board")
	_clear()


func _flip() -> void:
	Clock.now = 122.34
	_floor(Color("9f735b"), true)
	var stove := _piece("stove", Vector3.ZERO, 0)
	_stove(stove, true)
	_herbs(Vector3(1.38, 0.0, -0.47))
	_look(Vector3(0.02, 0.80, 0.02), Vector3(0.75, 1.92, 4.22), 2.15)
	await _photo("pan-flip")
	_clear()


func _stir() -> void:
	Clock.now = 561.63
	var old_key := key.light_color
	var old_energy := key.light_energy
	var old_ambient := room.ambient_light_color
	key.light_color = Color("f1b587")
	key.light_energy = 0.73
	room.ambient_light_color = Color("c6d1ee")
	_floor(Color("886978"), true)
	var stove := _piece("stove", Vector3.ZERO, -0.11)
	stove.data = {"fire_start": 553.0, "fire_until": 635.0, "card": "glow_tide"}
	stove.data.pot = {"food": [{"id": "catch:lantern_gob", "cut": true}, {"id": "glowcap", "cut": false}],
		"heat": 0.0, "stir_at": Clock.now - 0.10, "spoon_was": -0.95, "spoon": -0.15, "stir_heat": 8.53, "caught": 0.11}
	KitchenLooks.dress(base, stove)
	_window(Vector3(-1.0, 1.57, -1.02))
	_look(Vector3(0.22, 1.20, -0.10), Vector3(0.68, 2.27, 3.12), 1.37)
	await _photo("pot-stir")
	key.light_color = old_key
	key.light_energy = old_energy
	room.ambient_light_color = old_ambient
	_clear()


func _dinner() -> void:
	Clock.now = 142.6
	_floor(Color("bc8862"), false)
	var table := _piece("dinner_table", Vector3.ZERO, 0.0)
	table.data.plates = {0: Cookbook.meal("moon_chowder", 3), 1: Cookbook.meal("tide_skewers", 3), 2: Cookbook.meal("glow_tide", 3), 3: Cookbook.meal("honey_butterbelly", 3)}
	KitchenLooks.dress(base, table)
	_herbs(Vector3(0.05, 0.90, 0.08), 0.42)
	_cup(Vector3(0.38, 0.889, 0.37), Color("ddb375"))
	_cup(Vector3(-0.35, 0.889, -0.33), Color("78a9a2"))
	var k := MeshKit.new()
	for i in 4:
		var a := TAU * i / 4.0
		var at := Vector3(cos(a) * 0.46, 0.913, sin(a) * 0.47)
		at += Vector3(sin(a), 0, -cos(a)) * 0.19
		Homely._soft(k, at, Vector3(0.167, 0.022, 0.109), 0.011, Color("ead3aa"), Basis(Vector3.UP, a))
	base._mesh(_set, k.commit())
	_look(Vector3(0, 0.71, 0), Vector3(1.00, 2.72, 2.4), 2.03)
	await _photo("table-for-four")
	_clear()


func _stove(stove: Base.Piece, flip: bool) -> void:
	stove.data = {"fire_start": 113.0, "fire_until": 153.0, "card": "honey_butterbelly"}
	stove.data.pan = {"food": [{"id": "catch:butterbelly", "cut": true}, {"id": "honey", "cut": false}], "heat": 4.0}
	stove.data.pot = {"food": [{"id": "crab", "cut": true}, {"id": "coconut", "cut": false}],
		"heat": 1.0, "stir_at": Clock.now - 0.16, "spoon": -0.71}
	if flip:
		stove.data.pan.flip_at = 122.0
		stove.data.pan.flip_heat = 4.9
	KitchenLooks.dress(base, stove)


func _piece(kind: String, at: Vector3, yaw: float) -> Base.Piece:
	var p := Base.Piece.new()
	p.kind = kind
	p.id = _set.get_child_count() + 1
	p.pos = at
	p.node = Node3D.new()
	p.node.position = at
	p.node.rotation.y = yaw
	_set.add_child(p.node)
	var body := StaticBody3D.new()
	p.node.add_child(body)
	if kind in Cookbook.PIECES:
		KitchenLooks.furnish(base, p, p.node, body)
	elif kind in Homely.NEW:
		Homely.furnish(base, p, p.node, body)
	else:
		base._mesh(p.node, Pieces.plain(kind))
	return p


func _cup(at: Vector3, color: Color) -> void:
	var k := MeshKit.new()
	KitchenLooks.profile(k, at, [Vector2(0.024, 0.005), Vector2(0.065, 0.012), Vector2(0.082, 0.083),
		Vector2(0.078, 0.115), Vector2(0.071, 0.121), Vector2(0.064, 0.090), Vector2(0.050, 0.035)], color, 1, 14)
	k.blob(at + Vector3.UP * 0.091, Vector3(0.063, 0.011, 0.063), Color("875143"), 5, 13)
	Homely._hoop(k, at + Vector3(0.078, 0.065, 0), 0.037, 0.009, color, Basis(Vector3.RIGHT, PI / 2), 14)
	base._mesh(_set, k.commit())


func _herbs(at: Vector3, size := 1.0) -> void:
	var k := MeshKit.new()
	k.blob(Vector3.UP * 0.11, Vector3(0.139, 0.118, 0.129), Color("cf866c"), 7, 12)
	Homely._hoop(k, Vector3.UP * 0.19, 0.113, 0.017, Color("f0b187"))
	for i in 8:
		var a := i * 2.4
		var tip := Vector3(cos(a) * 0.15, 0.29 + (i % 4) * 0.035, sin(a) * 0.135)
		k.rod(Vector3(0, 0.165, 0), tip, 0.013, 0.006, 6, Color("78925e"))
		k.blob(tip, Vector3(0.043, 0.087, 0.041), Color("8cab73").lightened(0.08 * (i % 3)), 5, 8)
	var mi := base._mesh(_set, k.commit())
	mi.position = at
	mi.scale = Vector3.ONE * size


func _window(at: Vector3) -> void:
	var k := MeshKit.new()
	var turn := Basis(Vector3.RIGHT, PI / 2.0)
	k.rod(at, at + Vector3.BACK * 0.025, 0.57, 0.56, 28, Color("9bbdc2"))
	k.blob(at + Vector3(-0.19, 0.14, 0.029), Vector3(0.23, 0.051, 0.013), Color("d8ddd0"), 5, 16)
	k.blob(at + Vector3(0.23, -0.05, 0.029), Vector3(0.19, 0.037, 0.012), Color("bbd4d1"), 5, 16)
	for j in 4:
		var y := -0.14 - j * 0.083
		var side := sqrt(0.55 * 0.55 - y * y) - 0.018
		Homely._path(k, [at + Vector3(-side, y + 0.015, 0.046), at + Vector3(-side * 0.42, y - 0.005, 0.052),
			at + Vector3(side * 0.38, y + 0.014, 0.047), at + Vector3(side, y, 0.040)], 0.022, Color("6d9faa").lightened(j * 0.05))
	Homely._hoop(k, at + Vector3.BACK * 0.054, 0.57, 0.065, Color("e8c28d"), turn, 28)
	Homely._hoop(k, at + Vector3.BACK * 0.087, 0.518, 0.021, Color("ae7961"), turn, 28)
	Homely._soft(k, at + Vector3(0, -0.536, 0.070), Vector3(1.33, 0.083, 0.225), 0.038, Color("d7a878"))
	base._mesh(_set, k.commit())


func _mat(at: Vector3) -> void:
	var k := MeshKit.new()
	Homely._soft(k, at, Vector3(1.54, 0.035, 0.81), 0.016, Color("ca8e77"))
	for i in 14:
		var z := -0.37 + i * 0.056
		k.rod(at + Vector3(-0.75, 0.017, z), at + Vector3(0.75, 0.017, z), 0.004, 0.004, 5, Color("e6ae91"))
	base._mesh(_set, k.commit())


func _look(at: Vector3, offset: Vector3, size: float) -> void:
	camera.position = at + offset
	camera.size = size
	camera.look_at(at)


func _photo(name: String) -> void:
	KitchenLooks.time()
	for i in 7:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(name + ".webp")
	var result := img.save_webp(path, true, 0.93)
	print("PICTURE  %s (%s)" % [path, error_string(result)])
	if result != OK:
		get_tree().quit(1)


func _clear() -> void:
	for node in _set.get_children():
		_set.remove_child(node)
		node.queue_free()
	base.kitchen.stoves.clear()
	base.kitchen.boards.clear()
