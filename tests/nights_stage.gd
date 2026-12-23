extends Bot
## Pictures of the six night places: tools/shots.sh /folder nights[:day_1,night_4,cards]
## Besides the ones in VIEWS there's wake_1 to wake_6 (early in a round), near_1 to near_6 (close by),
## and any moment of any place as at_4@0.31.

const VIEWS := ["day_1", "day_2", "day_3", "day_4", "day_5", "day_6", "night_1", "night_2", "night_3", "night_4", "night_5", "night_6", "window_1", "window_4", "cards", "globe"]
## For each place: how far off the camera stands, how high, how high it looks, how wide, and
## how far round from the stone.
const DAY := [[7.6, 2.6, 0.5, 66.0, 0.5], [6.4, 2.6, 0.2, 62.0, 0.75], [9.5, 3.0, 3.6, 72.0, 0.5], [7.4, 2.8, 0.2, 64.0, 0.4], [6.4, 2.7, 0.1, 62.0, 0.4], [7.0, 2.7, 0.2, 64.0, 0.4]]
const NIGHT := [[9.0, 1.9, 2.9, 76.0, 0.35], [8.0, 1.7, 2.5, 74.0, 0.2], [11.5, 2.6, 4.7, 74.0, 0.5], [15.5, 3.0, 9.6, 90.0, 0.4], [10.5, 3.8, 4.2, 72.0, 0.4], [21.0, 5.0, 11.8, 74.0, 0.2]]
const NEAR := [[3.6, 1.2, 0.7, 60.0, 0.3], [3.1, 1.3, 0.9, 60.0, 0.15], [4.6, 1.9, 1.6, 60.0, 0.5], [3.6, 1.6, 0.4, 60.0, 0.3], [4.0, 1.9, 1.5, 60.0, 0.2], [3.4, 1.5, 0.3, 60.0, 0.3]]
var out := ""
var only := ""
var shot := Camera3D.new()
var lamp := OmniLight3D.new()
var b: Base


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
	Save.player_name = "Hazel"
	Net.play_solo()
	open_test_ideas()
	for rule: Array in [["scary", false], ["hunger", 0.0], ["thirst", 0.0], ["free_building", true], ["rain", 0.0]]:
		Net.set_rule(rule[0], rule[1])
	world.lurker.set_physics_process(false)
	world.clock.set_process(false)
	b = world.base
	Clock.now = Clock.DAY * 3.3
	await wait(0.3)
	world.add_child(shot)
	shot.far = 400.0
	lamp.light_color = Color("fff1cf")
	lamp.omni_range = 22.0
	lamp.omni_attenuation = 0.8
	lamp.position = Vector3(1.4, 1.8, 0.6)
	lamp.light_energy = 0.0
	lamp.light_volumetric_fog_energy = 0.2
	shot.add_child(lamp)
	for view: String in (only.split(",") if only else PackedStringArray(VIEWS)):
		main.hud.set_process(false)
		main.hud._root.hide()
		main.hud.panels.close()
		Controls.clean = true
		me().hide()
		shot.make_current()
		_lamp(false)
		if int(Settings.now.pixels) != 0:
			_pixels(0)
		var part := view.split("@")
		var bits := part[0].split("_")
		var n := bits[1].to_int() - 1 if bits.size() > 1 else 0
		var at := part[1].to_float() if part.size() > 1 else 0.0
		await call("_" + bits[0], n, at)
		for f in 6:
			await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		var path := out.path_join(view + ".png")
		print("PICTURE  %s (%s)" % [path, error_string(picture.save_png(path))])
	Net.leave()
	finish()


func _look(at: Vector3, to: Vector3, fov := 60.0) -> void:
	me().hands.builder.choose("")
	shot.position = at
	shot.look_at(to)
	shot.fov = fov
	me().set_physics_process(false)
	me().global_position = at + Vector3(0, -1.35, 0)
	me().under = at.y < 0.0
	await wait(0.7)


## From the side of the stone, so what's behind it is the sight itself.
func _from(i: int, how: Array) -> void:
	var spot := world.nights.spot(i)
	var a: float = NightScene.seat_way(world.nights.spot(i), NightPlaces.LIST[i]) + float(how[4])
	var at := spot + Vector3(cos(a), 0, sin(a)) * float(how[0])
	at.y = maxf(world.terrain.height(at.x, at.z) + 0.6, spot.y + float(how[1]))
	await _look(at, spot + Vector3.UP * float(how[2]), how[3])


