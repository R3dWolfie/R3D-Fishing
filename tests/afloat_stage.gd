extends Bot
## Pictures of the restaurant at sea: tools/shots.sh /folder afloat[:beach,deck,climb,table,night,rain,rooms,lights,things]

const Fixture := preload("res://tests/afloat_fixture.gd")
const BAY := Vector3(-48, 0, -24)

var out := "/tmp"
var only := PackedStringArray()
var yard: Shipyard
var cafe: Cafe
var ship: Ship
var sign_ := 0
var _lean := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",", false)
	seed(11)
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	Net.play_solo()
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("free_ideas", true)
	Net.set_rule("free_building", true)
	world.lurker.set_physics_process(false)
	Controls.clean = true
	me().hide()
	yard = world.shipyard
	cafe = world.cafe
	cafe.afloat._rng.seed = 5
	cafe.guests._rng.seed = 5
	await wait(0.3)
	if _any(["beach", "beach_night", "side", "deck", "climb", "table", "faces", "night", "tow", "rain"]):
		await _willow(BAY, 2.5, Fixture.DECK)
		await _evening()
	if _any(["rain"]):
		await _rain()
	if _any(["rooms", "rooms_in"]):
		Clock.now = Clock.DAY * 7.40
		await _willow(BAY, 2.5, Fixture.ROOMS, true)
		await _rooms()
	if _any(["things", "things_lean", "things_night"]):
		await _things()
	if _any(["cloth", "cloth_lean"]):
		await _cloth()
	if _any(["strings", "strings_in"]):
		await _strings()
	if _any(["coco", "coco_lean", "coco_night", "coco_wall", "coco_back"]):
		await _coco()
	finish()


func _any(names: Array) -> bool:
	return only.is_empty() or names.any(func(n: String) -> bool: return only.has(n))


func _willow(at: Vector3, yaw: float, list: Array, walls := false) -> void:
	if ship != null:
		cafe.reset()
		yard.reset()
	ship = yard._new_ship(yard._next_id, at, yaw, Ship.WILLOW)
	ship.berth = Ship.Berth.FREE
	yard._snap(ship, Vector3(at.x, Ocean.height(at.x, at.z), at.z), yaw)
	if walls:
		Fixture.walls(ship)
	Fixture.furnish(ship, list)
	ship.look_finished()
	await wait(0.4)
	sign_ = cafe.afloat.signs()[0]
	var rec: Dictionary = cafe.places[sign_]
	rec.name = "The Slow Boat"
	rec.hearts = 250.0
	rec.served = 40
	rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "garden_soup", "name": "", "price": 1}]
	rec.open = true
	rec.wait = 0.0
	cafe.tell(sign_)
	me().teleport(at.lerp(Vector3(0, 0, -8), 0.42) + Vector3(0, 6.0, 0))


## Fills the seats. `eat` serves everybody who asks.
func _fill(seconds: float, eat := true) -> void:
	var left := seconds
	RenderingServer.render_loop_enabled = false         # nobody looks while they row over
	while left > 0.0:
		cafe.places[sign_].wait = 0.0
		for v: Dictionary in cafe.visits.values():
			if eat and v.phase == "waiting" and v.t > 1.0:
				cafe.guests.serve(v, CafeMenu.sample(v.dish), "", "", "lemon" if int(v.id) % 2 else "")
		await wait(0.5)
		left -= 0.5
	RenderingServer.render_loop_enabled = true


func _evening() -> void:
	Clock.now = Clock.DAY * 7.40
	await _fill(42.0)
	for v: Dictionary in cafe.visits.values():
		print("guest ", v.who, " ", v.phase, " ", v.key, " boat ", v.boat)
	print("gates ", cafe.site(sign_).gates.map(func(g: Dictionary) -> String: return g.id), " seats ", cafe.site(sign_).places.size(), " shut '", cafe.places[sign_].shut, "'")
	await _view("beach", Vector3.ZERO, Vector3(0, 1.4, 0), 0.655, 2.0)
	await _view("side", Vector3(9.5, 2.6, 4.5), Vector3(0, 1.3, 0.2), 0.60)
	await _view("deck", Vector3(-0.75, 2.38, 1.9), Vector3(0.45, 0.95, -1.7), 0.60)
	await _view("table", Vector3(-0.75, 1.95, 1.15), Vector3(0.9, 1.05, -0.6), 0.60)
	await _view("faces", Vector3(2.9, 1.9, -0.9), Vector3(-0.2, 1.15, -0.4), 0.60)
	await _view("beach_night", Vector3.ZERO, Vector3(0, 1.4, 0), 0.75, 2.0)
	await _view("night", Vector3(12.0, 1.4, -4.0), Vector3(0, 1.0, 0.0), 0.76)
	if _any(["climb"]):
		await _climb()
	if _any(["tow"]):
		Clock.now = Clock.DAY * 7.46
		await _willow(BAY, 2.5, Fixture.DECK)
		await _fill(34.0)
		for i in 150:
			ship.rotation.y += 0.004
			ship.motion = ship.basis * Vector3.FORWARD * 3.2
			ship.global_position += ship.motion / 60.0
			await get_tree().physics_frame
		await _view("tow", Vector3(8.5, 4.6, 14.5), Vector3(0.6, 0.8, 5.0), 0.0)
		ship.motion = Vector3.ZERO


