extends "res://tests/gifts_stage.gd"
## tools/shots.sh /folder little[:name,name]: three odd orange fish, small and big.

const LOOKS := ["close", "bold", "sleepy", "curious", "sizes", "afloat", "grown", "bed", "pier", "night", "stripes", "trench", "trench_scary"]
var made: Array[LittleBody] = []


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
	get_window().content_scale_size = Vector2i(1280, 720)
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 2
	Settings.now.tips = false
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	Save.look_of_me = Wardrobe.of_animal("otter")
	Save.player_name = "Clover"
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	Net.play_solo()
	await get_tree().process_frame
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	world.neighbours.set_physics_process(false)
	world.clock.set_process(false)
	world.add_child(cam)
	cam.far = 900.0
	gifts = world.together.gifts
	_friend(HAZEL, "Hazel", _look("fox", {"neck": ["scarf", 4]}))
	_friend(MOSS, "Moss", _look("rabbit", {"neck": ["scarf", 12], "top": ["tshirt", 14]}))
	Clock.now = Clock.DAY * 3.3
	for scene: String in LOOKS:
		if only.is_empty() or scene in only.split(","):
			_clear()
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


## Without a screen it only walks through the scenes, to find mistakes before a picture run.
func _snap(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("SNAP  ", title)
		return
	await super(title)


func _clear() -> void:
	for one in made:
		one.queue_free()
	made.clear()


func _take(ship: Ship) -> void:
	world.shipyard.ships.erase(ship.id)
	ship.queue_free()


func _one(who: String, grown: float, at: Vector3, yaw := 0.0, pitch := 0.0) -> LittleBody:
	var one := LittleBody.new()
	world.add_child(one)
	one.setup(who, grown)
	one.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), at)
	one.straighten()
	made.append(one)
	return one


## Standing on its own fins on something flat.
func _on(who: String, at: Vector3, yaw: float, curl := 0.0, pitch := 0.0) -> LittleBody:
	var one := _one(who, 0.0, at, yaw, pitch)
	one.global_position.y += one.height() - 0.006
	one.fins = LittleBody.Fins.STAND
	one.rest(curl, 0.75)
	return one


func _away() -> void:
	main.hud._root.hide()
	Controls.clean = true
	me().sitting = false
	me().teleport(PIER + Vector3(0, 0, 18))
	_put(HAZEL, PIER + Vector3(-1.0, 0, 20), 0.0)
	_put(MOSS, PIER + Vector3(1.0, 0, 20), 0.0)


func _close() -> void:
	_away()
	_on("sleepy", PIER + Vector3(-0.42, 0, 0.0), PI + 0.36, -0.5)
	_on("bold", PIER + Vector3(0.0, 0, 0.14), PI - 0.12, 0.4)
	_on("curious", PIER + Vector3(0.42, 0, -0.02), PI - 0.45, 0.7, 0.08)
	made[2].gaze = Vector2(0.3, 0.2)
	_beside(PIER + Vector3(0.10, 0.36, 1.42), PIER + Vector3(0, 0.13, 0), 33.0)
	await wait(0.6)
	await _snap("close")
	_beside(PIER + Vector3(1.05, 0.75, -1.05), PIER + Vector3(0, 0.12, 0.05), 40.0)
	await wait(0.2)
	await _snap("close_back")
	_beside(PIER + Vector3(-1.15, 0.42, 0.55), PIER + Vector3(0.0, 0.13, 0.0), 38.0)
	await wait(0.2)
	await _snap("close_side")


func _portrait(who: String, yaw: float) -> void:
	_away()
	_on(who, PIER, PI + yaw, 0.45 * signf(yaw))
	_beside(PIER + Vector3(0.0, 0.30, 0.95), PIER + Vector3(0, 0.11, 0.0), 36.0)
	await wait(0.6)
	await _snap(who)


func _bold() -> void:
	await _portrait("bold", -0.6)


func _sleepy() -> void:
	await _portrait("sleepy", 0.6)


func _curious() -> void:
	await _portrait("curious", -0.45)


## A clear patch of sea floor for something 12 m long.
func _patch(deep: float) -> Vector3:
	var best := Vector3.ZERO
	var least := INF
	for x in range(-120, 121, 6):
		for z in range(-150, -20, 6):
			var h := world.terrain.height(x, z)
			var bad := absf(h + deep) * 2.0
			for d: Vector2 in [Vector2(14, 0), Vector2(-14, 0), Vector2(0, 12), Vector2(0, -8), Vector2(7, 6), Vector2(-7, 6)]:
				bad += absf(world.terrain.height(x + d.x, z + d.y) - h)
			if absf(x) > 12.0 and bad < least:
				least = bad
				best = Vector3(x, h, z)
	return best