## Where no daylight gets a visitor by day has a lamp with them.
func _lamp(on: bool) -> void:
	lamp.light_energy = 1.6 if on else 0.0


func _high(i: int, part := 0.70) -> void:
	Clock.now = NightPlaces.high_at(4, 1 if i != NightPlaces.SKY else 1, part)


func _day(i: int, _t: float) -> void:
	Clock.now = Clock.DAY * 3.32
	_lamp(i >= 3)
	await _from(i, DAY[i])


func _night(i: int, t: float) -> void:
	_high(i, t if t > 0.0 else [0.685, 0.665, 0.70, 0.652, 0.70, 0.70][i])
	await _from(i, NIGHT[i])


## The same with the usual big pixels, and with everything turned down.
func _chunky(i: int, _t: float) -> void:
	_pixels(300)
	await _night(i, 0.0)


func _plain(i: int, _t: float) -> void:
	_pixels(220)
	Settings.now.glow = false
	Settings.now.haze = false
	Settings.now.distance = 0.5
	Settings.changed.emit("distance")
	await _night(i, 0.0)


func _pixels(n: int) -> void:
	Settings.now.pixels = n
	main._fit_pixels()


func _at(i: int, t: float) -> void:
	_high(i, t)
	await _from(i, NIGHT[i])


## The four pictures of the low sky, one for each round of a night: sky_1 to sky_4.
func _sky(n: int, _t: float) -> void:
	Clock.now = NightPlaces.high_at(4, n, 0.70)
	await _from(NightPlaces.SKY, NIGHT[NightPlaces.SKY])


func _wake(i: int, _t: float) -> void:
	_high(i, 0.33)
	await _from(i, NIGHT[i])


## The first one from the end of the pier, over the water.
func _pier(_i: int, t: float) -> void:
	_high(0, t if t > 0.0 else 0.72)
	await _look(Vector3(-1.2, 3.2, -52.0), Vector3(-44, -0.6, -44), 62.0)
	me().under = false


## And from right over it, in a boat.
func _over(_i: int, t: float) -> void:
	_high(0, t if t > 0.0 else 0.74)
	await _look(Vector3(-37.5, 2.0, -38.0), Vector3(-44, -1.0, -44.5), 70.0)


func _near(i: int, t: float) -> void:
	_high(i, t if t > 0.0 else 0.665)
	await _from(i, NEAR[i])


func _nap(i: int, _t: float) -> void:
	Clock.now = Clock.DAY * 3.32
	await _from(i, NEAR[i])


## Somebody on the stone, with Moss's shape beside them: just the two bodies, no second player.
func _seat(i: int, _t: float) -> void:
	_high(i, 0.66)
	var spot := world.nights.spot(i)
	var a: float = NightScene.seat_way(world.nights.spot(i), NightPlaces.LIST[i])
	var way := Vector3(cos(a), 0, sin(a))
	var at := spot + way * 7.2 + way.cross(Vector3.UP) * 2.6
	at.y = maxf(world.terrain.height(at.x, at.z) + 0.5, spot.y + 1.5)
	var turn := world.nights.seat(i)
	for old: Node in get_tree().get_nodes_in_group("sitters"):
		old.free()
	for s: float in [-0.6, 0.6]:
		var c := Critter.new()
		c.add_to_group("sitters")
		c.look = Wardrobe.tidy({"animal": "otter" if s < 0.0 else "rabbit", "fur": 3 if s < 0.0 else 6})
		c.sitting = true
		world.add_child(c)
		c.global_position = spot + turn.origin + turn.basis.x * s + Vector3.UP * 0.07
		c.rotation.y = atan2(turn.basis.z.x, turn.basis.z.z)
	await _look(at, spot + way * 3.4 + Vector3.UP * 0.9, 62.0)


# ------------------------------------------------------------------ from inside

func _window(i: int, t: float) -> void:
	_high(i, t if t > 0.0 else (0.665 if i == 0 else 0.652))
	if i == 0:
		await _glass_room(i)
	else:
		await _ship(i)


