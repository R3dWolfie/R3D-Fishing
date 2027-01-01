extends Bot
## Pictures of the ferris wheel and of the arcade: tools/shots.sh /folder fair[:day,night,hook]

var _out := ""
var _only: PackedStringArray = []
var _cam := Camera3D.new()
var base: Base
var fair: Fair
var wheel: Base.Piece


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",", false)
	if _out.is_empty():
		get_tree().quit(1)
		return
	seed(4179)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.tips = false
	Settings.now.pixels = 0
	Settings.now.shadows = 2
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true}
	Save.player_name = "Hazel"
	Save.look_of_me = Wardrobe.of_animal("otter")
	Net.play_solo()
	base = world.base
	fair = world.fair
	world.lurker.set_physics_process(false)
	world.add_child(_cam)
	_cam.far = 900.0
	for scene: String in ["day", "side", "night", "sea", "queue", "acorn", "top", "platform", "lever", "corner", "hook", "crabs", "screens", "played", "people", "dark", "ideas"]:
		if _only.is_empty() or scene in _only:
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


func _snap(name_: String) -> void:
	for frame in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_webp(_out.path_join(name_ + ".webp"), true, 0.91)
	image.save_png(_out.path_join(name_ + ".png"))
	print("PICTURE ", name_)


func _look(from: Vector3, to: Vector3, fov := 45.0) -> void:
	_cam.make_current()
	_cam.position = from
	_cam.look_at(to)
	_cam.fov = fov


func _settle(frames := 20) -> void:
	for i in frames:
		await get_tree().process_frame


## The wheel, turned this far, at a time of day. Everybody in `who` sits in it: [name, seat].
func _beach(part: float, turned := 0.5, who: Array = [], queue: Array = [], day := 8.0) -> void:
	fair.reset()
	world.scoop.reset()
	world.neighbours.reset()
	Controls.clean = false
	Clock.now = Clock.DAY * (day + part)
	var at := Vector3(9.0, world.terrain.height(9.0, -21.0), -21.0)
	base.load_state([[1, FairData.WHEEL, Vector3i.ZERO, 0, at, PI, {"spin": {"a": turned, "at": Clock.now, "v0": 0.0, "v1": 0.0, "t1": Clock.now - 5.0, "r": 1.0}, "jar": 84}], [2, "granny_jar", Vector3i.ZERO, 0, at + Vector3(-5.4, 0, 2.4), 0.0, {"sparks": 3000.0}]])
	base.kitchen.send_to(1)
	wheel = base.pieces[1]
	fair.crowd._bar(1).wait = 1e9
	fair.wheel.mind(1).hand = Clock.now + 2.0
	main.hud._root.hide()
	me().teleport(at + Vector3(-16, 2.0, 12))
	me().visible = false
	await _settle(30)
	world.clock.set_process(false)
	for row: Array in who:
		var v := _one(row[0])
		v.seat = row[1]
		v.from = FairWheel.total(wheel, Clock.now)
		fair.crowd._go(v, "riding", NeighbourPose.still(FairWheel.seat(wheel, v.seat), NeighbourPose.SIT, 0, Vector3.BACK.rotated(Vector3.UP, wheel.yaw)))
	var w := fair.crowd.way(wheel)
	for i in queue.size():
		var v := _one(queue[i])
		v.spot = i
		v.want = "ride"
		fair.crowd._go(v, "queue", _still(w.spots[i], w.heads[i]))
	fair.set_physics_process(false)
	fair.crowd.set_physics_process(false)
	world.clock.set_process(true)
	await _settle(70)


func _still(at: Vector3, face: Vector3) -> Dictionary:
	var plan := NeighbourPose.still(at, NeighbourPose.WAIT, 0, face)
	plan["wet"] = Vector2(-2, -1)
	plan["hop"] = Vector2(-2, -1)
	return plan


