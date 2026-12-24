extends "res://tests/gifts_stage.gd"
## tools/shots.sh /folder little[:name,name]: three odd orange fish, small and big.

const LOOKS := ["close", "bold", "sleepy", "curious", "sizes", "afloat", "grown", "bed", "pier", "night", "stripes", "trench", "trench_scary",
	"bucket", "net", "pot", "sink", "boat", "basket", "bowls", "line", "own_bed", "float", "hats", "raft", "cushion", "warm", "harbour", "asleep", "peek", "own_peek", "own_nest", "window",
	"ride", "ride_eyes", "ride_under", "ride_leap", "jetty", "tow", "tow_deep", "stuck", "brings", "light", "on_deck"]
const SEA := Vector3(34.0, 0.0, -64.0)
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
	world.little.reset()
	world.little.set_physics_process(false)
	world.base.load_state([])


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



# ------------------------------------------------------------------ living with them

## Puts one of them into the world, that many good days old.
func _have(days: int, at: Vector3, yaw := 0.0, doing := LittleOne.Do.SIT, title := "") -> LittleOne:
	var l := world.little
	var one := LittleOne.new(l, l.ones.size(), LittleOne.fresh(8))
	one.record.days = days
	one.record.name = title
	one.at = at
	one.yaw = yaw
	one.doing = doing
	one.resize()
	one.wet = not one.small()
	l.ones.append(one)
	return one


func _show_all(seconds := 1.0) -> void:
	world.little._dress_left = 0.0
	for i in 4:
		world.little._dress_left = 0.0
		await get_tree().process_frame
	await wait(seconds)


func _turned_up(n: int, row: Dictionary) -> void:
	_away()
	for i in n:
		_have(0, Vector3(0, -40, -300))
	world.little.waiting = row
	world.little.turnup.show_it(row)


func _bucket() -> void:
	Clock.now = Clock.DAY * 7.12
	_turned_up(0, LittleTurnup._row(0, "bucket", LittleTurnup.BUCKETS[0], 0.4))
	Clock.now += 4.2 - fposmod(Clock.now, 5.5) + 1.9
	var at := LittleTurnup.BUCKETS[0]
	_put(HAZEL, at + Vector3(-1.45, 0, -0.35), -1.75)
	world.players[HAZEL].pitch = -0.6
	_beside(at + Vector3(-0.55, 1.0, 2.6), at + Vector3(-0.6, 0.5, 0.0), 42.0)
	await _show_all(0.8)
	await _snap("bucket")
	_put(HAZEL, PIER + Vector3(0, 0, 20), 0.0)
	me().teleport(at + Vector3(-0.35, 0.02, 1.7))
	_own_eyes()
	await wait(0.5)
	for i in 4:
		face(at + Vector3.UP * 0.3)
		await get_tree().physics_frame
	await _snap("bucket_eyes")


func _net() -> void:
	Clock.now = Clock.DAY * 20.2
	_away()
	var row := {}
	for i in 40:
		row = world.little.turnup.choose(1)
		if not row.is_empty():
			break
	_turned_up(1, row)
	_beside(row.at + Vector3(0.9, 0.85, 1.3), row.at + Vector3(0, 0.12, 0), 40.0)
	await _show_all(1.0)
	await _snap("net")


func _pot() -> void:
	Clock.now = Clock.DAY * 20.2
	_turned_up(1, LittleTurnup._row(1, "pot", Vector3(4.2, 0, -56), 0.8, 1))
	_beside(Vector3(3.0, 1.5, -54.6), Vector3(4.2, 0.1, -56), 40.0)
	await _show_all(1.0)
	await _snap("pot")


func _sink() -> void:
	Clock.now = Clock.DAY * 32.2
	world.base.load_state([_piece(1, "kitchen", PIER, 0.0)])
	_turned_up(2, LittleTurnup._row(2, "sink", PIER + LittleTurnup.SINK, 0.5, 1))
	_beside(PIER + Vector3(-0.25, 1.75, 1.45), PIER + Vector3(-0.47, 0.98, 0), 36.0)
	await _show_all(1.4)
	await _snap("sink")