## A pod right beside the pebbles, and the view from its bed.
func _glass_room(i: int) -> void:
	var spot := world.nights.spot(i)
	var best := Vector3i.ZERO
	var gap := INF
	for x in range(-6, 7):
		for z in range(-6, 7):
			var c := Pieces.cell_of(spot + Vector3(x, 0, z) * 3.0)
			for y in range(-4, 0):
				var cell := Vector3i(c.x, y, c.z)
				var off := Pieces.center(cell).distance_to(spot)
				if off < gap and b.why_not("pod", cell, 0).is_empty():
					gap = off
					best = cell
	print("POD at %s, %.1f m from the middle" % [Pieces.center(best), gap])
	b._add(b._next_id, "pod", best, 0, Vector3.ZERO, 0.0, {}, false)
	b._update_holes()
	await wait(0.4)
	var middle := Pieces.center(best)
	var to := spot + Vector3.UP * 2.6
	var way := Vector3(to.x - middle.x, 0, to.z - middle.z).normalized()
	await _look(middle - way * 0.95 + Vector3.UP * 1.45, to, 78.0)
	me().under = false
	await wait(0.3)


## In the front seat of a Walnut that hangs still 17 m away.
func _ship(i: int) -> void:
	var spot := world.nights.spot(i)
	var a: float = NightScene.seat_way(world.nights.spot(i), NightPlaces.LIST[i])
	var at := spot + Vector3(cos(a), 0, sin(a)) * 15.0
	at.y = maxf(world.terrain.height(at.x, at.z) + 2.2, spot.y + 4.0)
	var ship: Ship = world.shipyard.ships.values()[0] if not world.shipyard.ships.is_empty() else null
	if ship == null:
		ship = Ship.new()
		ship.yard = world.shipyard
		ship.kind = Ship.WALNUT
		ship.spec = Ship.KINDS[Ship.WALNUT]
		world.shipyard.add_child(ship)
	ship.set_physics_process(false)
	ship.global_position = at
	ship.rotation.y = atan2(-(spot.x - at.x), -(spot.z - at.z))
	ship.berth = Ship.Berth.FREE
	await wait(0.4)
	var eye := ship.eye_at(0, Player.EYE - ship.eye_drop(false, false)) if ship.has_method("eye_at") else at + Vector3.UP
	await _look(eye, spot + Vector3.UP * 7.4, 78.0)


# ------------------------------------------------------------------ what you take home

var _built := false


func _room(at: Vector3i) -> void:
	if _built:
		return
	_built = true
	for x in 3:
		for z in 2:
			b._add(b._next_id, "floor", at + Vector3i(x, 0, z), 0, Vector3.ZERO, 0.0, {}, false)
			b._add(b._next_id, "roof", at + Vector3i(x, 1, z), 0, Vector3.ZERO, 0.0, {}, false)
		b._add(b._next_id, "wall", at + Vector3i(x, 0, 0), 3, Vector3.ZERO, 0.0, {}, false)
	for z in 2:
		b._add(b._next_id, "wall", at + Vector3i(0, 0, z), 2, Vector3.ZERO, 0.0, {}, false)
		b._add(b._next_id, "wall", at + Vector3i(2, 0, z), 0, Vector3.ZERO, 0.0, {}, false)
	b._update_holes()


const HOME := Vector3i(7, 0, -14)


func _stand(kind: String, at: Vector3, yaw := 0.0, data := {}) -> Base.Piece:
	var id := b._next_id
	b._add(id, kind, Vector3i.ZERO, 0, at, yaw, data, false)
	return b.pieces[id]


func _cards(_i: int, t: float) -> void:
	Clock.now = Clock.DAY * (3.84 if t > 0.0 else 3.3)
	_room(HOME)
	var wall := Pieces.center(HOME + Vector3i(1, 0, 0)) + Vector3(0, 0, -1.375)
	for i in 6:
		var x := (i % 3 - 1) * 0.80
		_stand(NightCards.KIND + NightPlaces.LIST[i].id, wall + Vector3(x, 1.42 if i < 3 else 0.80, 0), 0.0, {"with": "Moss"} if i == 1 else {})
	_stand("lamp", wall + Vector3(-1.9, 0, 0.5))
	await wait(0.3)
	await _look(wall + Vector3(0, 1.45, 2.05), wall + Vector3(0, 1.36, 0), 52.0)


## One card, close.
var _done := 0