func _one(who: String) -> Dictionary:
	var c := fair.crowd
	c._serial += 1
	var v := {"id": c._serial, "bar": 1, "who": who, "phase": "queue", "plan": _still(wheel.pos, Vector3.FORWARD), "want": "", "got": "", "at": Clock.now, "spot": 0, "wide": 0.0, "t": 9.0, "wait": 5.0, "said": 0.0,
		"seat": -1, "slot": -1, "from": 0.0, "rounds": 1, "views": 0, "mate": 0}
	c.swimmers[v.id] = v
	return v


func _p(x: float, y: float, z: float) -> Vector3:
	return FairWheel.out(wheel, Vector3(x, y, z))


const PEOPLE := [["dot", 0], ["hob", 1], ["lotte", 4], ["bram", 6], ["suki", 7], ["wilma", 9], ["pom", 12], ["ned", 13]]


func _day() -> void:
	await _beach(0.3, 0.45, PEOPLE, ["tess", "gil", "mabel"])
	_look(_p(5.5, 2.2, 17.5), _p(-0.6, 5.3, 0), 48.0)
	await _settle()
	await _snap("day")


func _side() -> void:
	await _beach(0.3, 0.2, PEOPLE)
	_look(_p(13.0, 4.0, 5.5), _p(0, 5.6, 0), 50.0)
	await _settle()
	await _snap("side")
	_look(_p(-7.0, 3.0, -14.0), _p(0, 5.6, 0), 50.0)
	await _settle()
	await _snap("behind")


func _night() -> void:
	await _beach(0.80, 0.45, PEOPLE, ["tess", "gil"])
	_look(_p(5.5, 2.2, 17.5), _p(-0.6, 5.3, 0), 48.0)
	await _settle(120)
	await _snap("night")


func _sea() -> void:
	await _beach(0.80, 0.45, PEOPLE)
	for far: float in [70.0, 180.0]:
		_look(_p(-20.0, 3.0, far), _p(0, 5.0, 0), 50.0)
		await _settle(120)
		await _snap("sea%d" % far)


func _queue() -> void:
	await _beach(0.3, 0.0, [["hob", 9], ["lotte", 4], ["pom", 3]], ["dot", "otis", "fay"])
	_look(_p(2.6, 2.3, 7.4), _p(-1.5, 1.3, 1.6), 50.0)
	await _settle()
	await _snap("queue")


func _acorn() -> void:
	await _beach(0.3, 0.0, [["dot", 0], ["hob", 1]])
	_look(_p(1.2, 2.5, 4.4), _p(0, 1.6, -0.7), 45.0)
	await _settle(50)
	await _snap("acorn")
	_look(_p(-2.6, 2.6, 2.6), _p(0, 1.5, -0.7), 45.0)
	await _settle()
	await _snap("acorn2")


func _eyes(side: int, look: Vector2) -> void:
	me().visible = true
	world.together.snug.rows[1] = range(16).map(func(i: int) -> int: return 1 if i == side else 0)
	world.together.snug._mine = 1
	world.together.snug._side = side
	me()._homely_seat = wheel
	me().sitting = true
	me().teleport(FairWheel.seat(wheel, side))
	me().yaw = wheel.yaw + PI + look.x
	me()._facing = wheel.yaw + PI
	me().pitch = look.y
	me().camera.make_current()
	await _settle(40)


func _top() -> void:
	await _beach(0.3, 0.06, [["dot", 9], ["hob", 6], ["pom", 11]])
	await _eyes(8, Vector2(0.15, -0.16))
	await _snap("top")
	me().yaw = wheel.yaw + PI - 0.95
	me().pitch = -0.1
	await _settle()
	await _snap("top_friend")
	me().yaw = wheel.yaw + PI
	me().pitch = -0.95
	await _settle()
	await _snap("top_down")
	me().sitting = false
	world.together.snug.rows.clear()
	_cam.make_current()


func _platform() -> void:
	await _beach(0.3, 0.0, [["pom", 3]], ["dot", "otis"])
	me().visible = true
	main.hud._root.show()
	me().teleport(_p(0.1, FairWheel.DECK + 0.05, 1.75))
	me().camera.make_current()
	face(_p(0, 1.45, 0))
	await _settle(40)
	await _snap("platform")