func _boat() -> void:
	Clock.now = Clock.DAY * 32.2
	var at := world.little.turnup.boat_seat()
	_turned_up(2, LittleTurnup._row(2, "boat", at, 2.2))
	var out := world.little.turnup._aboard().basis
	_beside(at + out * Vector3(1.35, 1.25, 0.95), at + out * Vector3(-0.1, 0.05, 0), 44.0)
	await _show_all(1.4)
	await _snap("boat")


## Somewhere on the home island a basket fits.
func _garden() -> Vector3:
	for z in range(-22, -8, 2):
		for x in range(2, 14, 2):
			var p := Vector3(x, world.terrain.height(x, z), z)
			if world.base._why_not_free("workbench", p, 0.0).is_empty():
				return p
	return Vector3(6, world.terrain.height(6, -18), -18)


func _basket() -> void:
	_away()
	Clock.now = Clock.DAY * 9.3
	var at := _garden()
	world.base.load_state([_piece(1, LittleCare.BASKET, at, 0.0)])
	world.little.find_nests()
	var nest := world.little.basket()
	var a := _have(1, at + Vector3(-0.85, 0, 0.75), 2.7)
	a.record.meals = [["catch:" + str(FishDB.get_species(0).id), 1.0], ["catch:" + str(FishDB.get_species(1).id), 1.0]]
	var b := _have(0, at + Vector3(0.95, 0, 0.55), -2.5)
	b.record.meals = [["grilled_fish", 1.0]]
	var c := _have(0, LittleNest.nap_at(nest, 2), 2.4, LittleOne.Do.SLEEP)
	c.record.meals = [["honey", 1.0], ["chocolate", 1.0], ["smore", 1.0]]
	for one: LittleOne in [a, b]:
		one.at.y = world.base._surface_under(one.at)
	world.little.dress_nests()
	_put(HAZEL, at + Vector3(-1.9, 0, -0.6), -1.75)
	world.players[HAZEL].pitch = -0.4
	_beside(at + Vector3(0.6, 1.25, 2.7), at + Vector3(-0.15, 0.25, 0.1), 44.0)
	await _show_all(1.6)
	await _snap("basket")
	_beside(at + Vector3(0.1, 0.95, 1.65), at + Vector3(0.0, 0.15, 0.35), 42.0)
	await wait(0.2)
	await _snap("bowls")


func _bowls() -> void:
	pass


func _line() -> void:
	_away()
	Clock.now = Clock.DAY * 9.3
	for i in 3:
		var one := _have([2, 1, 0][i], PIER + Vector3([-0.12, 0.10, -0.05][i], 0, 1.3 + i * 0.95), 0.0, LittleOne.Do.WALK)
		one._hop = i * 1.1
	var p := _put(HAZEL, PIER + Vector3(0, 0, 0), 0.0)
	await _show_all(0.4)
	for i in 14:
		for one: LittleOne in world.little.ones:
			one.at.z -= 0.09
		p.net_position.z -= 0.09
		p.global_position.z -= 0.09
		await get_tree().process_frame
	_beside(PIER + Vector3(2.9, 1.25, -2.9), PIER + Vector3(-0.1, 0.45, -0.1), 46.0)
	for i in 5:
		for one: LittleOne in world.little.ones:
			one.at.z -= 0.09
		p.net_position.z -= 0.09
		p.global_position.z -= 0.09
		await get_tree().process_frame
	await _snap("line")


func _own_bed() -> void:
	_away()
	Clock.now = Clock.DAY * 9.85
	world.base.load_state([_piece(1, "big_bed", PIER, 0.0), _piece(2, "lamp", PIER + Vector3(1.6, 0, -0.9), 0.0)])
	world.together.snug.rows = {1: [HAZEL, MOSS]}
	for id: int in [HAZEL, MOSS]:
		_put(id, PIER + Vector3(0, 0.5, 0), 0.0).asleep = true
	var bed: Base.Piece = world.base.pieces[1]
	for i in 3:
		var one := _have([2, 1, 0][i], LittleNest.on_bed(bed, i), PI + 1.05, LittleOne.Do.BED)
		one.wet = false
	_beside(PIER + Vector3(-0.9, 2.2, 3.2), PIER + Vector3(0.0, 0.6, 0.35), 42.0)
	await _show_all(2.0)
	await _snap("own_bed")
	for id: int in [HAZEL, MOSS]:
		world.players[id].asleep = false