func _rain() -> void:
	Net.set_rule("rain", 2.0)
	Clock.now = _rainy()
	await _willow(BAY, 2.5, Fixture.DECK)
	await _fill(40.0)
	await _view("rain", Vector3(-4.0, 2.2, -3.9), Vector3(0.5, 1.25, 0.2), 0.0)
	Net.set_rule("rain", 0.0)


## An evening with rain in it.
func _rainy() -> float:
	var t := Clock.DAY * 8.0
	while t < Clock.DAY * 40.0:
		if Weather.intensity(t) > 0.7 and Weather.intensity(t + 45.0) > 0.7 and Clock.sun(t) > 0.0 and Clock.sun(t) < 0.45 and fposmod(t / Clock.DAY, 1.0) > 0.3:
			return t
		t += 15.0
	check(false, "found an evening shower")
	return Clock.DAY * 8.6


func _climb() -> void:
	Clock.now = Clock.DAY * 7.42
	await _willow(BAY, 2.5, Fixture.DECK)
	RenderingServer.render_loop_enabled = false
	var found := await until(func() -> bool:
		cafe.places[sign_].wait = 0.0
		for v: Dictionary in cafe.visits.values():
			if v.phase == "waiting" and v.t > 1.0:
				cafe.guests.serve(v, CafeMenu.sample(v.dish), "", "", "")
		for v: Dictionary in cafe.visits.values():
			if v.phase == "walking" and v.plan.has("climbs"):
				var t := NeighbourPose.elapsed(v.plan)
				if t > 0.75 and t < 1.5:
					return true
		return false, 60.0)
	RenderingServer.render_loop_enabled = true
	print("climb ", found)
	for v: Dictionary in cafe.visits.values():
		if v.phase == "walking":
			var side := signf((v.way.dock as Vector3).x)
			Engine.time_scale = 0.02
			await _view("climb", Vector3(side * 4.6, 1.9, (v.way.land as Vector3).z - 3.4), Vector3(side * 2.0, 0.9, (v.way.land as Vector3).z), 0.0)
			Engine.time_scale = 1.0
			return


func _rooms() -> void:
	Clock.now = Clock.DAY * 7.40
	await _fill(40.0)
	print("rooms gates ", cafe.site(sign_).gates.map(func(g: Dictionary) -> String: return g.id), " seats ", cafe.site(sign_).places.size(), " shut '", cafe.places[sign_].shut, "'")
	await _view("rooms", Vector3(9.0, 3.0, -5.0), Vector3(0, 1.3, 0.2), 0.66)
	await _view("rooms_in", Vector3(1.35, 2.05, -0.45), Vector3(-1.0, 1.05, 1.0), 0.64)


const THINGS := [
	["tall_clock", Vector3(-1.40, Fixture.Y, 2.10), PI / 2], ["porch_swing", Vector3(0.60, Fixture.Y, 2.05), PI], ["lamp", Vector3(1.45, Fixture.Y, -2.20), 0.0], ["lamp", Vector3(-1.45, Fixture.Y, -2.20), 0.0],
	["record_player", Vector3(1.30, Fixture.Y, 0.95), -PI / 2], ["tea_corner", Vector3(-1.25, Fixture.Y, 0.95), PI / 2], ["bird_house", Vector3(1.40, Fixture.Y, -0.10), -PI / 2], ["wind_chime", Vector3(-1.35, Fixture.Y, -0.15), PI / 2],
	["sign", Vector3(-1.35, Fixture.Y, -1.20), PI / 2], ["deck_lanterns", Vector3(1.35, Fixture.Y, -1.20), -PI / 2],
]


