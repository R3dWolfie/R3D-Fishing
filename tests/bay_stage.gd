extends Bot
## tools/shots.sh /folder bay[:name,name]: the pier as it fills up, always from the same spots.

const SCENES := ["step0", "step2", "step4", "step6", "light", "rower", "ladder", "stall", "sits", "mark", "angler", "festivals", "burning", "built", "winter", "storm", "docks", "note", "board", "speed"]
const DAY := 0.30
const EVENING := 0.70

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
	seed(12)
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 1
	Settings.now.tips = false
	Save.look_of_me = Wardrobe.of_animal("otter")
	Save.player_name = "Clover"
	Net.play_solo()
	await get_tree().process_frame
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	world.add_child(cam)
	cam.far = 900.0
	for scene: String in SCENES:
		if only.is_empty() or scene in only.split(","):
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


func _outside() -> void:
	main.hud._root.hide()
	Controls.clean = true
	me().teleport(Vector3(-2, world.terrain.height(-2, -4) + 0.1, -4))      # up on the hill, out of the picture


func _from(from: Vector3, to: Vector3, fov := 50.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)
	cam.make_current()
	cam.reset_physics_interpolation()


func _snap(title: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(title + ".png"))


## The same spots every time, so the pictures can lie side by side.
func _spot(where: String) -> void:
	match where:
		"shore": _from(Vector3(1.6, 9.2, -11.0), Vector3(-0.9, 0.4, -40), 54.0)      # over the beach, past the palm
		"pier": _from(Vector3(0.3, 3.2, -26.4), Vector3(-0.6, 1.9, -50), 62.0)
		"sea": _from(Vector3(11.5, 4.6, -66), Vector3(-1.5, 1.3, -41), 58.0)


func _at(step: int, part: float) -> void:
	world.bay.folk.reset()
	world.bay.earned = maxi(world.bay.earned, step)
	world.bay._places()
	world.bay.step = step
	world.bay._settle()
	world.bay.publish()
	world.bay._wait = 9999.0
	Clock.now = Clock.DAY * part
	me().yaw = PI
	RenderingServer.render_loop_enabled = false        # nothing to look at until everybody sits
	await wait(6.5)
	RenderingServer.render_loop_enabled = true


func _step(step: int) -> void:
	_outside()
	for part: float in [DAY, EVENING]:
		await _at(step, part)
		for where: String in ["shore", "pier", "sea"]:
			_spot(where)
			await wait(0.4)
			await _snap("%s_%d_%s" % [where, step, "day" if part == DAY else "evening"])


func _step0() -> void: await _step(0)
func _step2() -> void: await _step(2)
func _step4() -> void: await _step(4)
func _step6() -> void: await _step(6)


## From the end of the pier, as you see it and through a spyglass.
func _light() -> void:
	_outside()
	for n in [1, 2, 4]:
		world.goal._apply([n > 0, n > 1, n > 2, n > 3], n == 4)
		await _at(4, EVENING)
		for near: bool in [false, true]:
			_from(Vector3(-1.2, 3.0, -56), Vector3(-289, 18 if near else 12, -30), 9.5 if near else 40.0)
			world.mood.stars.layers = 0 if near else 1       # stars are little cubes, and this looks through a spyglass
			await wait(0.4)
			await _snap("light_%d%s" % [n, "_near" if near else ""])
	world.mood.stars.layers = 1
	world.goal._apply([false, false, false, false], false)


func _rower() -> void:
	_outside()
	await _at(1, 0.25)
	world.bay.boats = 0
	world.bay.publish()
	world.bay.folk.row_in(0)
	await _skip(11.0)
	var at: Vector3 = world.bay.folk.actors.rower.position
	_from(at + Vector3(3.4, 1.9, 3.6), at + Vector3(0, 0.55, 0), 45.0)
	await wait(0.4)
	await _snap("rower")
	_from(at + Vector3(-3.6, 2.6, 0.4), at + Vector3(0, 0.55, 0), 45.0)
	await wait(0.4)
	await _snap("rower_side")
	await _skip(12.0)
	_from(Vector3(2.4, 3.2, -49.5), Vector3(-2.8, 0.9, -54.2), 50.0)
	await _snap("rower_there")
	await _at(3, 0.25)
	world.bay.boats = 1
	world.bay.publish()
	world.bay.folk.row_in(1)
	await _skip(20.6)
	at = world.bay.folk.actors.rower.position if world.bay.folk.actors.has("rower") else Vector3(-7, 0, -31)
	_from(Vector3(-1.5, 3.2, -26.0), at + Vector3(0, 0.6, 0), 50.0)
	await _snap("rower_beach")


func _skip(seconds: float) -> void:
	RenderingServer.render_loop_enabled = false
	await wait(seconds)
	RenderingServer.render_loop_enabled = true