func _float() -> void:
	_away()
	Clock.now = Clock.DAY * 9.4
	var to := Vector3(5.2, 0.0, -54.0)
	var p := _put(HAZEL, Vector3(1.0, Scenery.DECK, -54.0), -PI * 0.5)
	p.held = "rod"
	p.line = Player.Line.OUT
	p.bobber = to
	p.hook = to + Vector3.DOWN * 2.0
	var one := _have(0, to + Vector3(0.75, LittleOne.FLOATS, 0.35), 1.1, LittleOne.Do.CHASE)
	one.wet = true
	var two := _have(3, to + Vector3(-0.2, 0.10, 1.9), 0.15, LittleOne.Do.CHASE)
	two.pitch = 0.2
	_beside(Vector3(2.6, 1.9, -50.4), Vector3(4.6, 0.2, -53.6), 48.0)
	await _show_all(1.2)
	world.little._boop(1, to)
	await wait(0.3)
	await _snap("float")
	p.line = Player.Line.NONE


func _hats() -> void:
	_away()
	Clock.now = Clock.DAY * 9.3
	for i in 3:
		var one := _have([0, 1, 0][i], PIER + Vector3(-0.55 + 0.55 * i, 0, 0.1 * (i % 2)), PI + [0.3, -0.1, -0.4][i])
		one.record.hat = ["pet_party", "pet_wizard", "pet_sleep"][i]
	_beside(PIER + Vector3(0.05, 0.55, 1.75), PIER + Vector3(0, 0.2, 0), 38.0)
	await _show_all(1.0)
	await _snap("hats")


func _with_raft(stage: int, days: Array, title: String, from: Vector3, look: Vector3, fov := 46.0, off := 0.0) -> void:
	_away()
	Clock.now = Clock.DAY * 15.35
	var l := world.little
	l.stage = stage
	l.sea_home = SEA
	world.base.load_state([_piece(1, LittleCare.RAFT, SEA, 0.4)])
	l.find_nests()
	for i in days.size():
		var one := _have(days[i], SEA)
		var a := 0.5 + i * 2.1
		one.at = SEA + Vector3(sin(a), 0, cos(a)) * (l.nest_wide() + one.shape.h * 1.5 + 1.0 + off) + Vector3.UP * one.shape.h * 0.45
		one.yaw = a + PI * 0.5 + 0.9
		one.doing = LittleOne.Do.SWIM
		one.record.meals = [[["catch:" + str(FishDB.get_species(1).id), "grilled_fish", "honey"][i], 1.0]]
	l.dress_nests()
	_diver(HAZEL, SEA + Vector3(-4.6, -0.95, 3.4), -0.9)
	_beside(SEA + from, SEA + look, fov)
	await _show_all(1.4)
	await _snap(title)


func _raft() -> void:
	await _with_raft(0, [], "raft", Vector3(-3.4, 2.7, 4.6), Vector3(0, 0.1, 0))


func _cushion() -> void:
	await _with_raft(1, [6, 3], "cushion", Vector3(-4.2, 3.4, 6.2), Vector3(0.2, 0.0, 0))


func _warm() -> void:
	await _with_raft(2, [18, 14, 5], "warm", Vector3(-5.5, 4.8, 8.8), Vector3(0.3, 0.0, 0), 52.0)


func _harbour() -> void:
	await _with_raft(3, [35, 24, 15], "harbour", Vector3(-9.0, 7.0, 12.5), Vector3(0.5, 0.0, 0), 56.0, 2.2)
	_beside(SEA + Vector3(-3.4, 2.9, 5.4), SEA + Vector3(0.2, 0.3, 0), 58.0)
	await wait(0.2)
	await _snap("harbour_close")


func _asleep() -> void:
	_away()
	var l := world.little
	l.stage = 3
	l.sea_home = SEA
	world.base.load_state([_piece(1, LittleCare.RAFT, SEA, 0.4)])
	l.find_nests()
	Clock.now = Clock.DAY * 60.84
	for i in 3:
		_have(35, SEA)
	for one: LittleOne in l.ones:
		one.at = l.ring_spot(one)
		var way := (SEA - one.at).cross(Vector3.UP).normalized()
		one.yaw = atan2(-way.x, -way.z)
		one.doing = LittleOne.Do.SLEEP
	l.dress_nests()
	_beside(SEA + Vector3(-6.0, 12.0, 12.0), SEA + Vector3(0, 0, 0.5), 60.0)
	await _show_all(3.5)
	await _snap("asleep")
	Clock.now = Clock.DAY * 60.06
	await wait(0.6)
	await _snap("asleep_dawn")


