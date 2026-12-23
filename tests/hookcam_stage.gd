extends Bot
## Pictures of the hook glass with the real line, fish and screen around it.
## tools/shots.sh /folder hookcam[:name,name], in a 900x600 window. near@1280x720 takes
## that one in a window of that size.

## "cost" isn't a picture: it prints what the second look costs with the software renderer.
const VIEWS := ["empty", "deeper", "near", "nibble", "bite", "fight", "jump", "bottom", "shallow", "deep", "gob", "night", "cave", "pool", "friend", "bead", "boat", "small", "big", "off", "crowded"]
const PIER := Vector3(0, Scenery.DECK + 0.1, -59)
var out := ""
var only := ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	seed(11)
	await start()
	Settings.now.window = "window"
	Settings.now.shadows = 1
	Settings.now.places = false
	Settings.now.tips = false
	Net.play_solo()
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("thirst", 0.0)
	Net.set_rule("free_building", true)
	world.lurker._calm = 9999.0
	world.lurker.mode = Lurker.Mode.LEAVE
	world.lurker._timer = 9999.0
	Save.line_level = 8
	Save.gear = {"sinker": 3, "box": 3}
	Save.glow_bait = 9
	Save.money = 214
	Save.log_book = {"0": {"count": 4, "best": 0.31}, "1": {"count": 2, "best": 1.4}, "2": {"count": 2, "best": 4.1}, "4": {"count": 1, "best": 12.0}}
	Save.changed.emit()
	await wait(0.4)
	for wish: String in only.split(",") if only else PackedStringArray(VIEWS):
		var view := wish.get_slice("@", 0)
		var size := wish.get_slice("@", 1) if "@" in wish else "900x600"
		get_window().mode = Window.MODE_WINDOWED
		get_window().size = Vector2i(size.get_slice("x", 0).to_int(), size.get_slice("x", 1).to_int())
		await wait(0.1)
		Clock.now = Clock.DAY * 3.3
		Settings.now.hook_glass = 2
		_unhang()
		me().angler.cancel()
		me().angler.want_glow = false
		main.hud.panels.close()
		main.hud._talk.visible = false
		if me().boat() != null:
			world.shipyard.order(me().boat().id, "leave")
			await wait(0.3)
		await call("_" + view)
		await snap(wish.replace("@", "_"))
	Net.leave()
	finish()


