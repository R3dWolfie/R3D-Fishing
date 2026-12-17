extends Bot
## Pictures for docs/shiplooks: a fleet of dressed Acorns, Walnuts, figureheads close up, and the dock page.

const SEA := Vector3(30, 0, -104)

var _folder := ""
var _group := ""
var _cam := Camera3D.new()
var _next := 100


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			_group = arg.trim_prefix("--only=")
	if _folder.is_empty():
		get_tree().quit(1)
		return
	seed(41)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 1
	get_window().content_scale_size = Vector2i(900, 600)
	Net.play_solo()
	await wait(0.1)
	Net.set_rule("free_building", true)
	Net.set_rule("rain", 0)
	world.lurker.set_physics_process(false)
	world.add_child(_cam)
	_cam.far = 900.0
	_cam.make_current()
	me().set_physics_process(false)
	me().hands.set_physics_process(false)
	Controls.clean = true
	Clock.now = Clock.DAY * 0.36
	for group: String in ["fleet", "walnuts", "bows", "sails", "window", "leaves"]:
		if _group.is_empty() or _group == group:
			await call("_" + group)
	Net.leave()
	await get_tree().process_frame
	finish()


func _ship(kind: String, at: Vector3, yaw: float, looks: Dictionary, title := "") -> Ship:
	_next += 1
	var ship := world.shipyard._new_ship(_next, Vector3(at.x, Ocean.height(at.x, at.z) - (Ship.FLOAT_SET if kind == Ship.WALNUT else 0.0), at.z), yaw, kind)
	ship.looks = ShipLooks.tidy(kind, looks)
	ship.title = title if title else ship.spec.name
	ship.look_finished()
	return ship


func _clear() -> void:
	for ship: Ship in world.shipyard.ships.values():
		ship.queue_free()
	world.shipyard.ships.clear()
	await get_tree().process_frame


## Nine Acorns, each dressed its own way, bows towards us.
func _fleet() -> void:
	var looks: Array[Dictionary] = [
		{"hull": 11, "trim": 18, "pattern": 1, "leaf": 0, "leaf_tint": 0, "figure": 1, "flag": 1, "flag_main": 6, "flag_trim": 1, "flowers": 1, "cushions": 7},
		{"hull": 5, "trim": 1, "pattern": 2, "leaf": 1, "leaf_tint": 3, "figure": 4, "flag": 3, "flag_main": 13, "flag_trim": 18, "bunting": 1, "lantern": 1},
		{"hull": 13, "trim": 2, "pattern": 3, "leaf": 2, "leaf_tint": 2, "figure": 2, "flag": 4, "flag_main": 12, "flag_trim": 2, "bell": 1, "cushions": 5},
		{"hull": 10, "trim": 18, "pattern": 5, "leaf": 4, "leaf_tint": 1, "figure": 6, "flag": 2, "flag_main": 9, "flag_trim": 1, "flowers": 1, "lantern": 2},
		{"hull": 2, "trim": 16, "pattern": 6, "leaf": 3, "leaf_tint": 3, "figure": 3, "flag": 5, "flag_main": 11, "flag_trim": 1, "bunting": 1, "cushions": 13},
		{"hull": 7, "trim": 18, "pattern": 4, "leaf": 5, "leaf_tint": 0, "figure": 5, "flag": 0, "flag_main": 14, "flag_trim": 18, "bell": 1, "lantern": 3},
		{"hull": 17, "trim": 2, "pattern": 5, "leaf": 0, "leaf_tint": 4, "figure": 6, "flag": 4, "flag_main": 2, "flag_trim": 17, "bunting": 1, "flowers": 1},
		{"hull": 15, "trim": 4, "pattern": 1, "leaf": 2, "leaf_tint": 3, "figure": 4, "flag": 3, "flag_main": 5, "flag_trim": 18, "cushions": 11},
		{},
	]
	for i in looks.size():
		var front := i < 5
		var at := SEA + (Vector3(-8.8 + i * 4.4, 0, 0) if front else Vector3(-6.6 + (i - 5) * 4.4, 0, -4.8))
		_ship(Ship.ACORN, at, PI + 0.35 - 0.08 * i, looks[i])
	_pose(SEA + Vector3(0.6, 4.6, 14.6), SEA + Vector3(0.6, 1.55, -2.2), 52)
	await wait(1.2)
	await _snap("fleet")
	_pose(SEA + Vector3(-5.4, 2.2, 6.2), SEA + Vector3(-5.5, 1.2, -0.5), 46)
	await wait(0.3)
	await _snap("fleet_close")
	await _clear()


