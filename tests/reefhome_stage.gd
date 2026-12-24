extends Bot
## Pictures of the home on the sea floor: tools/shots.sh /folder reefhome[:outside,inside]

const VIEWS := ["pods_out", "pods_in", "home_out", "home_above", "corridor_in", "dome_in", "window_in", "window_out", "door_out", "tower_in", "first_pod", "ghost_pier", "ghost_next", "three_clicks", "deep_out", "deep_in", "slope", "slope_in", "bell", "lanterns", "night", "chute_out", "chute_in", "pod_bare", "pod_home", "pod_night", "hall_bare", "hall_home", "hall_night", "dome_bare", "dome_night", "painted", "yard", "round_door", "menu", "ideas", "big_wide", "big_old", "big_top", "big_night", "big_inside", "big_up", "big_surface"]
const SHELF := Vector3i(2, -4, 30)            # Kelp Shelf, about 11 m
const STEPS_AT := Vector3i(50, -6, -10)       # Coral Steps, about 15 m
const SLOPE := Vector3i(-37, -15, -40)        # above the Ferry Flats, 37 m
const SMOKERS := Vector3i(69, -40, -98)       # Smoker Field, 100 m

var out := ""
var only := ""
var shot := Camera3D.new()
var lamp := OmniLight3D.new()
var next := 1
var _plan := -1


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
	for rule: Array in [["scary", false], ["hunger", 0.0], ["thirst", 0.0], ["free_building", true], ["free_ideas", true]]:
		Net.set_rule(rule[0], rule[1])
	world.lurker.set_physics_process(false)
	world.clock.set_process(false)
	Clock.now = Clock.DAY * 3.3
	await wait(0.3)
	world.add_child(shot)
	shot.far = 400.0
	lamp.light_color = Color("fff1cf")
	lamp.omni_range = 12.0
	lamp.light_energy = 0.5
	lamp.position = Vector3(1.2, 1.4, 0.4)
	shot.add_child(lamp)
	lamp.hide()
	for view: String in VIEWS:
		if only and view not in only.split(","):
			continue
		main.hud.set_process(false)
		main.hud._root.hide()
		main.hud.panels.close()
		Controls.clean = true
		lamp.hide()
		me().hide()
		me().hands.builder.take("")
		me().set_physics_process(false)
		shot.make_current()
		Clock.now = Clock.DAY * 3.3
		if not view.begins_with("big_"):
			world.base.load_state([])
			_plan = -1
		next = 1
		await call("_" + view)
		for f in 6:
			await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		var path := out.path_join(view + ".png")
		print("PICTURE  %s (%s)" % [path, error_string(picture.save_png(path))])
	Net.leave()
	finish()


func put(kind: String, c: Vector3i, dir := 0, data := {}) -> void:
	world.base._add(next, kind, c, dir, Vector3.ZERO, 0.0, data, false)
	next += 1


func prop(kind: String, at: Vector3, yaw := 0.0, data := {}) -> void:
	world.base._add(next, kind, Vector3i.ZERO, 0, at, yaw, data, false)
	next += 1


## Looks from one spot to another, both counted from the floor in the middle of a cell.
func look(c: Vector3i, from: Vector3, to: Vector3, fov := 70.0) -> void:
	var o := Pieces.center(c)
	shot.position = o + from
	shot.look_at(o + to)
	shot.fov = fov
	me().global_position = shot.position + Vector3(0, -1.35, 0)
	me().under = world.base.is_wet(shot.position)
	await wait(0.7)


func _pods() -> void:
	for x in 3:
		put("pod", SHELF + Vector3i(x, 0, 0))
	put("pod", SHELF + Vector3i(2, 0, 1))
	put("hatch", SHELF + Vector3i(0, 0, 0))
	prop("bed", Pieces.center(SHELF + Vector3i(2, 0, 1)) + Vector3(0.6, 0, 0.1))
	prop("table", Pieces.center(SHELF + Vector3i(1, 0, 0)) + Vector3(0, 0, -0.8))
	prop("stool", Pieces.center(SHELF + Vector3i(1, 0, 0)) + Vector3(0.5, 0, 0.1))


func _pods_out() -> void:
	_pods()
	await look(SHELF, Vector3(-3.5, 3.2, 9.5), Vector3(3.2, 0.6, 0), 65.0)