func _peek() -> void:
	_away()
	var l := world.little
	l.sea_home = SEA
	l.stage = 2
	Clock.now = Clock.DAY * 30.4
	var edge := Vector3(1.05, Scenery.DECK + 0.02, -55.0)
	_put(HAZEL, edge, -PI * 0.5)
	world.players[HAZEL].pitch = -0.5
	for i in 2:
		var one := _have([20, 5][i], SEA)
		var spot := Vector3([3.3, 2.7][i], one.shape.h * 0.42, [-54.6, -57.2][i])
		one.at = spot
		one.doing = LittleOne.Do.PEEK
		var to := edge + Vector3.UP * Player.EYE - spot
		one.yaw = atan2(-to.x, -to.z)
		one.pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()) * 0.75, 0.1, 0.72)
	_beside(Vector3(-0.6, 2.9, -52.0), Vector3(2.6, 0.5, -55.4), 50.0)
	await _show_all(1.2)
	await _snap("peek")


func _own_peek() -> void:
	await _peek()
	_put(HAZEL, PIER + Vector3(0, 0, 20), 0.0)
	Save.bag = []
	Save.receive_fish(ShopDay.wanted(world), FishDB.get_species(ShopDay.wanted(world)).weight.x + 0.1)
	world.little.ones[0].record.name = "Pip"
	me().teleport(Vector3(1.05, Scenery.DECK + 0.02, -55.0))
	me().hold_item("catch:" + str(FishDB.get_species(ShopDay.wanted(world)).id))
	_own_eyes()
	await wait(0.6)
	for i in 4:
		face(world.little.ones[0].body.global_position)
		await get_tree().physics_frame
	await _snap("own_peek")


func _own_nest() -> void:
	await _basket()
	_put(HAZEL, PIER + Vector3(0, 0, 20), 0.0)
	var nest := world.little.basket()
	world.little.ones[2].record.name = "Moonbean"
	Save.give({"honey": 3})
	me().teleport(nest.pos + Vector3(0.2, 0.1, 2.0))
	me().hold("rod")
	_own_eyes()
	await wait(0.6)
	for i in 4:
		face(nest.pos + Vector3(-0.35, 0.1, 0.5))
		await get_tree().physics_frame
	await _snap("own_nest")


func _window() -> void:
	_have(0, PIER + Vector3(0.4, 0, -1.4), PI)
	_own_eyes()
	me().teleport(PIER + Vector3(0, 0.02, 0.6))
	me().hold("hammer")
	await _show_all(0.4)
	main.hud.panels.tab = "Garden"
	me().hands.wants_panel.emit("build", 0)
	await wait(0.4)
	main.hud.panels._scroll.scroll_vertical = 100000
	await wait(0.3)
	await _snap("window_build")
	main.hud.panels.close()
	me().hold("hand")
	world.pets.open(Vector3i(PetTarget.LITTLE, 0, 0))
	await wait(0.4)
	await _snap("window_choices")
	world.pets.answer(2)
	await wait(0.4)
	await _snap("window_name")
	main.hud.panels.close()


# ------------------------------------------------------------------ on their backs, and what they do

## So many of us on one of them, me in front or behind.
func _seated(n: int, crew: Array) -> LittleRide:
	var l := world.little
	var ride := l.rides[n]
	if not Net.roster.has(4):
		_friend(4, "Clover", _look("cat", {"neck": ["scarf", 9]}))
		_friend(5, "Clover", _look("sheep", {"top": ["tshirt", 3]}))
		await get_tree().process_frame
	ride.set_physics_process(false)
	for i in crew.size():
		ride.crew[i] = crew[i]
		world.shipyard.riders[crew[i]] = ride
		world.players[crew[i]].held = "hand"
		world.players[crew[i]].pitch = 0.0
	l.ones[n].doing = LittleOne.Do.CARRY
	ride.global_position = l.ones[n].at
	ride.rotation.y = l.ones[n].yaw
	return ride