## What ticks, swings and steams on a Willow without a restaurant.
func _things() -> void:
	Clock.now = Clock.DAY * 7.40
	await _bare(Ship.WILLOW, BAY)
	Fixture.furnish(ship, THINGS)
	_wind_up()
	await wait(0.6)
	await _view("things", Vector3(0.0, 2.75, -3.6), Vector3(0.0, 1.35, 0.6), 0.40)
	_tip(0.16)
	await _view("things_lean", Vector3(0.0, 2.75, -3.6), Vector3(0.0, 1.35, 0.6), 0.40)
	_tip(0.0)
	await _view("things_night", Vector3(0.0, 2.75, -3.6), Vector3(0.0, 1.35, 0.6), 0.80)


## Fairy lights on the Willow: from the bow lantern to the awning, over the tables, and in a cabin.
func _strings() -> void:
	Settings.now.pixels = 0
	Clock.now = Clock.DAY * 7.40
	await _willow(BAY, 2.5, Fixture.DECK)
	var high := AfloatLooks.EDGE
	for ends: Array in [[Vector3(0, 2.10, -3.63), Vector3(1.88, high - 0.05, -2.50), 0], [Vector3(0, 2.10, -3.63), Vector3(-1.88, high - 0.05, -2.50), 0], [Vector3(-1.91, high, -1.2), Vector3(1.91, high, 0.4), 1],
			[Vector3(-1.91, high, 1.6), Vector3(1.91, high, 0.4), 2], [Vector3(1.88, high - 0.1, 2.80), Vector3(1.26, 2.70, 3.30), 0], [Vector3(-1.88, high - 0.1, 2.80), Vector3(-1.38, 3.2, 3.04), 0]]:
		print("string: ", ShipLights.why_not(ship.cabin, ends[0], ends[1] - ends[0]))
		ship.cabin.add("fairy_lights", Fixture.OPEN, ends[0], 0.0, {"to": ends[1] - ends[0], "shape": ends[2], "on": true})
	await _fill(42.0)
	await _view("strings", Vector3(4.6, 2.5, -5.4), Vector3(0, 1.75, 0.0), 0.78)
	await _view("strings_in", Vector3(-0.75, 2.05, 2.2), Vector3(0.35, 1.55, -1.7), 0.78)


## Cloth, pots and stems in the wind.
func _cloth() -> void:
	Clock.now = Clock.DAY * 7.40
	await _bare(Ship.WILLOW, BAY)
	var y := Fixture.Y
	Fixture.furnish(ship, [["umbrella_petal", Vector3(1.05, y, 1.70), 0.0], ["parasol", Vector3(-1.0, y, 1.75), 0.0], ["hanging_pot", Vector3(-1.45, y, 0.30), PI / 2], ["net_rack", Vector3(1.50, y, 0.0), -PI / 2],
		["rose_trellis", Vector3(-1.55, y, -1.0), PI / 2], ["pot_group", Vector3(1.35, y, -1.2), 0.0], ["bunting", Vector3(0.1, y, 0.6), 0.0], ["sea_glass_chime", Vector3(-1.35, y, -2.1), PI / 2]])
	await wait(0.6)
	await _view("cloth", Vector3(0.0, 2.35, -3.6), Vector3(0.0, 1.35, 0.6), 0.40)
	_tip(0.16)
	await _view("cloth_lean", Vector3(0.0, 2.35, -3.6), Vector3(0.0, 1.35, 0.6), 0.40)
	_tip(0.0)