func _pods_in() -> void:
	_pods()
	await look(SHELF, Vector3(-1.0, 1.5, 0.9), Vector3(5, 1.0, 0.4), 78.0)


## A home of everything: a dome in the middle, corridors, a tower, a window and doors.
func _home() -> void:
	var c := SHELF
	put("big_dome", c)
	put("pod", c + Vector3i(2, 0, 0))
	put("pod", c + Vector3i(3, 0, 0))
	put("pod", c + Vector3i(4, 0, 0))
	put("pod", c + Vector3i(4, 0, 1))
	put("pod", c + Vector3i(4, 0, 2))
	put("pod", c + Vector3i(5, 0, 2))
	put("pod", c + Vector3i(5, 0, 0))
	put("pod", c + Vector3i(-2, 0, 0))
	put("pod", c + Vector3i(-3, 0, 0))
	put("pod", c + Vector3i(-3, 1, 0), 0, {"ladder": 1})
	put("pod", c + Vector3i(-3, 2, 0), 0, {"ladder": 1})
	put("bubble_window", c + Vector3i(5, 0, 2), 0)
	put("bubble_window", c + Vector3i(0, 0, 1), 1)
	put("sea_door", c + Vector3i(4, 0, 2), 1)
	put("splash_chute", c + Vector3i(5, 0, 0), 3)
	put("walnut_pool", c)
	var pod := Pieces.center(c + Vector3i(5, 0, 2))
	prop("bed", pod + Vector3(-0.2, 0, 0.75), PI / 2)
	prop("rug", pod + Vector3(0.0, 0.0, -0.4))
	prop("dinner_table", Pieces.center(c) + Vector3(-2.9, 0, 1.7))
	prop("stool", Pieces.center(c) + Vector3(-2.9, 0, 3.0))
	prop("sofa", Pieces.center(c) + Vector3(2.6, 0, -2.6), -PI / 4)
	prop("kitchen", Pieces.center(c) + Vector3(-2.4, 0, -2.75), PI / 4)
	prop("fish_feeder", _floor(Pieces.center(c) + Vector3(2.2, 0, 8.0)), 0.0, {"food": 1.5})


func _floor(at: Vector3) -> Vector3:
	return Vector3(at.x, world.terrain.height(at.x, at.z), at.z)


func _home_out() -> void:
	_home()
	await look(SHELF, Vector3(3.5, 3.4, 15.0), Vector3(3.0, 1.4, 0), 70.0)


func _home_above() -> void:
	_home()
	await look(SHELF, Vector3(-10.5, 6.0, 8.5), Vector3(1.5, 0.5, 0), 65.0)


func _corridor_in() -> void:
	_home()
	await look(SHELF, Vector3(5.1, 1.45, 0.05), Vector3(15, 1.2, 0.6), 80.0)


func _dome_in() -> void:
	_home()
	await look(SHELF, Vector3(-3.4, 1.6, -0.4), Vector3(3, 1.9, 0.5), 85.0)


func _window_in() -> void:
	_home()
	await look(SHELF, Vector3(0.3, 1.5, 1.7), Vector3(0, 1.05, 6.0), 80.0)


func _window_out() -> void:
	_home()
	await look(SHELF, Vector3(2.4, 1.3, 9.2), Vector3(0, 1.0, 4.5), 60.0)


func _door_out() -> void:
	_home()
	await look(SHELF, Vector3(10.6, 1.6, 12.0), Vector3(12.3, 1.0, 7.0), 65.0)


func _tower_in() -> void:
	_home()
	await look(SHELF + Vector3i(-3, 0, 0), Vector3(1.35, 1.5, 0.05), Vector3(-0.6, 2.3, 0), 85.0)


## What a beginner makes on day two: one pod off the beach with a door in its side.
func _first_pod() -> void:
	var c := Vector3i(5, -2, -17)
	put("pod", c)
	put("sea_door", c, 1)
	prop("bed", Pieces.center(c) + Vector3(-0.7, 0, 0))
	await look(c, Vector3(5.5, 1.9, 6.5), Vector3(0, 0.6, 0), 60.0)


## What a new player sees with the hammer out: the room to come, with its door this way.
func _through_my_eyes(at: Vector3, to: Vector3) -> void:
	me().set_physics_process(true)
	Controls.clean = false
	main.hud._root.show()
	main.hud.set_process(true)
	Save.tools = ["rod", "hammer"]
	me().teleport(at)
	me().hands.builder.choose("pod")
	me().camera.make_current()
	await wait(0.4)
	var d := to - me().eye()
	me().yaw = atan2(-d.x, -d.z)
	me().pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await wait(0.6)