func _ladder() -> void:
	_outside()
	await _at(3, 0.56)
	world.bay.step = 4
	world.bay.publish()
	world.bay.folk.hang_lamps()
	RenderingServer.render_loop_enabled = false
	await until(func() -> bool: return world.bay.folk.crew.lamps.get("lamp", -1) < 0 and world.bay.folk.actors.has("lamps") and world.bay.folk.actors.lamps.position.z < -34.0, 90.0)
	RenderingServer.render_loop_enabled = true
	var at: Vector3 = world.bay.folk.actors.lamps.position
	_from(at + Vector3(-1.9, 1.7, -2.6), at + Vector3(0, 0.75, 0), 45.0)
	await _snap("ladder_carry")
	RenderingServer.render_loop_enabled = false
	await until(func() -> bool: return world.bay.folk.crew.lamps.get("lamp", -1) >= 0, 60.0)
	await wait(2.4)
	RenderingServer.render_loop_enabled = true
	at = world.bay.folk.actors.lamps.position
	_from(at + Vector3(-2.7, 1.7, -2.4), at + Vector3(0.3, 0.9, 0), 50.0)
	await _snap("ladder_up")
	_from(at + Vector3(2.6, 1.0, 2.6), at + Vector3(0.1, 0.9, 0), 50.0)
	await _snap("ladder_front")


func _stall() -> void:
	_outside()
	for part: float in [0.58, EVENING]:
		await _at(5, part)
		await _skip(24.0)
		var at := world.bay.stall_spot()
		_from(at * Vector3(1.6, 1.9, 4.2), at * Vector3(0, 1.15, 0), 45.0)
		await _snap("stall_%d" % int(part * 100))
		_from(at * Vector3(-3.6, 1.5, 0.6), at * Vector3(0, 1.15, 0), 45.0)
		await _snap("stall_side_%d" % int(part * 100))


func _sits() -> void:
	_outside()
	await _at(6, EVENING)
	for slot: String in ["sit0", "sit2", "sit4", "sit5"]:
		var row: Array = BayFolk.SEATS[slot]
		var at := Vector3(float(row[1]) * 1.33, 1.3, row[2])
		_from(at + Vector3(float(row[1]) * 2.6, 0.7, 1.9), at + Vector3(0, 0.45, 0), 42.0)
		await _snap(slot)


func _mark() -> void:
	_outside()
	await _at(3, 0.2)
	_from(Vector3(-0.6, 2.7, -36.4), Vector3(1.6, 1.6, -38.6), 50.0)
	await _snap("mark")
	_from(Vector3(5.4, 1.4, -35.2), Vector3(1.5, 1.1, -38.4), 45.0)
	await _snap("mark_sea")
	world.base.load_state([[1, "stool", Vector3i.ZERO, 0, Vector3(0, world.terrain.height(0, -14), -14), 0.0, {}]])
	Clock.now = Clock.DAY * 1.06
	await _skip(30.0)
	_from(Vector3(-0.9, 3.2, -34.6), Vector3(2.4, 1.0, -38.8), 50.0)
	await _snap("market")
	_from(Vector3(7.4, 2.6, -34.2), Vector3(2.0, 1.0, -38.6), 45.0)
	await _snap("market_sea")
	world.base.load_state([])


func _angler() -> void:
	_outside()
	await _at(4, 0.3)
	_from(Vector3(-3.6, 2.4, -64.4), Vector3(-0.8, 1.6, -61.2), 45.0)
	await _snap("angler")
	Clock.now = Clock.DAY * 0.715
	await wait(1.0)
	_from(Vector3(1.6, 2.7, -58.4), Vector3(-0.9, 1.5, -61.8), 50.0)
	await _snap("angler_evening")


func _festivals() -> void:
	_outside()
	for day: int in [4, 11, 18, 25]:
		for part: float in [DAY, EVENING]:
			await _at(6, day - 1 + part)
			_spot("shore")
			await wait(0.4)
			await _snap("festival_%d_%s" % [day, "day" if part == DAY else "evening"])
		_spot("pier")
		await wait(0.2)
		await _snap("festival_%d_pier" % day)


func _burning() -> void:
	_outside()
	world.goal._apply([true, true, true, true], true)
	await _at(6, 0.78)
	_spot("sea")
	await wait(0.4)
	await _snap("burning_sea")
	_from(Vector3(1.2, 3.1, -47.0), Vector3(-30, 1.0, -110), 62.0)
	await wait(0.4)
	await _snap("burning_out")
	world.goal._apply([false, false, false, false], false)


## Somebody has made the pier wider and built a house over the end of it, with ships at their docks.
func _built() -> void:
	_outside()
	var rows: Array = []
	var id := 1
	for z in [-12, -13, -14]:
		rows.append([id, "floor", Vector3i(1, 0, z), 0, Vector3.ZERO, 0.0, {}])
		id += 1
	for z in [-18, -19]:
		for d in [0, 2]:
			rows.append([id, "wall", Vector3i(0, 0, z), d, Vector3.ZERO, 0.0, {}])
			id += 1
		rows.append([id, "roof", Vector3i(0, 1, z), 0, Vector3.ZERO, 0.0, {}])
		id += 1
	world.base.load_state(rows)
	await _at(6, DAY)
	_spot("sea")
	await wait(0.4)
	await _snap("built_sea")
	_from(Vector3(-7, 5.5, -37), Vector3(0.5, 1.6, -49), 60.0)
	await wait(0.4)
	await _snap("built_side")
	world.base.load_state([])