func _lever() -> void:
	await _beach(0.45, 0.3, PEOPLE, ["dot"])
	me().visible = true
	main.hud._root.show()
	me().teleport(_p(2.6, 0.1, 3.7))
	me().camera.make_current()
	face(_p(2.2, 1.35, 1.9))
	await _settle(40)
	await _snap("lever")


## Somebody plays on the beach, and the next one looks over their shoulder.
func _beach_cabinets() -> void:
	fair.reset()
	world.scoop.reset()
	world.neighbours.reset()
	fair.set_physics_process(true)
	fair.crowd.set_physics_process(true)
	Clock.now = Clock.DAY * 8.3
	var at := Vector3(9.0, world.terrain.height(9.0, -20.0), -20.0)
	var two := Vector3(11.4, world.terrain.height(11.4, -20.0), -20.0)
	base.load_state([[1, FairData.HOOK, Vector3i.ZERO, 0, at, PI, {"top": [[41, "Hazel"]]}], [2, "granny_jar", Vector3i.ZERO, 0, at + Vector3(0.5, 0, 2.6), 0.0, {"sparks": 3000.0}], [3, FairData.CRABS, Vector3i.ZERO, 0, two, PI, {}]])
	base.kitchen.send_to(1)
	hook = base.pieces[1]
	crabs = base.pieces[3]
	main.hud._root.hide()
	me().visible = false
	me().teleport(at + Vector3(-12, 2, 9))


func _dark() -> void:
	await _beach(0.3, 0.9, [["dot", 0], ["hob", 1], ["lotte", 4]])
	base.pieces[2].data.sparks = 0.0
	wheel.data["low"] = true
	wheel.data["spin"] = {"a": 0.9, "at": Clock.now, "v0": FairWheel.SLOW, "v1": FairWheel.SLOW, "t1": Clock.now, "r": 1.0}
	_look(FairWheel.pin(0, 1.0).rotated(Vector3.UP, wheel.yaw) + wheel.pos + Vector3(-0.8, -0.2, -3.6), FairWheel.pin(0, 0.95).rotated(Vector3.UP, wheel.yaw) + wheel.pos + Vector3(0, -1.4, 0), 45.0)
	await _settle(50)
	await _snap("by_hand")


func _ideas() -> void:
	main.hud._root.show()
	me().visible = true
	Ideas.bought = {"cafe": true}
	main.hud.panels.open("shop")
	await _settle(40)
	await _snap("ideas")


# ------------------------------------------------------------------ the arcade

var hook: Base.Piece
var crabs: Base.Piece


func _room(part := 0.55) -> void:
	fair.reset()
	world.scoop.reset()
	world.neighbours.reset()
	fair.set_physics_process(true)
	Clock.now = Clock.DAY * (8.0 + part)
	var f := preload("res://tests/lively_fixture.gd").new()
	f.lively([], false)
	f.prop(FairData.HOOK, Vector3(8.4, 1.3, -51.9), 0.0, {"top": [[96, "Hazel"], [71, "Dot"], [64, "Bram"], [40, "Old Minnow"]], "coins": 24})
	f.prop(FairData.CRABS, Vector3(10.1, 1.3, -51.9), 0.0, {"top": [[14, "Hob"], [9, "Hazel"]]})
	var rows := f.rows.filter(func(r: Array) -> bool: return not (r[1] in ["cafe_icebox", "cafe_sign", "cafe_board"]))
	base.load_state(rows)
	base.kitchen.send_to(1)
	hook = fair.pieces(FairData.HOOK)[0]
	crabs = fair.pieces(FairData.CRABS)[0]
	main.hud._root.hide()
	me().visible = false
	me().teleport(Vector3(6.0, 1.4, -41.0))
	await _settle(50)