func snap(title: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	var path := out.path_join(title + ".png")
	var g: HookGlass = main.hud.hook_glass
	print("NOTE  visible %s, open %.2f, dots %d of %.2f, at %v size %v, whole %v, cull %x" % [g.is_visible_in_tree(), g._open, g._count, g._dot, g._glass.position, g._glass.size, g.size, me().camera.cull_mask])
	print("NOTE  window %v, picture %v" % [get_window().size, picture.get_size()])
	print("PICTURE  %s (%s)  \"%s\" %v" % [path, error_string(picture.save_png(path)), main.hud.hook_glass._words, me().hook])


func _cast(deep: float, yaw := 0.0, strength := 0.9, from := PIER) -> void:
	me().teleport(from)
	await wait(0.3)
	me().hold("rod")
	me().yaw = yaw
	me().pitch = -0.1
	if not await cast_to(strength, deep):
		print("NOTE  the cast failed")
	await until(func() -> bool: return absf(-me().hook.y - deep) < 0.6, 6.0)
	await wait(0.4)


## A fish that has noticed the hook, this far from it.
func _come(kind: String, weight: float, far: Vector3) -> Shoal.Fish:
	var h := world.shoal
	var f := Shoal.Fish.new()
	f.id = h._next_id
	h._next_id += 1
	f.species = FishDB.ids().find(kind)
	f.weight = weight
	f.pos = me().hook + far
	f.home = f.pos
	f.mode = Shoal.Mode.LURED
	f.timer = 14.0
	f.look = 0.8
	f.peer = me().id
	h.fish[f.id] = f
	h._spawn.rpc(f.id, f.species, weight, f.pos)
	return f


## Nobody else in the water, so the picture is the same every time.
func _alone() -> void:
	world.shoal.clear()


func _empty() -> void:
	_alone()
	await _cast(6.0)
	await wait(1.5)


## Fish that live further down: the arrow and the words.
func _deeper() -> void:
	_alone()
	await _cast(6.0)
	for i in 3:
		_come("grumpfish", 4.0, Vector3(4.0 - i * 3.0, -9.0, 2.0 - i)).mode = Shoal.Mode.SWIM
	await wait(1.2)


func _near() -> void:
	_alone()
	await _cast(6.0)
	_come("butterbelly", 1.7, Vector3(3.6, 0.7, -2.2))
	_come("sprat", 0.4, Vector3(-3.4, 1.0, -4.5)).mode = Shoal.Mode.SWIM
	await wait(1.1)


func _nibble() -> void:
	_alone()
	await _cast(6.0)
	var f := _come("butterbelly", 1.7, Vector3(2.2, 0.3, -1.2))
	await until(func() -> bool: return f.mode == Shoal.Mode.NIBBLE, 6.0)
	f.nibbles = 2
	await wait(0.5)
	me().angler.nibble()


func _bite() -> void:
	_alone()
	await _cast(6.0)
	_come("grumpfish", 5.0, Vector3(2.2, 0.3, -1.2))
	await until(func() -> bool: return me().line == Player.Line.BITE, 9.0)
	await wait(0.4)


func _fight(kind := "grumpfish", weight := 5.0, deep := 9.0) -> void:
	_alone()
	await _cast(deep)
	_come(kind, weight, Vector3(1.6, 0.3, -1.2))
	await until(func() -> bool: return me().line == Player.Line.BITE, 9.0)
	await tap("reel")
	press("reel")
	await wait(1.6)
	press("reel", false)


func _jump() -> void:
	await _fight("butterbelly", 1.8, 3.0)
	press("reel")
	await until(func() -> bool: return me().angler.fight == null or me().angler.fight.move == FishFight.Move.NET, 25.0)
	press("reel", false)
	await wait(0.4)


func _bottom() -> void:
	_alone()
	await _cast(30.0, 0.0, 0.35)
	_come("noodle_eel", 6.0, Vector3(-3.0, 1.0, -1.0))
	await wait(1.0)


## A line put in the water by hand, for spots no cast reaches from the pier.
func _hang(hook: Vector3, level: float, stand: Vector3) -> void:
	var a := me().angler
	a.set_physics_process(false)
	me().set_physics_process(false)
	me().global_position = stand
	me().reset_physics_interpolation()
	me().swimming = false
	me().hold("rod")
	me().bobber = Vector3(hook.x, level, hook.z)
	me().hook = hook
	face(me().bobber)
	a._bottom_for = Vector2(hook.x, hook.z)
	a._bottom = world.ground_at(hook)
	a.set_depth = roundf(level - hook.y)
	a.state = Angler.State.WAIT
	me().line = Player.Line.OUT
	await wait(0.3)


func _unhang() -> void:
	me().set_physics_process(true)
	me().angler.set_physics_process(true)


func _shallow() -> void:
	_alone()
	var at := Vector2(6, -30)
	for i in 60:
		at.y = -30.0 - i * 0.5
		if world.terrain.height(at.x, at.y) < -1.35:
			break
	var ground := world.terrain.height(at.x, at.y)
	print("NOTE  water %.1f m deep at %v" % [-ground, at])
	await _hang(Vector3(at.x, ground + 0.55, at.y), 0.0, Vector3(at.x - 1.0, maxf(0.4, world.terrain.height(at.x - 1.0, at.y + 7.0)), at.y + 7.0))
	_come("sprat", 0.4, Vector3(2.0, 0.1, -1.4))
	await wait(1.1)


func _deep() -> void:
	_alone()
	await _cast(48.0, 0.3)
	print("NOTE  water %.1f m deep" % -world.terrain.height(me().hook.x, me().hook.z))
	for i in 4:
		_come("moonjaw", 40.0, Vector3(4.0 + i, i - 1.0, -4.0 + i * 2.0)).mode = Shoal.Mode.SWIM
	await wait(1.5)


func _gob() -> void:
	_alone()
	me().angler.want_glow = true
	await _cast(42.0, 0.3)
	_come("lantern_gob", 15.0, Vector3(4.0, 0.5, -2.0))
	await wait(1.4)


func _night() -> void:
	_alone()
	Clock.now = Clock.DAY * 3.84
	await _cast(9.0)
	_come("nightbloom", 2.0, Vector3(-2.6, 0.5, -1.4))
	await wait(1.2)


func _cave() -> void:
	_alone()
	var caves := world.caves
	for spot: Vector3 in caves.fish_spots:
		var line := caves.air_line(spot)
		if is_nan(line) or line - spot.y < 1.6 or caves.value(Vector3(spot.x, line + 1.2, spot.z)) > -0.6 or caves.value(spot) > -0.9:
			continue
		print("NOTE  cave water at %.1f, hook at %v" % [line, spot])
		await _hang(spot, line, Vector3(spot.x, line + 0.4, spot.z + 1.6))
		_come("blind_loach", 3.0, Vector3(1.5, 0.1, -0.9)).home = spot
		await wait(1.3)
		return
	print("NOTE  no such cave")


## Through the hatch in the floor of a glass room.
func _pool() -> void:
	_alone()
	var cell := Vector3i(3, -2, -23)
	world.base._add(7001, "pod", cell, 0, Vector3.ZERO, 0.0, {}, false)
	world.base._add(7002, "pod", cell + Vector3i(1, 0, 0), 0, Vector3.ZERO, 0.0, {}, false)
	world.base._add(7003, "hatch", cell, 0, Vector3.ZERO, 0.0, {}, false)
	await wait(0.3)
	var middle: Variant = world.base.pool_at(Pieces.center(cell))
	if middle == null:
		print("NOTE  no pool")
		return
	await _hang(middle - Vector3(0, 2.4, 0), middle.y, Pieces.center(cell) + Vector3(2.4, 0.1, 0.3))
	me().angler.pool = middle
	_come("butterbelly", 1.6, Vector3(-2.4, 0.2, -1.0))
	await wait(1.1)


func _friend() -> void:
	_alone()
	await _cast(5.0)
	Net.roster[7] = {"name": "Hazel", "color": 3, "look": {}}
	world._sync_players()
	var pal: Player = world.players[7]
	pal.net_position = PIER + Vector3(1.4, 0, 0)
	pal.global_position = pal.net_position
	pal.held = "rod"
	pal.line = Player.Line.OUT
	pal.bobber = me().bobber + Vector3(1.1, 0, -0.6)
	pal.hook = me().hook + Vector3(1.1, 0.4, -0.6)
	_come("butterbelly", 1.7, Vector3(-2.6, 0.3, -1.4))
	await wait(1.0)


## From an Acorn, with the boat's keys on the screen.
func _boat() -> void:
	_alone()
	var yard := world.shipyard
	var at := Vector3(14, 0, -76)
	var ship: Ship = yard.ships.get(40)
	if ship == null:
		ship = yard._new_ship(40, at, 0.0, Ship.ACORN)
	ship.title = "Hazel"
	ship.look_finished()
	me().teleport(at + Vector3(1.4, 0.6, 0.0))
	await wait(0.2)
	yard.order(ship.id, "board")
	await wait(0.4)
	me().hold("rod")
	me().yaw = ship.rotation.y + 1.2
	me().pitch = -0.1
	if not await cast_to(0.7, 7.0):
		print("NOTE  the cast failed")
	await wait(1.5)
	_come("twain", 1.4, Vector3(-2.4, 0.4, 1.6))
	await wait(1.2)


## The bead on the line, looked at by a diver.
func _bead() -> void:
	await _near()
	var shot := Camera3D.new()
	world.add_child(shot)
	shot.fov = 50.0
	shot.look_at_from_position(me().hook + Vector3(0.9, 0.5, 1.3), me().hook + Vector3.UP * 0.25)
	shot.make_current()
	main.hud.hide()
	await wait(0.4)
	await snap("bead_close")
	main.hud.show()
	me().camera.make_current()
	shot.queue_free()


func _small() -> void:
	Settings.now.hook_glass = 1
	await _near()


func _big() -> void:
	Settings.now.hook_glass = 3
	await _near()


func _off() -> void:
	Settings.now.hook_glass = 0
	await _near()


## What the second look costs with the software renderer, in turns with the glass off and
## open, so other work on this computer hurts both the same.
func _cost() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await _cast(6.0)
	for i in 5:
		_come("butterbelly", 1.7, Vector3(3.0 + i, 0.4 * i, -2.0)).mode = Shoal.Mode.SWIM
	Settings.now.hook_glass = 0
	await wait(2.0)
	for time: String in ["first", "second", "third"]:
		var usual := await _longest(30)
		Settings.now.hook_glass = 2
		var opening := await _longest(12)
		print("NOTE  the %s time it opens: longest frame %.1f ms, %.1f ms before that" % [time, opening, usual])
		Settings.now.hook_glass = 0
		await wait(1.0)
	# Frames with a hook picture in them and frames without take turns, so whatever else this
	# computer is doing slows both the same.
	for plan: Array in [["6 m", 6.0, 2], ["6 m", 6.0, 3], ["45 m", 45.0, 2]]:
		me().angler.set_depth = plan[1]
		Settings.now.hook_glass = plan[2]
		await wait(3.0)
		var view: HookView = main.hud.hook_glass.view
		var with := PackedFloat32Array()
		var without := PackedFloat32Array()
		var draws := [0.0, 0.0]
		var had := view.shots
		var was := Time.get_ticks_usec()
		for i in 160:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			var drew := view.shots != had
			had = view.shots
			(with if drew else without).append((now - was) / 1000.0)
			draws[int(drew)] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			was = Time.get_ticks_usec()
		var count := [without.size(), with.size()]
		with.sort()
		without.sort()
		var a := with[with.size() / 2]
		var c := without[without.size() / 2]
		print("NOTE  %s, %s glass, %d dots across: a frame with a hook picture %.1f ms, without %.1f ms, so one costs %.1f ms (%.0f%%). Draw calls %.0f and %.0f. %d and %d frames" % [plan[0], ["", "small", "normal", "big"][plan[2]], view.size.x, a, c, a - c, (a - c) / c * 100.0, draws[1] / maxf(1, count[1]), draws[0] / maxf(1, count[0]), count[1], count[0]])


func _longest(frames: int) -> float:
	var most := 0
	var was := Time.get_ticks_usec()
	for i in frames:
		await RenderingServer.frame_post_draw
		most = maxi(most, Time.get_ticks_usec() - was)
		was = Time.get_ticks_usec()
	return most / 1000.0


## Everything at once: a bite, captions, chat, someone talking, things picked up.
func _crowded() -> void:
	Settings.now.hook_glass = 3
	await _bite()
	for i in 6:
		main.hud.feed("[a fish bites, number %d]" % i)
	for line: Array in [["Hazel", "look at that one"], ["Moss", "it is circling yours"], ["Clover", "lovely water today"]]:
		Chat.heard.emit(7, line[0], line[1])
	main.hud._talk.text = "Hazel, Moss"
	main.hud._talk.visible = true
	main.hud._on_got({"wood": 2, "fibre": 3, "stone": 1})
	await wait(0.3)