func _diver(id: int, at: Vector3, yaw: float) -> void:
	_put(id, at, yaw)
	world.players[id].swimming = true


func _sizes() -> void:
	_away()
	Clock.now = Clock.DAY * 3.42
	var at := _patch(9.0)
	print("NOTE patch ", at)
	at.y += 3.1
	var ship := world.shipyard._new_ship(71, at + Vector3(4.0, -1.2, 0.6), PI * 0.5, Ship.WALNUT)
	ship.set_physics_process(false)
	_diver(HAZEL, at + Vector3(-5.7, -0.9, 1.2), PI * 0.5 + 0.3)
	_one("curious", 0.0, at + Vector3(-4.3, -0.6, 1.2), PI * 0.5 + 0.2)
	_one("sleepy", 1.0, at + Vector3(-2.7, -1.1, 0.2), PI * 0.5 + 0.2)
	_one("bold", 2.0, at + Vector3(-4.0, 0.35, -2.2), PI * 0.5 + 0.1)
	_one("curious", 3.0, at + Vector3(-4.4, 2.05, -4.4), PI * 0.5 + 0.1)
	for one in made:
		one.pace = 0.35
	me().teleport(at + Vector3(0, 2, 16))
	me().swimming = true
	_beside(at + Vector3(-0.9, 0.9, 8.4), at + Vector3(-0.2, 0.55, -1.0), 62.0)
	await wait(1.0)
	await _snap("sizes")
	_take(ship)


## The same four beside the pier, seen from its lamp post.
func _afloat() -> void:
	_away()
	Clock.now = Clock.DAY * 3.40
	_put(HAZEL, Vector3(1.0, Scenery.DECK + 0.02, -51.0), -PI * 0.5)
	world.players[HAZEL].pitch = -0.5
	var ship := world.shipyard._new_ship(72, Vector3(4.0, Ocean.height(4.0, -50.6) - Ship.FLOAT_SET, -50.6), PI, Ship.WALNUT)
	ship.set_physics_process(false)
	_on("curious", Vector3(1.05, Scenery.DECK, -49.9), PI + 0.5, 0.5)
	var row := [["sleepy", 1.0, 6.6], ["bold", 2.0, 8.9], ["curious", 3.0, 12.7]]
	for r: Array in row:
		var one := _one(r[0], r[1], Vector3(r[2], 0.0, -50.4), PI + 0.10)
		for i in 90:
			one.global_transform = Transform3D(Basis(Vector3.UP, PI + 0.22 * sin(i * 0.06 + r[2])), one.global_position + Vector3(0, 0, one.shape.long * 0.004))
			one.follow(0.05)
		one.global_position += Vector3(r[2], 0, -50.4) - one.global_position + Vector3.UP * (Ocean.height(r[2], -50.4) + one.shape.h * [0.0, 0.62, 0.40, 0.45][int(r[1])])
		for i in 60:
			one.follow(0.05)
		one.gaze = Vector2(0, 0.4)
	_beside(Vector3(6.2, 7.4, -40.2), Vector3(7.6, -0.4, -52.2), 56.0)
	await wait(0.8)
	await _snap("afloat")
	_beside(Vector3(7.2, 14.5, -47.0), Vector3(7.2, 0.0, -54.4), 56.0)
	await wait(0.3)
	await _snap("afloat_above")
	_take(ship)


func _grown() -> void:
	_away()
	Clock.now = Clock.DAY * 3.42
	var at := _patch(9.0) + Vector3.UP * 3.6
	_diver(HAZEL, at + Vector3(-3.6, 0.6, 3.2), 0.9)
	var one := _one("bold", 3.0, at, 0.9)
	for i in 60:
		one.global_transform = Transform3D(Basis(Vector3.UP, 0.9 - 0.8 * i / 60.0), at + Vector3(sin(i * 0.02), 0, 0))
		one.follow(0.05)
	me().teleport(at + Vector3(0, 2, 16))
	me().swimming = true
	_beside(at + Vector3(-5.2, 1.6, -6.0), at + Vector3(0.0, 0.0, 1.0), 56.0)
	await wait(0.6)
	await _snap("grown")