func _ghost_pier() -> void:
	await _through_my_eyes(Vector3(1.3, 1.4, -44), Vector3(6.0, -1.2, -44.0))


func _ghost_next() -> void:
	put("pod", SHELF)
	put("sea_door", SHELF, 1)
	await _through_my_eyes(Pieces.center(SHELF) + Vector3(4.6, 0.6, 6.0), Pieces.center(SHELF) + Vector3(0, 0.8, 3.0))


## The same home after the pieces of one minute: three clicks.
func _three_clicks() -> void:
	var c := SHELF
	me().global_position = Pieces.center(c) + Vector3(0, 1.0, 5.0)
	for at: Vector3i in [c, c + Vector3i(1, 0, 0), c + Vector3i(0, 1, 0)]:
		var why := world.base.build("pod", at, 1, Vector3.ZERO, 0.0)
		if why:
			print("NOTE  ", why)
		await wait(0.3)
	await look(c, Vector3(5.2, 2.6, 9.5), Vector3(1.2, 1.6, 0), 62.0)


func _deep_home() -> void:
	var c := SMOKERS
	put("big_dome", c)
	put("pod", c + Vector3i(2, 0, 0))
	put("pod", c + Vector3i(3, 0, 0))
	put("pod", c + Vector3i(4, 0, 0))
	put("sea_door", c + Vector3i(4, 0, 0), 1)
	put("bubble_window", c + Vector3i(0, 0, 1), 1)
	put("hatch", c + Vector3i(4, 0, 0), 0)


func _deep_out() -> void:
	_deep_home()
	lamp.show()
	await look(SMOKERS, Vector3(3.5, 3.0, 13.5), Vector3(3.2, 1.6, 0), 70.0)


func _deep_in() -> void:
	_deep_home()
	await look(SMOKERS, Vector3(-3.2, 1.6, -1.6), Vector3(4, 1.7, 1.6), 85.0)


func _slope() -> void:
	# Find a steep place on the Kelp Shelf and put a row down it.
	var best := Vector3i.ZERO
	var most := 0.0
	for x in range(-20, 20):
		for z in range(20, 45):
			var a := world.terrain.height(x * 3.0, z * 3.0)
			var b := world.terrain.height(x * 3.0 + 6.0, z * 3.0)
			if a < -8.0 and a > -20.0 and a - b > most and a - b < 3.4:
				most = a - b
				best = Vector3i(x, ceili((a - 0.7 - Pieces.DATUM) / Pieces.LEVEL), z)
	put("pod", best)
	put("pod", best + Vector3i(1, 0, 0))
	put("pod", best + Vector3i(2, 0, 0))
	await look(best, Vector3(1.0, 2.4, 9.5), Vector3(3.0, 0.2, 0), 62.0)


## Out of a room that's set into the sand: no holes to look through.
func _slope_in() -> void:
	await _slope()
	var pods := world.base.pieces.values()
	var o := Pieces.center(pods[0].cell)
	await look(pods[0].cell, Vector3(0.9, 1.5, 0.7), Vector3(-2.4, 0.1, -1.2), 88.0)


func _bell() -> void:
	_home()
	var at := _floor(Pieces.center(SHELF) + Vector3(9.0, 0, -6.5))
	prop("bell_line", at, 0.0, {"up": false, "at": -100.0})
	await wait(0.3)
	shot.position = at + Vector3(3.8, 1.7, 4.2)
	shot.look_at(at + Vector3(0, 1.7, 0))
	shot.fov = 62.0
	me().global_position = shot.position
	await wait(0.6)


func _lanterns() -> void:
	_home()
	Clock.now = Clock.DAY * 3.85
	for i in 7:
		prop("home_lantern", _floor(Pieces.center(SHELF) + Vector3(13.0 + i * 1.2 + sin(i * 1.3) * 1.5, 0, 12.0 + i * 5.0)))
	await look(SHELF, Vector3(24.0, 4.5, 44.0), Vector3(8, 1.0, 0), 60.0)


func _night() -> void:
	_home()
	Clock.now = Clock.DAY * 3.85
	await look(SHELF, Vector3(3.5, 3.4, 15.0), Vector3(3.0, 1.4, 0), 70.0)