func _card(i: int, _t: float) -> void:
	Clock.now = Clock.DAY * 3.3
	_room(HOME)
	if _done:
		b._remove(_done)
	var wall := Pieces.center(HOME + Vector3i(1, 0, 0)) + Vector3(0, 0, -1.375)
	var p := _stand(NightCards.KIND + NightPlaces.LIST[i].id, wall + Vector3(0, 1.1, 0), 0.0, {"with": "Moss"})
	if not b.pieces.values().any(func(q: Base.Piece) -> bool: return q.kind == "lamp"):
		_stand("lamp", wall + Vector3(-1.3, 0, 0.9))
	await _look(wall + Vector3(0.05, 1.42, 0.62), wall + Vector3(0, 1.36, 0), 60.0)
	_done = p.id


## In a room of glass, on its two cords.
func _cords(_i: int, _t: float) -> void:
	Clock.now = Clock.DAY * 3.32
	var c := Vector3i(8, -2, -17)
	b._add(b._next_id, "pod", c, 0, Vector3.ZERO, 0.0, {}, false)
	b._update_holes()
	await wait(0.3)
	var middle := Pieces.center(c)
	for x: float in [-0.45, 0.40]:
		var site := NightCards.wall_site(b, middle + Vector3(x, 1.35, -1.35), middle + Vector3(0, 1.3, 0))
		_stand(NightCards.KIND + ("snow" if x < 0.0 else "school"), site[0], site[1])
	await _look(middle + Vector3(0.9, 1.5, 1.0), middle + Vector3(-0.1, 1.35, -1.3), 66.0)
	me().under = false
	await wait(0.2)


func _globe(i: int, _t: float) -> void:
	Clock.now = Clock.DAY * 3.84
	_room(HOME)
	var at := Pieces.center(HOME + Vector3i(1, 0, 0)) + Vector3(0, 0, -0.6)
	_stand("table", at)
	var on := at + Vector3(0.0, 0.8 * 0.97, 0)
	var globe := _stand(NightGlobe.KIND, on)
	_stand(NightCards.KIND + "tree", on + Vector3(0.52, 0, -0.18), -0.25)
	# The moment in its round when this one shows.
	var x := globe.node.global_position.x * 3.0
	var want := (maxi(i, 0) + 0.5) * 9.0
	Clock.now += fposmod(want - (Clock.now + x), 54.0)
	await wait(0.3)
	await _look(on + Vector3(0.12, 0.42, 0.95), on + Vector3(0.10, 0.26, 0), 52.0)


# ------------------------------------------------------------------ with the words on the screen

func _hud() -> void:
	main.hud._root.show()
	main.hud.set_process(true)
	Controls.clean = false
	me().camera.make_current()


## What it says when you swim up to it by day.
func _say(i: int, t: float) -> void:
	Clock.now = Clock.DAY * 3.32
	if t > 0.0:
		_high(i, t)
	var spot := world.nights.spot(i)
	var a: float = NightScene.seat_way(world.nights.spot(i), NightPlaces.LIST[i]) + 0.6
	me().set_physics_process(true)
	me().teleport(spot + Vector3(cos(a) * 6.0, 1.2, sin(a) * 6.0))
	me().oxygen = Save.tank_seconds()
	await wait(0.3)
	face(spot + Vector3.UP * 0.6)
	_hud()
	await wait(0.8)


## A card in the paw, by a wall.
func _paw(i: int, t: float) -> void:
	Clock.now = Clock.DAY * 3.3
	_room(HOME)
	var item: String = NightCards.KIND + NightPlaces.LIST[i].id
	Save.give({item: 1})
	me().show()
	me().set_physics_process(true)
	me().teleport(Pieces.center(HOME + Vector3i(1, 0, 0)) + Vector3(0.2, 0.1, 0.9))
	await wait(0.3)
	me().hold_item(item)
	face(Pieces.center(HOME + Vector3i(1, 0, 0)) + Vector3(-0.3, 1.5, -1.4))
	_hud()
	await wait(0.6)
	NightCards.turned = t > 0.0
	await wait(0.8)


## The map with all six on it, and the pack with the cards.
func _map(_i: int, _t: float) -> void:
	for place: Dictionary in NightPlaces.LIST:
		Save.nights.seen[place.id] = {"day": 3, "with": false}
	_hud()
	main.hud.panels.open("map")
	await wait(0.4)


func _pack(_i: int, _t: float) -> void:
	for place: Dictionary in NightPlaces.LIST:
		Save.give({NightCards.KIND + place.id: 1})
	Save.give({NightGlobe.KIND: 1})
	_hud()
	main.hud.panels.open("pack")
	await wait(0.6)