func _corner() -> void:
	await _room()
	Clock.now = floorf(Clock.now / 24.0) * 24.0 + 1.0
	_look(Vector3(7.3, 2.75, -48.0), Vector3(9.3, 2.1, -51.9), 50.0)
	await _settle(30)
	await _snap("corner")
	_look(Vector3(11.7, 2.5, -49.4), Vector3(9.3, 2.2, -51.9), 50.0)
	Clock.now = floorf(Clock.now / 24.0) * 24.0 + 8.0
	await _settle(30)
	await _snap("corner2")


func _mine(p: Base.Piece, state: String, to: int) -> void:
	fair.arcade._begin(p.id, [{"peer": 1, "name": "Hazel"}, {} if p == hook else {"box": true, "name": "The cabinet", "skill": 3}], "on")
	var run: ArcadeRun = fair.arcade._runs[p.id]
	run.known(0, 0, 0, ArcadeGame.BRAIN)
	fair.arcade.sessions[p.id].start = Clock.now - to / 30.0
	run.run_to(to, 99999)
	me().teleport(Arcade.stand_at(p, 0) + Vector3.UP * 0.02)
	me().visible = true
	me().camera.make_current()
	main.hud._root.show()
	fair.arcade._last = 0
	await _settle(230)
	await _snap(state)
	_look(p.pos + Vector3(1.9, 1.9, 2.3), p.pos + Vector3(0.1, 1.15, 0.3), 48.0)
	main.hud._root.hide()
	await _settle(30)
	await _snap(state + "_seen")
	main.hud._root.show()
	me().camera.make_current()
	fair.arcade._done(p, fair.arcade.sessions[p.id])
	await _settle(20)
	await _snap(state + "_over")
	fair.arcade._end(p.id)


func _hook() -> void:
	await _room(0.4)
	await _mine(hook, "hook", 700)


func _crabs() -> void:
	await _room()
	await _mine(crabs, "crabs", 520)


func _screens() -> void:
	await _room()
	var sheet := Image.create_empty(ArcadeGame.W * 4 * 3, ArcadeGame.H * 4 * 2, false, Image.FORMAT_RGBA8)
	var i := 0
	for p: Base.Piece in [hook, crabs]:
		var img := Image.create_empty(ArcadeGame.W, ArcadeGame.H, false, Image.FORMAT_RGBA8)
		var run := ArcadeRun.new(p.kind, 7, [3, 2])
		run.known(0, 0, 0, ArcadeGame.BRAIN)
		run.known(1, 0, 0, ArcadeGame.BRAIN)
		for what in 3:
			match what:
				0: fair.arcade._paint_title(img, p)
				1: fair.arcade._paint_list(img, p)
				2:
					run.run_to(40, 999)
					run.game.draw(img)
			var big: Image = img.duplicate()
			big.resize(ArcadeGame.W * 4, ArcadeGame.H * 4, Image.INTERPOLATE_NEAREST)
			sheet.blit_rect(big, Rect2i(Vector2i.ZERO, big.get_size()), Vector2i(what * ArcadeGame.W * 4, i * ArcadeGame.H * 4))
		i += 1
	sheet.save_png(_out.path_join("screens.png"))


func _played() -> void:
	await _room(0.78)
	_look(Vector3(7.3, 2.75, -48.0), Vector3(9.3, 2.1, -51.9), 50.0)
	await _settle(60)
	await _snap("corner_night")


func _people() -> void:
	await _beach_cabinets()
	fair.crowd._bar(1).wait = 0.5
	fair.crowd._bar(3).wait = 0.5
	fair.crowd._rng.seed = 8
	_look(Vector3(13.6, hook.pos.y + 2.3, -26.2), Vector3(10.2, hook.pos.y + 0.9, -20.9), 48.0)
	await until(func() -> bool: return fair.arcade.sessions.has(1) and fair.arcade.sessions.has(3) and not fair.crowd.ready(1).is_empty(), 75.0)
	await _settle(200)
	await _snap("people")
	_look(hook.node.to_global(Vector3(-1.1, 1.75, 2.1)), hook.node.to_global(Vector3(0.0, 1.1, 0.1)), 50.0)
	await _settle(40)
	await _snap("shoulder")