func _chute_out() -> void:
	_home()
	await look(SHELF + Vector3i(5, 0, 0), Vector3(5.2, 1.7, -6.4), Vector3(0, 0.8, -2.6), 62.0)


func _chute_in() -> void:
	_home()
	await look(SHELF + Vector3i(5, 0, 0), Vector3(0.5, 1.45, 1.2), Vector3(-0.1, 0.8, -3.0), 80.0)


func _bed_room(c: Vector3i) -> void:
	var o := Pieces.center(c)
	prop("bed", o + Vector3(-0.72, 0, 0.15))
	prop("rug", o + Vector3(0.55, 0, 0.2), PI / 2)
	prop("rocking_chair", o + Vector3(0.75, 0, -0.75), 2.5)
	prop("pot", o + Vector3(0.95, 0, 0.9), 0.0, {"flower": "tulip"})


func _one_pod() -> Vector3i:
	var c := SHELF
	put("pod", c)
	put("sea_door", c, 1)
	put("bubble_window", c, 0)
	return c


func _pod_bare() -> void:
	var c := _one_pod()
	await look(c, Vector3(-1.05, 1.45, -0.9), Vector3(1.3, 0.85, 0.9), 88.0)


func _pod_home() -> void:
	var c := _one_pod()
	_bed_room(c)
	await look(c, Vector3(-0.2, 1.6, -1.05), Vector3(0.6, 0.75, 1.2), 90.0)


func _pod_night() -> void:
	var c := _one_pod()
	_bed_room(c)
	Clock.now = Clock.DAY * 3.85
	await look(c, Vector3(-0.2, 1.6, -1.05), Vector3(0.6, 0.75, 1.2), 90.0)


func _hall() -> Vector3i:
	var c := SHELF
	for x in 4:
		for z in 4:
			if (x == 0 or x == 3) and (z == 0 or z == 3):
				continue
			put("pod", c + Vector3i(x, 0, z))
	put("sea_door", c + Vector3i(3, 0, 1), 0)
	put("bubble_window", c + Vector3i(3, 0, 2), 0)
	return c


func _hall_things(c: Vector3i) -> void:
	var o := Pieces.center(c)
	prop("dinner_table", o + Vector3(4.5, 0, 4.5))
	for i in 4:
		prop("chair", o + Vector3(4.5, 0, 4.5) + Vector3(0, 0, 1.25).rotated(Vector3.UP, i * PI / 2), i * PI / 2)
	prop("sofa", o + Vector3(4.6, 0, -0.75))
	prop("rug", o + Vector3(4.6, 0, 0.6))
	prop("cushion_table", o + Vector3(4.6, 0, 0.6))
	prop("kitchen", o + Vector3(7.4, 0, 0.9), -PI / 2)
	prop("aquarium", o + Vector3(-0.8, 0, 4.4), PI / 2)
	prop("petal_lamp", o + Vector3(2.6, 0, -0.9))
	for at: Vector3 in [Vector3(1.9, 0, 1.6), Vector3(7.6, 0, 7.3), Vector3(1.8, 0, 7.4)]:
		prop("pot", o + at, 0.0, {"flower": "poppy"})


func _hall_bare() -> void:
	var c := _hall()
	await look(c, Vector3(0.3, 1.55, 2.3), Vector3(6.0, 1.35, 5.4), 85.0)


func _hall_home() -> void:
	var c := _hall()
	_hall_things(c)
	await look(c, Vector3(0.3, 1.55, 2.3), Vector3(6.0, 1.25, 4.4), 85.0)


func _hall_night() -> void:
	var c := _hall()
	_hall_things(c)
	Clock.now = Clock.DAY * 3.85
	await look(c, Vector3(0.3, 1.55, 2.3), Vector3(6.0, 1.25, 4.4), 85.0)


func _bare_dome() -> void:
	put("big_dome", SHELF)
	put("pod", SHELF + Vector3i(2, 0, 0))
	put("sea_door", SHELF + Vector3i(2, 0, 0), 0)
	put("bubble_window", SHELF + Vector3i(0, 0, 1), 1)


func _dome_bare() -> void:
	_bare_dome()
	await look(SHELF, Vector3(-3.4, 1.55, -1.6), Vector3(2.5, 1.9, 1.2), 88.0)