## Swims with them for a while, as somebody's keys would do it.
func _go(ride: LittleRide, seconds: float, speed: float, turn := 0.0, climb := 0.0) -> void:
	for i in int(seconds * Engine.physics_ticks_per_second):
		var delta := 1.0 / Engine.physics_ticks_per_second
		ride.spin = lerpf(ride.spin, turn, 0.08)
		ride.rotation.y -= ride.spin * delta
		ride.motion = ride.motion.lerp(-ride.basis.z * speed + Vector3.UP * climb, 0.06)
		ride.global_position += ride.motion * delta
		ride.little.ones[ride.n].at = ride.global_position
		for peer: int in ride.crew:
			if peer > 0 and world.players[peer] != me():
				world.players[peer].yaw = ride.rotation.y + [0.0, 0.35, -0.5, 0.2, -0.15, 0.4, -0.4, 0.0][ride.rider(peer)]
		await get_tree().physics_frame


func _follow(ride: LittleRide, from: Vector3, to: Vector3, fov: float) -> void:
	var at := Transform3D(Basis(Vector3.UP, ride.rotation.y), ride.global_position)
	_beside(at * from, at * to, fov)


func _ride() -> void:
	_away()
	Clock.now = Clock.DAY * 30.30
	_have(13, Vector3(18, 0.25, -72), 0.7, LittleOne.Do.LIE)
	var ride := await _seated(0, [HAZEL, MOSS, 4, 5])
	await _show_all(0.6)
	await _go(ride, 2.4, 6.0, 0.15)
	_follow(ride, Vector3(5.6, 1.9, -2.4), Vector3(0, 0.75, 1.0), 42.0)
	await _go(ride, 0.05, 6.0, 0.15)
	await _snap("ride")
	_follow(ride, Vector3(0.8, 3.1, 8.6), Vector3(0, 0.6, -0.8), 46.0)
	await _go(ride, 0.05, 6.0, 0.5)
	await _snap("ride_behind")
	_clear_crew(ride)


func _clear_crew(ride: LittleRide) -> void:
	ride.empty()
	ride.set_physics_process(true)


func _ride_eyes() -> void:
	_away()
	Clock.now = Clock.DAY * 30.35
	_have(13, Vector3(24, 0.25, -78), 0.35, LittleOne.Do.LIE, "Pip")
	var ride := await _seated(0, [me().id, HAZEL, MOSS])
	_own_eyes()
	me().yaw = ride.rotation.y
	me().pitch = -0.16
	await _show_all(0.4)
	await _go(ride, 2.0, 6.5, 0.0)
	await _snap("ride_front_eyes")
	await _go(ride, 0.8, 6.5, 0.9)
	await _snap("ride_turn_eyes")
	me().yaw = ride.rotation.y + PI - 0.25
	me().pitch = -0.10
	await _go(ride, 0.3, 6.5, 0.0)
	await _snap("ride_back_eyes")
	_clear_crew(ride)
	ride = await _seated(0, [HAZEL, MOSS, me().id])
	me().yaw = ride.rotation.y - 0.3
	me().pitch = -0.12
	await _go(ride, 1.2, 6.5, 0.0)
	await _snap("ride_third_eyes")
	_clear_crew(ride)


func _ride_under() -> void:
	_away()
	Clock.now = Clock.DAY * 30.35
	_have(13, Vector3(46, -7.0, -96), 0.9, LittleOne.Do.LIE)
	var ride := await _seated(0, [HAZEL, MOSS, 4, 5])
	await _show_all(0.6)
	await _go(ride, 2.2, 6.0, 0.35, -0.6)
	_follow(ride, Vector3(-5.2, 1.6, -4.6), Vector3(0, 0.6, 0.7), 48.0)
	await _go(ride, 0.05, 6.0, 0.35, -0.6)
	await _snap("ride_under")
	_clear_crew(ride)
	ride = await _seated(0, [me().id, HAZEL, MOSS])
	_own_eyes()
	me().yaw = ride.rotation.y
	me().pitch = -0.14
	await _go(ride, 1.0, 6.0, 0.0, -0.8)
	await _snap("ride_under_eyes")
	_clear_crew(ride)