func _bed() -> void:
	_away()
	Clock.now = Clock.DAY * 3.30
	world.base.load_state([_piece(1, "bed", PIER, 0.0), _piece(2, "lamp", PIER + Vector3(0.95, 0, -0.9), 0.0)])
	world.together.snug.rows = {1: [HAZEL, 0]}
	_put(HAZEL, PIER + Vector3(0, 0.5, 0), 0.0).asleep = true
	var one := _one("sleepy", 0.0, PIER + Vector3(0.20, 0.548, 0.80), PI + 1.05)
	one.global_position.y += one.height()
	one.asleep = 1.0
	one.fins = LittleBody.Fins.TUCK
	one.flare = 0.35
	one.rest(-3.1, 0.0, 1.0)
	_beside(PIER + Vector3(1.0, 1.55, 2.5), PIER + Vector3(0.08, 0.68, 0.35), 36.0)
	await wait(1.0)
	await _snap("bed")
	_beside(PIER + Vector3(0.62, 1.22, 1.78), PIER + Vector3(0.13, 0.64, 0.78), 34.0)
	await wait(0.2)
	await _snap("bed_near")
	world.players[HAZEL].asleep = false
	world.base.load_state([])


func _pier() -> void:
	_away()
	Clock.now = Clock.DAY * 3.40
	var edge := Vector3(1.45, Scenery.DECK + 0.02, -53.6)
	_put(HAZEL, edge + Vector3(-0.35, 0, 0), -PI * 0.5)
	world.players[HAZEL].pitch = -0.7
	var at := Vector3(3.4, Ocean.height(3.4, -53.9) + 0.29, -53.9)
	var one := _one("bold", 1.0, at, PI * 0.5 + 0.15, 0.66)
	for i in 80:
		one.follow(0.05)
	one.gaze = Vector2(0.0, 0.4)
	_beside(edge + Vector3(-1.5, 1.75, 2.3), Vector3(2.9, 0.55, -54.1), 48.0)
	await wait(0.6)
	await _snap("pier")
	_put(HAZEL, edge + Vector3(-0.35, 0, 2.6), -PI * 0.5)
	_beside(edge + Vector3(-0.35, 1.30, -0.1), at + Vector3(0, 0.1, 0), 40.0)
	await wait(0.3)
	await _snap("pier_eyes")
	Clock.now = Clock.DAY * 3.70
	await wait(0.4)
	await _snap("pier_dusk")


func _night() -> void:
	_away()
	Clock.now = Clock.DAY * 3.93
	var edge := Vector3(1.45, Scenery.DECK + 0.02, -53.6)
	_put(HAZEL, edge + Vector3(-0.35, 0, 0), -PI * 0.5)
	var one := _one("curious", 2.0, Vector3(4.7, Ocean.height(4.7, -54.0) + 0.30, -54.0), PI * 0.5 + 0.3, 0.42)
	for i in 80:
		one.follow(0.05)
	one.awake = 1.0
	one.gaze = Vector2(0.0, 0.3)
	_beside(edge + Vector3(-1.5, 1.9, 2.6), Vector3(4.3, 0.5, -54.2), 54.0)
	await wait(0.6)
	await _snap("night")


func _stripes() -> void:
	_away()
	Clock.now = Clock.DAY * 3.93
	var at := _patch(9.0) + Vector3.UP * 3.6
	var one := _one("bold", 2.0, at, 1.1)
	one.awake = 1.0
	_diver(HAZEL, at + Vector3(3.9, 1.5, -0.6), 0.5)
	me().teleport(at + Vector3(0, 2, 16))
	me().swimming = true
	_beside(at + Vector3(-2.2, 1.7, 5.4), at + Vector3(1.3, -0.1, 0.6), 56.0)
	await wait(0.6)
	await _snap("stripes")


func _trench_at(scary: bool) -> void:
	_away()
	Net.set_rule("scary", scary)
	Clock.now = Clock.DAY * 3.42
	var l := world.lurker
	l.head = Vector3(4, -27, -82)
	l.net_head = l.head
	l.heading = Vector3(-0.8, 0.05, 0.6).normalized()
	l.mode = Lurker.Mode.CHARGE if scary else Lurker.Mode.VISIT
	l._timer = 99.0
	l._body.global_position = l.head
	l._body.basis = Basis.looking_at(l.heading.rotated(Vector3.UP, 0.9))
	l._body.straighten()
	_diver(HAZEL, Vector3(-3.6, -26.4, -80.8), -1.9)
	me().teleport(Vector3(0, -26, -60))
	me().swimming = true
	me().oxygen = Save.tank_seconds()
	_beside(Vector3(-7.6, -25.2, -76.4), Vector3(5.6, -27.4, -84.5), 62.0)
	await wait(2.0)
	await _snap("trench_scary" if scary else "trench")
	Net.set_rule("scary", false)


func _trench() -> void:
	await _trench_at(false)


func _trench_scary() -> void:
	await _trench_at(true)