func _dome_night() -> void:
	_home()
	Clock.now = Clock.DAY * 3.85
	await look(SHELF, Vector3(-3.4, 1.6, -0.4), Vector3(3, 1.9, 0.5), 85.0)


## Every brush and roller at work.
func _painted() -> void:
	var c := _hall()
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == "pod":
			world.base._set_data(p.id, {"paint": 4, "paint_trim": 1, "paper0": Vector2i(RoomFinishes.pack(23, Vector3i(10, 11, 4)), -1)})
	_hall_things(c)
	await look(c, Vector3(0.3, 1.55, 2.3), Vector3(6.0, 1.25, 4.4), 85.0)


func _round_door() -> void:
	var c := SHELF
	put("pod", c)
	put("pod", c + Vector3i(1, 0, 0))
	put("door", c, 0)
	put("pod", c + Vector3i(0, 0, -1))
	put("door", c, 3, {"open": true})
	await look(c, Vector3(-0.9, 1.5, 1.0), Vector3(1.2, 1.1, -0.9), 88.0)


func _yard() -> void:
	var c := _one_pod()
	var o := Pieces.center(c)
	for i in 3:
		prop("shell_path", _floor(o + Vector3(0.1 * i, 0, 3.7 + i * 2.3)))
	for s: float in [-1.0, 1.0]:
		prop("coral_pot", _floor(o + Vector3(s * 1.5, 0, 3.3)))
		prop("kelp_hedge", _floor(o + Vector3(s * 1.9, 0, 5.6)), PI / 2)
		prop("kelp_hedge", _floor(o + Vector3(s * 1.9, 0, 8.1)), PI / 2)
	prop("home_lantern", _floor(o + Vector3(-2.2, 0, 9.8)))
	prop("home_lantern", _floor(o + Vector3(2.2, 0, 9.8)))
	await look(c, Vector3(4.6, 2.3, 10.6), Vector3(-0.2, -0.4, 2.2), 62.0)


func _menu() -> void:
	me().set_physics_process(true)
	main.hud.panels.tab = "Under water"
	Controls.clean = false
	main.hud._root.show()
	main.hud.set_process(true)
	main.hud.panels.open("build")
	await wait(0.8)


func _ideas() -> void:
	Net.set_rule("free_ideas", false)
	Net.set_rule("free_building", false)
	Save.money = 400
	Controls.clean = false
	main.hud._root.show()
	main.hud.set_process(true)
	main.hud.panels._ideas_tab = "Ideas"
	main.hud.panels.open_idea("pods")
	await wait(0.5)
	for box: Node in main.hud.panels.find_children("*", "ScrollContainer", true, false):
		(box as ScrollContainer).scroll_vertical = 690
	await wait(0.5)
	Net.set_rule("free_ideas", true)
	Net.set_rule("free_building", true)


## The huge home, from pods alone or with domes and tunnels in the same places.
func _big(rooms: bool, from: Vector3, to: Vector3, fov: float, day := 3.42) -> void:
	Clock.now = Clock.DAY * day
	if _plan != int(rooms):
		_plan = int(rooms)
		world.base.load_state(load("res://tests/reef_plan.gd").new().design(rooms))
		await wait(0.4)
	var mid := Vector3(-88 * 3.0, 0, 32 * 3.0)
	shot.position = mid + from
	shot.look_at(mid + to)
	shot.fov = fov
	me().global_position = shot.position + Vector3(0, -1.35, 0)
	me().under = shot.position.y < 0.0
	await wait(0.9)


func _big_wide() -> void:
	await _big(true, Vector3(44, -10, 40), Vector3(2, -11, 0), 78.0)


func _big_old() -> void:
	await _big(false, Vector3(44, -10, 40), Vector3(2, -11, 0), 78.0)


func _big_top() -> void:
	await _big(true, Vector3(50, 24, 44), Vector3(0, -2, 0), 62.0)


func _big_night() -> void:
	await _big(true, Vector3(30, -12.5, 30), Vector3(0, -12.0, 0), 80.0, 3.86)


func _big_inside() -> void:
	await _big(true, Vector3(-6.5, -14.4, 6.5), Vector3(8, -14.0, -6), 88.0)


func _big_up() -> void:
	await _big(true, Vector3(17, -15.0, 15), Vector3(2, -5, 0), 88.0)


func _big_surface() -> void:
	await _big(true, Vector3(38, 3.2, 34), Vector3(0, 2.5, 0), 70.0, 3.66)