## The round room, lived in.
func _coco() -> void:
	Settings.now.pixels = 0
	await _bare(Ship.COCONUT, Vector3(16, -7.0, -84))
	var y := CocoHull.FLOOR
	Fixture.furnish(ship, [["rug", Vector3(0.0, y, -0.9), 0.0], ["hanging_chair", Vector3(1.30, y, -0.80), -PI / 2 + 0.2], ["record_player", Vector3(1.75, y, 0.85), -PI / 2 - 0.2],
		["tea_corner", Vector3(-1.60, y, 1.34), PI / 2 + 0.4], ["tall_clock", Vector3(-1.75, y, -0.2), PI / 2]])
	var wall := ShipWalls.on_hull(Vector3(0, 0.3, 0.8), Vector3(-1.0, 0.30, 0.02).normalized())
	ship.cabin.add("fish_clock", Fixture.OPEN, wall, atan2(ShipWalls.inward(wall).x, ShipWalls.inward(wall).z), {})
	print("clock: ", ship.cabin.rooms.values()[-1].pos)
	for ends: Array in [[Vector3(-1.0, 0.35, -0.95), Vector3(-1.0, 0.45, -0.16), 0], [Vector3(1.0, 0.45, -0.62), Vector3(1.0, 0.35, 0.75), 1], [Vector3(-0.8, 0.62, 0.9), Vector3(0.8, 0.62, 0.9), 2]]:
		var a := ShipWalls.on_hull(Vector3(0, 0.2, 0), (ends[0] as Vector3).normalized())
		var b := ShipWalls.on_hull(Vector3(0, 0.2, 0), (ends[1] as Vector3).normalized())
		print("string: ", a, " ", b, " ", ShipLights.why_not(ship.cabin, a, b - a), " ", ShipLights.length(ShipLights.path(true, a, b - a)))
		ship.cabin.add("fairy_lights", Fixture.OPEN, a, 0.0, {"to": b - a, "shape": ends[2], "on": true})
	_wind_up()
	await wait(0.6)
	await _view("coco", Vector3(-0.42, y + 1.75, 2.75), Vector3(0.22, y + 0.75, -1.2), 0.40)
	_tip(0.14)
	await _view("coco_lean", Vector3(-0.42, y + 1.75, 2.75), Vector3(0.22, y + 0.75, -1.2), 0.40)
	_tip(0.0)
	await _view("coco_night", Vector3(-0.42, y + 1.75, 2.75), Vector3(0.22, y + 0.75, -1.2), 0.84)
	await _view("coco_wall", Vector3(1.2, y + 1.6, 0.9), Vector3(-2.3, y + 1.35, 0.5), 0.84)
	await _view("coco_back", Vector3(0.2, y + 1.6, -1.9), Vector3(0.0, y + 1.25, 3.2), 0.84)


func _bare(kind: String, at: Vector3) -> void:
	if ship != null:
		cafe.reset()
		yard.reset()
	ship = yard._new_ship(yard._next_id, at, 2.5, kind)
	ship.berth = Ship.Berth.FREE
	ship.diving = at.y < -1.0
	yard._snap(ship, Vector3(at.x, at.y if ship.diving else Ocean.height(at.x, at.z), at.z), 2.5)
	ship.crew[5] = 77                  # somebody's home, so it's awake
	ship.look_finished()
	me().teleport(at + Vector3(0, 6.0, 0))
	await wait(0.3)


## A record on, tea in the pot.
func _wind_up() -> void:
	for room: Cabin.Room in ship.cabin.rooms.values():
		if room.kind == "record_player":
			room.data = {"tune": 1, "since": Clock.now}
		elif room.kind == "tea_corner":
			room.data = {"cups": 4, "leaf": "daisy"}
	ship.cabin.refresh()


## Leans the ship as a wave would, for as long as it's looked at.
func _tip(lean: float) -> void:
	_lean = lean


## From a place in the ship's space, or from the beach when `from` is zero.
func _view(name_: String, from: Vector3, to: Vector3, part: float, beach := 0.0) -> void:
	if not only.is_empty() and not only.has(name_):
		return
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + part) if part > 0.0 else Clock.now
	for v: Dictionary in cafe.visits.values():
		if v.phase in ["choosing", "waiting", "eating"] and v.plan.has("rest"):
			v.plan_was = v.plan
	var cam := Camera3D.new()
	cam.fov = 58.0
	add_child(cam)
	cam.make_current()
	for i in 14:
		if _lean != 0.0:
			ship._body.rotation = Vector3(_lean * 0.7, 0, _lean)
		var pose := ship.get_global_transform_interpolated() * ship._body.transform
		if beach > 0.0:
			var way := (Vector3(0, 0, -8) - ship.global_position).slide(Vector3.UP).normalized()
			var eye := ship.global_position + way * 8.0
			while world.terrain.height(eye.x, eye.z) < 0.5:
				eye += way
			eye += way * beach
			eye.y = world.terrain.height(eye.x, eye.z) + 1.5
			cam.global_position = eye
			cam.fov = 44.0
			cam.look_at(pose * to)
		else:
			cam.global_position = pose * from
			cam.look_at(pose * to)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name_])
	print("saved ", name_)
	cam.queue_free()
