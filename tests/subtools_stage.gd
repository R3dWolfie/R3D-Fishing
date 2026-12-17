extends Bot
## Pictures of the Walnut's tools at work, for docs/subtools.

const VIEWS := ["arm", "drill", "bowl", "cabin", "dock"]
var out := ""
var only := ""
var shot := Camera3D.new()
var ship: Ship
var house: Base.Piece


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if out.is_empty():
		get_tree().quit(1)
		return
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.pixels = 0
	main._fit_pixels()
	get_viewport().msaa_3d = Viewport.MSAA_2X
	Settings.now.shake = 0.0
	Settings.now.shadows = 1
	Net.play_solo()
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("free_building", true)
	world.lurker.set_physics_process(false)
	world.clock.set_process(false)
	world.shoal.set_physics_process(false)
	Clock.now = Clock.DAY * 0.45
	await wait(0.3)
	var yard := world.shipyard
	me().teleport(Vector3(0.67, 1.34, -54))
	world.base.build(ShipDock.HOUSE, Vector3i(1, 0, -18), 2, Vector3.ZERO, 0.0)
	await wait(0.2)
	house = world.base.piece_in(Base.key(Vector3i(1, 0, -18), 1))
	yard.buy(house.id, "build", {})
	await wait(0.2)
	ship = yard.moored(house.id)
	ship.build_left = 0.05
	await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 3.0)
	for tool: String in SubTools.KINDS:
		ship.set(tool, true)
	ship.paint = 1
	ship.lamp = true
	ship.look_finished()
	world.add_child(shot)
	shot.far = 400.0
	for view: String in VIEWS:
		if only and view not in only.split(","):
			continue
		me().hide()
		main.hud.set_process(false)
		main.hud._root.hide()
		Controls.clean = true
		shot.make_current()
		match view:
			"arm": await _arm()
			"drill": await _drill()
			"bowl": await _bowl()
			"cabin": await _cabin()
			"dock": await _dock()
		for f in 4:
			await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		var path := out.path_join(view + ".webp")
		var err := picture.save_webp(path, true, 0.92)
		print("PICTURE  %s (%s)" % [path, error_string(err)])
		if err != OK:
			get_tree().quit(1)
			return
	Net.leave()
	finish()


func _node(kinds: Array) -> int:
	var h := world.harvest
	var best := -1
	var near := INF
	for i in h.spots.size():
		var at := h.middle(i)
		if not h.is_there(i) or not h.kinds[i] in kinds or not world.base.is_wet(at + Vector3.UP * 1.4) or at.y > -4.0 or world.caves.is_inside(at + Vector3.UP):
			continue
		var d := Vector2(at.x, at.z).length()
		if d < near:
			near = d
			best = i
	return best


func _set_down(at: Vector3, high: float, back: float) -> void:
	var yard := world.shipyard
	if ship.dock != 0:
		yard._empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	for i in 16:
		var turn := TAU * i / 16.0
		var spot := at + Basis(Vector3.UP, turn) * Vector3(0, high, back)
		if ship.fits(spot) or i == 15:
			yard._snap(ship, spot, turn)
			break
	ship.diving = true
	ship.look_finished()
	await wait(0.2)


func _hold(frames: int, keep: Callable) -> void:
	for f in frames:
		keep.call()
		await get_tree().process_frame


func _look(from_ship: Vector3, toward: Vector3, fov := 55.0) -> void:
	shot.global_position = ship.global_transform * from_ship
	shot.look_at(toward)
	shot.fov = fov


func _arm() -> void:
	var i := _node(["copper", "scrap"])
	var at := world.harvest.middle(i)
	await _set_down(at, 1.3, 2.3)
	var rig := ship.rig
	await _hold(50, func() -> void:
		rig.reach_at = at
		rig.reach_left = SubTools.GRAB_TIME * 0.5)
	_look(Vector3(3.4, 0.5, -1.2), ship.global_transform * Vector3(0, -0.7, -1.5), 52.0)


func _drill() -> void:
	var i := _node(["boulder", "copper", "scrap", "pebble"])
	var at := world.harvest.middle(i)
	await _set_down(at, 1.2, 2.0)
	var rig := ship.rig
	rig.held = {}
	rig.refresh()
	await _hold(45, func() -> void:
		rig.reach_at = at
		rig.drill_left = 0.4)
	_look(Vector3(2.5, 0.1, -2.3), ship.global_transform * Vector3(0.45, -0.6, -1.35), 52.0)


func _bowl() -> void:
	var rig := ship.rig
	rig.fish = [{"species": 0, "weight": 0.2}, {"species": 0, "weight": 0.35}, {"species": 7, "weight": 0.3}]
	if not FindData.is_small_fish(7, 0.3):
		rig.fish[2] = {"species": 0, "weight": 0.15}
	rig.held = {"kind": "node", "what": "copper"}
	rig.refresh()
	await _hold(30, func() -> void: pass)
	_look(Vector3(-1.55, 0.05, -1.75), ship.global_transform * SubToolRig.BOWL_ROOT, 42.0)


func _cabin() -> void:
	var i := _node(["copper", "scrap"])
	var at := world.harvest.middle(i)
	await _set_down(at, 0.9, 2.9)
	var rig := ship.rig
	rig.held = {}
	rig.refresh()
	await _hold(50, func() -> void:
		rig.reach_at = at
		rig.reach_left = SubTools.GRAB_TIME * 0.5
		rig.aim = SubTools.clamp_aim(ship.global_basis.inverse() * (at - ship.global_transform * SubToolRig.ARM_ROOT))
		rig.aim_tool = "arm"
		rig.aim_left = 0.5)
	# Where the pilot's eyes are, over the bow.
	_look(Vector3(-0.3, 1.08, -0.01), at + Vector3.UP * 0.2, 70.0)


func _dock() -> void:
	var yard := world.shipyard
	var rig := ship.rig
	rig.held = {}
	rig.reach_left = 0.0
	rig.refresh()
	yard._snap(ship, ShipDock.held_at(house), yard._yaw_of(house))
	ship.berth = Ship.Berth.HELD
	ship.dock = house.id
	ship.look_finished()
	await _hold(30, func() -> void: pass)
	_look(Vector3(-2.6, 0.9, -3.0), ship.global_transform * Vector3(0, -0.1, -0.7), 50.0)