func _winter() -> void:
	_outside()
	await _at(6, 26 + EVENING)
	_spot("shore")
	await wait(0.4)
	await _snap("winter")


func _storm() -> void:
	_outside()
	var at := 14.2
	while Weather.intensity(at * Clock.DAY) < 0.6 or fposmod(at, 1.0) < 0.15 or fposmod(at, 1.0) > 0.6:
		at += 0.01
	await _at(6, at)
	_spot("pier")
	await wait(1.2)
	await _snap("storm")
	_spot("shore")
	await wait(0.4)
	await _snap("storm_shore")


## Ships at their docks along the pier, and the boats that stay beside them.
func _docks() -> void:
	_outside()
	world.base.load_state([[1, "boat_dock", Vector3i(1, 0, -15), 0, Vector3.ZERO, 0.0, {}], [2, "boathouse", Vector3i(-1, 0, -18), 2, Vector3.ZERO, 0.0, {}]])
	var yard := world.shipyard
	yard.load_state([{"id": 1, "at": Vector3(4, 0, -45), "yaw": 0.0, "kind": Ship.ACORN, "home": 1, "dock": 1}, {"id": 2, "at": Vector3(-4, 0, -54), "yaw": 0.0, "kind": Ship.WALNUT, "home": 2, "dock": 2}])
	world.neighbours.layout_changed()
	await _at(6, DAY)
	_from(Vector3(9.5, 5.2, -34.5), Vector3(0.5, 1.5, -47), 60.0)
	await wait(0.6)
	await _snap("docks_east")
	_from(Vector3(-10.5, 5.2, -40.5), Vector3(0.0, 1.2, -52), 60.0)
	await wait(0.4)
	await _snap("docks_west")
	yard.reset()
	world.base.load_state([])


## Marm is out for a meal.
func _note() -> void:
	_outside()
	Clock.now = Clock.DAY * 0.3
	for i in [1, 0]:
		var site: IsleSite = world.isles.sites[i]
		var who: String = IsleStories.PEOPLE[i].id
		world.cafe.visits.clear()
		world.cafe.visits[900 + i] = {"id": 900 + i, "place": 0, "who": who, "home": 0, "boat": 0, "phase": "out", "t": 0.0, "key": "", "way": {}, "plan": CafeGuests._row(Vector3(0, -50, 0), Vector3(0, -50, 400))}
		world.isles.mind_diners()
		_from(site.home + Vector3(1.1, 1.75, 6.2), site.home + Vector3(0, 1.15, 2.4), 45.0)
		await wait(0.5)
		await _snap("note_%s" % who)
	world.cafe.visits.clear()


## The notice board straight on, by day and in the evening, and a menu with today's fish on it.
func _board() -> void:
	_outside()
	for part: float in [0.3, EVENING]:
		Clock.now = Clock.DAY * part
		world.contest._roll()
		world.contest._until = 0.0
		world.contest.recent = {}
		await wait(2.4)
		world.contest._until = 0.0
		world.contest._draw()
		var board := world.contest.board
		_from(board.to_global(Vector3(0, 1.7, 3.4)), board.to_global(Vector3(0, 1.6, 0)), 45.0)
		await _snap("board_%d" % int(part * 100))
	var f := preload("res://tests/cafe_fixture.gd").new()
	var at: Dictionary = f.hut(false)
	world.base.load_state(f.rows)
	Clock.now = Clock.DAY * 0.3
	await wait(1.0)
	var rec: Dictionary = world.cafe.places[at.sign]
	rec.hearts = 100.0
	var dish := ""
	for key: String in CafeMenu.all():
		if CafeMenu.wanted(key, world):
			dish = key
	for key: String in ["garden_soup", dish, "crab_cakes", "moon_chowder"]:
		if not key.is_empty():
			rec.menu.append({"dish": key, "name": "", "price": 1})
	world.cafe.tell(at.sign)
	me().teleport(Vector3(4.5, 1.4, -35.0))
	await wait(1.0)
	var menu: Base.Piece = world.base.pieces[at.board]
	_from(menu.node.to_global(Vector3(0, 1.35, 1.9)), menu.node.to_global(Vector3(0, 0.95, 0)), 45.0)
	await wait(0.4)
	await _snap("menu")
	world.base.load_state([])


## How long a picture takes in the evening, on the first day and with everything lit.
func _speed() -> void:
	_outside()
	for step: int in [0, 6, 0, 6]:
		await _at(step, EVENING)
		_spot("pier")
		await wait(0.4)
		var began := Time.get_ticks_usec()
		for i in 30:
			await RenderingServer.frame_post_draw
		var ms := (Time.get_ticks_usec() - began) / 30000.0
		print("NOTE  step %d, evening from the shore end: %.1f ms a frame, %d draw calls, %dk triangles" % [step, ms, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