func _walnuts() -> void:
	var looks: Array[Dictionary] = [
		{"hull": 11, "trim": 1, "pattern": 2, "porthole": 3, "fins": 2, "periscope": 1, "nose": 1},
		{"hull": 5, "trim": 2, "pattern": 4, "porthole": 16, "fins": 13, "periscope": 2, "nose": 3},
		{"hull": 13, "trim": 18, "pattern": 1, "porthole": 3, "fins": 6, "periscope": 3, "nose": 2},
		{"hull": 9, "trim": 2, "pattern": 5, "porthole": 1, "fins": 10, "periscope": 4, "nose": 1},
		{"hull": 2, "trim": 16, "pattern": 6, "porthole": 17, "fins": 12, "periscope": 2},
		{},
	]
	# Held up as if on their docks' lifts, so the shells show.
	for i in looks.size():
		var at := SEA + Vector3(-7.0 + i * 2.8, 0, -1.2 * (i % 2))
		var ship := _ship(Ship.WALNUT, at, PI + 0.5 - 0.14 * i, looks[i])
		ship.berth = Ship.Berth.HELD
		ship.global_position.y = Ocean.height(at.x, at.z) + 0.62
	_pose(SEA + Vector3(0.0, 2.6, 9.0), SEA + Vector3(0, 0.6, -0.6), 52)
	await wait(1.2)
	await _snap("walnuts")
	await _clear()


func _bows() -> void:
	for i in 6:
		var at := SEA + Vector3(-7.0 + i * 2.8, 0, 0)
		_ship(Ship.ACORN, at, PI + 0.3, {"figure": i + 1, "hull": [11, 5, 13, 10, 2, 7][i], "trim": 18, "pattern": [1, 2, 3, 5, 6, 4][i], "lantern": i % 4})
	_pose(SEA + Vector3(0.6, 1.5, 8.4), SEA + Vector3(0.6, 0.8, -0.4), 64)
	await wait(1.0)
	await _snap("bows")
	await _clear()


func _sails() -> void:
	for i in 6:
		var at := SEA + Vector3(-8.75 + i * 3.5, 0, 0)
		_ship(Ship.ACORN, at, PI, {"leaf": i, "leaf_tint": [0, 3, 2, 3, 1, 4][i]})
	_pose(SEA + Vector3(0, 3.0, 14.5), SEA + Vector3(0, 2.0, 0), 50)
	await wait(1.0)
	await _snap("sails")
	await _clear()


## Oak, maple and fern close up: from in front, from the side, and from the helm.
func _leaves() -> void:
	for leaf: Array in [[2, "maple", 2], [1, "oak", 1], [5, "fern", 0]]:
		var ship := _ship(Ship.ACORN, SEA, 0.0, {"leaf": leaf[0], "leaf_tint": leaf[2], "hull": 13, "trim": 18})
		await wait(0.6)
		var views := {"front": [Vector3(0.6, 2.4, -7.4), Vector3(0, 2.3, -0.9), 48.0], "side": [Vector3(7.2, 2.2, -1.2), Vector3(0, 2.1, -0.7), 46.0], "helm": [Vector3(0, 1.22, 1.02), Vector3(0, 2.45, -0.9), 74.0]}
		for view: String in views:
			var pose: Array = views[view]
			_pose(ship.global_transform * pose[0], ship.global_transform * pose[1], pose[2])
			await wait(0.15)
			await _snap("leaf_%s_%s" % [leaf[1], view])
		await _clear()


func _window() -> void:
	for kind: String in [Ship.ACORN, Ship.WALNUT]:
		var slip := kind == Ship.ACORN
		var cell := Vector3i(-1, 0, -17) if slip else Vector3i(1, 0, -18)
		me().teleport(Vector3(-0.6 if slip else 0.67, 1.34, -51 if slip else -54))
		await wait(0.2)
		var why := world.base.build(ShipDock.SLIP if slip else ShipDock.HOUSE, cell, 0 if slip else 2, Vector3.ZERO, 0.0)
		await wait(0.25)
		var dock := world.base.piece_in(Base.key(cell, 1))
		check(why.is_empty() and dock != null, "a dock for the %s (%s)" % [kind, why])
		if dock == null:
			continue
		world.shipyard.buy(dock.id, "build", {})
		await wait(0.25)
		var ship := world.shipyard.moored(dock.id)
		if ship == null:
			check(false, "a ship in the dock")
			continue
		ship.build_left = 0.05
		await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 3.0)
		ship.title = "The Long Marmalade Dream" if slip else "Pip"
		ship.looks = ShipLooks.tidy(kind, {"hull": 11, "trim": 18, "pattern": 2, "figure": 1, "leaf": 2, "leaf_tint": 3, "flag": 4, "bunting": 1} if slip else {"hull": 5, "trim": 1, "pattern": 5, "periscope": 2, "nose": 2})
		ship.look_finished()
		Save.give({"paint_pot": 3, "figure_duck": 1, "figure_cat": 1, "fibre": 20, "copper": 5, "glass": 3})
		main.hud.panels.open("ship_looks", dock.id)
		await wait(0.8)
		await _snap("window_" + kind)
		main.hud.panels.close()
		await wait(0.1)


func _pose(at: Vector3, target: Vector3, fov: float) -> void:
	_cam.global_position = at
	_cam.look_at(target)
	_cam.fov = fov
	_cam.reset_physics_interpolation()
	me().teleport(at - Vector3.UP * Player.EYE)


func _snap(label: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := _folder.path_join(label + ".webp")
	var result := image.save_webp(path, false, 0.9)
	check(result == OK and image.get_size() == Vector2i(900, 600), "picture %s %s" % [label, image.get_size()])