func _ride_leap() -> void:
	_away()
	Clock.now = Clock.DAY * 30.62
	_have(35, Vector3(40, 0.3, -90), 0.9, LittleOne.Do.LIE)
	var ride := await _seated(0, [HAZEL, MOSS, 4, 5])
	await _show_all(0.6)
	await _go(ride, 1.6, 8.5, 0.0, 0.0)
	var up := 6.2
	for i in 38:
		up -= 9.0 / 60.0
		ride.motion = -ride.basis.z * 8.5 + Vector3.UP * up
		ride.global_position += ride.motion / 60.0
		await get_tree().physics_frame
	_follow(ride, Vector3(11.5, 0.4, -3.0), Vector3(0, 0.9, 2.6), 50.0)
	await get_tree().physics_frame
	await _snap("ride_leap")
	_clear_crew(ride)


func _jetty() -> void:
	_away()
	Clock.now = Clock.DAY * 60.36
	var one := _have(35, Vector3(3.3, 0.46, -60.0), 0.0, LittleOne.Do.LIE)
	one.seen = one.at
	var ride := await _seated(0, [HAZEL, 4, MOSS, 5])
	for id: int in [HAZEL, MOSS]:
		world.players[id].held = "rod"
		world.players[id].yaw = -1.1
	world.players[4].yaw = 0.9
	world.players[5].yaw = -0.4
	ride.motion = Vector3.ZERO
	await _show_all(1.6)
	_beside(Vector3(12.2, 3.7, -61.5), Vector3(2.8, 0.7, -56.2), 46.0)
	await wait(0.4)
	await _snap("jetty")
	_clear_crew(ride)
	me().teleport(Vector3(0.9, Scenery.DECK + 0.02, -56.6))
	_own_eyes()
	await wait(0.6)
	for i in 5:
		face(ride.back_at(2).origin)
		await get_tree().physics_frame
	await _snap("jetty_eyes")


func _tow() -> void:
	_away()
	Clock.now = Clock.DAY * 30.33
	var one := _have(6, SEA)
	var ship := _new_ship(9, Vector3(30, 0, -92), 0.9, Ship.WILLOW)
	await wait(0.4)
	ship.crew[0] = HAZEL
	world.shipyard.riders[HAZEL] = ship
	one.record.pulls = 9
	one.doing = LittleOne.Do.PULL
	one.at = ship.to_global(Vector3(0, 0, -9))
	for i in 160:
		ship.motion = -ship.basis.z * 5.0
		ship.global_position += ship.motion / 60.0
		ship.target = ship.global_position
		await get_tree().physics_frame
	_beside(ship.to_global(Vector3(-8.5, 3.4, -11.5)), ship.to_global(Vector3(0, 0.7, -3.2)), 52.0)
	await _snap("tow")
	_beside(ship.to_global(Vector3(3.0, 2.6, -9.2)), ship.to_global(Vector3(0, 0.2, -5.6)), 46.0)
	await _snap("tow_close")
	world.shipyard.riders.erase(HAZEL)
	_take(ship)


func _tow_deep() -> void:
	_away()
	Clock.now = Clock.DAY * 30.33
	var one := _have(13, SEA)
	var ship := _new_ship(9, Vector3(40, -7, -104), 0.9, Ship.COCONUT)
	await wait(0.4)
	ship.crew[0] = HAZEL
	world.shipyard.riders[HAZEL] = ship
	one.record.pulls = 9
	one.doing = LittleOne.Do.PULL
	one.at = ship.to_global(Vector3(0, 0, -9))
	for i in 160:
		ship.motion = -ship.basis.z * 4.0
		ship.global_position += ship.motion / 60.0
		ship.target = ship.global_position
		await get_tree().physics_frame
	_beside(ship.to_global(Vector3(-9.0, 2.0, -13.5)), ship.to_global(Vector3(0, 0.2, -4.2)), 56.0)
	await _snap("tow_deep")
	world.shipyard.riders.erase(HAZEL)
	_take(ship)


func _new_ship(id: int, at: Vector3, yaw: float, kind: String) -> Ship:
	return world.shipyard._new_ship(id, at, yaw, kind)


func _stuck() -> void:
	_away()
	Clock.now = Clock.DAY * 9.3
	var small := _have(0, PIER + Vector3(-0.1, 0, 0.1), PI + 0.35)
	small.record.stuck = "bucket"
	_put(HAZEL, PIER + Vector3(-0.95, 0, 0.45), -1.2)
	world.players[HAZEL].pitch = -0.7
	_beside(PIER + Vector3(1.15, 0.75, 1.75), PIER + Vector3(-0.2, 0.35, 0.1), 40.0)
	await _show_all(1.0)
	await _snap("stuck_bucket")
	_clear()
	for row: Array in [["pot", 5, 2.0], ["ring", 13, 3.0]]:
		var one := _have(row[1], Vector3(26, 0.3, -74.0), 1.9, LittleOne.Do.LIE)
		one.record.stuck = row[0]
		one.seen = one.at
		var way := Vector3.FORWARD.rotated(Vector3.UP, 1.9)
		_beside(one.at + way * float(row[2]) + way.rotated(Vector3.UP, -0.9) * float(row[2]) * 0.9 + Vector3.UP * 0.9, one.at + Vector3(0, 0.1, 0), 44.0)
		await _show_all(1.4)
		await _snap("stuck_" + row[0])
		_clear()


func _brings() -> void:
	_away()
	Clock.now = Clock.DAY * 9.3
	var small := _have(1, PIER + Vector3(0.1, 0, 0.0), PI + 0.15, LittleOne.Do.SIT, "Pip")
	small.record.brings = "driftwood"
	_own_eyes()
	me().teleport(PIER + Vector3(0.0, 0.02, 1.7))
	await _show_all(0.8)
	for i in 5:
		face(small.body.global_position)
		await get_tree().physics_frame
	await _snap("brings_eyes")
	_away()
	_beside(PIER + Vector3(0.45, 0.42, 1.15), PIER + Vector3(0.08, 0.14, 0), 38.0)
	await wait(0.4)
	await _snap("brings")
	_clear()
	var one := _have(13, Vector3(3.4, 0.33, -55.0), PI * 0.5, LittleOne.Do.PEEK)
	one.record.brings = "crystal"
	one.pitch = 0.4
	one.seen = one.at
	_put(HAZEL, Vector3(1.0, Scenery.DECK, -55.0), -PI * 0.5)
	_beside(Vector3(2.0, 2.0, -51.6), Vector3(2.4, 0.8, -55.0), 44.0)
	await _show_all(1.2)
	await _snap("brings_big")


func _light() -> void:
	_away()
	Clock.now = Clock.DAY * 30.86
	var p := _put(HAZEL, Vector3(-1.0, Scenery.DECK, -56.0), 1.45)
	p.lamp = true
	p.pitch = -0.30
	var spot := world.little.light_on_water(p)
	var one := _have(3, spot + Vector3(-1.2, 0.08, 0.5), -1.1, LittleOne.Do.CHASE)
	one.wet = true
	one.seen = one.at
	_beside(Vector3(-1.0, 3.2, -49.6), spot + Vector3(2.0, 0.2, 0.4), 50.0)
	await _show_all(1.4)
	await _snap("light")
	p.lamp = false


## Three small ones on the Willow's deck, with whoever they came with.
func _on_deck() -> void:
	_away()
	Clock.now = Clock.DAY * 9.32
	var ship := _new_ship(9, Vector3(30, 0, -92), 0.9, Ship.WILLOW)
	await wait(0.4)
	ship.crew[1] = HAZEL
	world.shipyard.riders[HAZEL] = ship
	var p: Player = world.players[HAZEL]
	p.deck.stand(Vector3(0, 0, -0.6), ship)
	p.yaw = ship.rotation.y + 0.4
	var i := 0
	for spot: Vector3 in [Vector3(0.95, 0, -0.9), Vector3(-0.9, 0, -0.2), Vector3(0.5, 0, 0.6)]:
		var one := _have([2, 0, 1][i], ship.global_position)
		one.wet = false
		one.deck = 9
		one.deck_at = Vector3(spot.x, ship.deck_height(spot), spot.z)
		one.deck_yaw = atan2(spot.x, spot.z + 0.6)
		LittleAboard.place(one, ship)
		i += 1
	_beside(ship.to_global(Vector3(2.6, 2.5, -5.2)), ship.to_global(Vector3(0, 0.75, -0.3)), 42.0)
	await _show_all(1.4)
	await _snap("on_deck")
	p.deck.sit()
	world.shipyard.riders.erase(HAZEL)
	_take(ship)
