extends Bot
## Pictures of the Coconut: tools/shots.sh /folder coconut[:name,name]

var out := "/tmp"
var only := PackedStringArray()
var yard: Shipyard
var ship: Ship
var dock: Base.Piece
var crew: Array[Critter] = []
var cruise := Vector3.ZERO             # keeps it moving while a picture is taken
var cam: Camera3D
var env := {}

const SEA := Vector3(16, 0, -84)
const SHALLOW := Vector3(-14, -3.0, -55)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",", false)
	seed(11)
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	yard = world.shipyard
	Net.play_solo()
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("free_ideas", true)
	Net.set_rule("free_building", true)
	world.lurker.set_physics_process(false)
	Controls.clean = true
	Settings.now.tips = false
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = 1600.0
	world.add_child(cam)
	await wait(0.3)
	ship = yard._new_ship(90, SEA, 0.5, Ship.COCONUT)
	ship.look_finished()
	ship.crew[5] = 77                  # somebody's home, so it's awake
	await _cards()
	await _outside()
	await _dressed()
	await _inside()
	await _homely()
	await _lived_in()
	await _below()
	await _on_a_spring()
	await _fished()
	Controls.clean = true
	await _cradle()
	await _played()
	await _docked()
	await _nights()
	finish()


## The ships as they are on the idea cards, and the same four times as big.
func _cards() -> void:
	if not wanted("cards"):
		return
	var page := CanvasLayer.new()
	var back := ColorRect.new()
	back.color = Color("d7eae2")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(back)
	add_child(page)
	var icons: Icons = main.hud.panels.icons
	for i in ShipPicture.POSES.size():
		var kind: String = ShipPicture.POSES.keys()[i]
		for size: float in [33.0, 165.0]:
			var pic := icons.rect("ship:" + kind, size)
			pic.position = Vector2(20 + 174 * i, 20 if size < 100.0 else 90)
			pic.size = Vector2(size, size)
			back.add_child(pic)
	await wait(0.4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/coco_cards.png" % out)
	print("took cards")
	page.queue_free()


func wanted(title: String) -> bool:
	return only.is_empty() or title in only


func any(titles: Array) -> bool:
	return titles.any(wanted)


## A picture from one spot to another in the ship's space, or in the world's.
func shoot(title: String, from: Vector3, to: Vector3, time: float, fov := 60.0, local := true, settle := 0.8) -> void:
	if not wanted(title):
		return
	Clock.now = Clock.DAY * (2.0 + time)
	cam.fov = fov
	cam.make_current()
	var left := settle
	while left > 0.0:
		if cruise != Vector3.ZERO:
			ship.motion = ship.basis * cruise
		var space := ship.drawn() if local else Transform3D.IDENTITY
		cam.look_at_from_position(space * from, space * to, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.FORWARD)
		_seat_friends()
		await get_tree().process_frame
		left -= get_process_delta_time()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/coco_%s.png" % [out, title])
	print("took ", title)


func put(at: Vector3, heading := 0.5) -> void:
	yard._empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	yard._snap(ship, at, heading)
	ship.diving = at.y < -0.6


## The free spot nearest to where a thing should go.
func near_spot(kind: String, at: Vector3, yaw: float) -> Vector3:
	var best := at
	var least := INF
	for x in range(-10, 11):
		for z in range(-10, 11):
			var p := at + Vector3(x, 0, z) * 0.06
			if p.distance_to(at) < least and ship.cabin.why_not(kind, Vector3i(-1, -1, 0), p, yaw).is_empty():
				best = p
				least = p.distance_to(at)
	if is_inf(least):
		print("NOTE  no room for the %s" % kind)
	return best


## Animals in seats or on their feet: [animal, place, sitting, turn, hat].
func friends(list: Array) -> void:
	for c: Critter in crew:
		c.queue_free()
	crew.clear()
	for pose: Array in list:
		var c := Critter.new()
		c.look = Wardrobe.of_animal(pose[0])
		if pose.size() > 4:
			c.look["hat"] = pose[4]
		c.sitting = pose[2]
		world.add_child(c)
		c.set_meta("at", pose[1])
		c.set_meta("turn", pose[3])
		crew.append(c)
	_seat_friends()


func _seat_friends() -> void:
	for c: Critter in crew:
		var pose := ship.deck_pose(c.get_meta("at"), true)
		pose.basis = pose.basis * Basis(Vector3.UP, float(c.get_meta("turn")))
		c.global_transform = pose


const ABOARD := [["fox", CocoModel.SEATS[0], true, 0.0], ["cat", CocoModel.SEATS[1], true, 0.3], ["rabbit", Vector3(1.75, CocoHull.FLOOR, 0.05), false, -PI / 2]]


func _outside() -> void:
	if not any(["front", "side", "back", "top", "sea", "face", "above", "low", "blink", "fitted", "painted"]):
		return
	put(SEA, 0.5)
	friends(ABOARD)
	await wait(0.4)
	await shoot("front", Vector3(0, 0.9, -11.5), Vector3(0, 0.4, 0), 0.30, 50.0)
	await shoot("face", Vector3(2.6, 2.1, -10.6), Vector3(0, 0.75, 0), 0.34, 46.0)
	await shoot("side", Vector3(-10.5, 2.4, -1.5), Vector3(0, 0.9, 0), 0.33, 55.0)
	await shoot("back", Vector3(6.2, 2.6, 9.0), Vector3(0, 0.7, 0), 0.33, 55.0)
	friends([["fox", Vector3(0.75, CocoHull.DECK - 0.32, -0.55), true, -0.5], ["cat", Vector3(-1.0, CocoHull.DECK, 0.9), false, 1.2]])
	await shoot("top", Vector3(4.6, 5.0, 3.4), Vector3(0, 2.2, -0.1), 0.34, 55.0)
	await shoot("sea", Vector3(8.0, 3.2, -8.5), Vector3(0, 1.2, 0), 0.62, 52.0)
	await shoot("above", Vector3(0.5, 9.5, 2.0), Vector3(0, 2.0, 0), 0.34, 50.0)


## Every fitting that goes on it, and two of its many coats.
func _dressed() -> void:
	if not any(["fitted", "fitted_back", "painted", "painted_dots"]):
		return
	put(SEA + Vector3(0, -9.0, 0), 0.5)
	friends(ABOARD)
	for id: String in SubFittings.ORDER:
		if SubFittings.suits(ship, id):
			ship.put_fit(id, true)
	ship.jar = 0.8
	ship.look_finished()
	await wait(1.0)
	await shoot("fitted", Vector3(7.4, 2.2, -7.6), Vector3(0, 0.1, 0), 0.32, 56.0)
	await shoot("fitted_back", Vector3(-6.6, 2.6, 8.4), Vector3(0, 0.1, 0.4), 0.32, 56.0)
	for id: String in ship.fitted.duplicate():
		ship.put_fit(id, false)
	put(SEA, 0.5)
	ship.looks = {"hull": 7, "pattern": 1, "trim": 1, "fins": 11, "porthole": 1}
	ship.look_finished()
	await shoot("painted", Vector3(5.2, 2.4, -9.2), Vector3(0, 0.7, 0), 0.34, 50.0)
	ship.looks = {"hull": 13, "pattern": 2, "trim": 2, "fins": 5, "porthole": 2}
	ship.look_finished()
	await shoot("painted_dots", Vector3(-7.2, 2.8, -7.6), Vector3(0, 0.7, 0), 0.34, 50.0)
	ship.looks = {}
	ship.look_finished()


func _inside() -> void:
	if not any(["in_front", "in_pool", "in_ladder", "home", "home_back", "seat", "in_up", "waterline", "wall"]):
		return
	put(SEA + Vector3(0, -11.0, 0), 0.5)
	friends(ABOARD)
	await wait(0.4)
	await shoot("in_front", Vector3(0.45, CocoHull.FLOOR + 1.45, 1.1), Vector3(-0.1, -0.35, -4.0), 0.32, 75.0)
	await shoot("in_pool", Vector3(-0.35, CocoHull.FLOOR + 1.45, -1.9), Vector3(0.1, -1.0, 3.0), 0.32, 75.0)
	await shoot("in_ladder", Vector3(-1.7, CocoHull.FLOOR + 1.35, -0.6), Vector3(1.3, -0.1, 1.2), 0.32, 75.0)
	put(SEA, 0.5)
	await wait(0.3)
	await shoot("waterline", Vector3(0.3, CocoHull.FLOOR + 1.35, 0.5), Vector3(-0.1, 0.0, -4.0), 0.32, 75.0)
	await shoot("wall", Vector3(0.2, CocoHull.FLOOR + 1.35, 0.1), Vector3(-3.0, 0.2, 0.1), 0.32, 75.0)


## Somebody's home: a bed under a window, a sofa, books, a stove to cook on, plants.
func furnish() -> void:
	var y := CocoHull.FLOOR
	for thing: Array in [
		["bed", Vector3(-1.58, y, -0.1), 0.0], ["rug", Vector3(0.05, y, -0.45), 0.0], ["sofa", Vector3(1.66, y, -0.35), -PI / 2],
		["shell_table", Vector3(0.35, y, -0.5), PI / 2], ["lamp", Vector3(-0.65, y, -1.95), 0.0], ["bookshelf", Vector3(-1.72, y, 1.52), PI / 2 + 0.45],
		["pot", Vector3(-1.05, y, 1.30), 0.0], ["candle", Vector3(0.35, y + 0.82, -0.75), 0.0], ["vase", Vector3(0.38, y + 0.82, -0.25), 0.0],
		["plush", Vector3(-1.62, y + 0.62, -1.0), 0.4], ["chest", Vector3(1.62, y, 1.80), -PI / 2 - 0.5], ["moon_lamp", Vector3(1.75, y, 0.85), 0.0],
	]:
		if y + 0.05 > thing[1].y:
			thing[1] = near_spot(thing[0], thing[1], thing[2])
		ship.cabin.add(thing[0], Vector3i(-1, -1, 0), thing[1], thing[2], {})


## Somebody sat down where the game would put them.
func _on_seat(animal: String, kind: String) -> Array:
	for room: Cabin.Room in ship.cabin.rooms.values():
		if room.kind == kind:
			var deep: float = Homely.SEAT_IN.get(kind, RoomFurniture.SEAT_IN.get(kind, 0.0))
			var at := room.pos + Vector3(0, float(Pieces.LIST[kind].seat) - 0.34, deep if deep > 0.0 else 0.02).rotated(Vector3.UP, room.yaw)
			return [animal, at, true, room.yaw + PI]
	return [animal, Vector3.ZERO, true, 0.0]


func _homely() -> void:
	if not any(["home", "home_back", "home_night", "home_out"]):
		return
	furnish()
	put(SEA + Vector3(0, -9.0, 0), 0.5)
	friends([["fox", CocoModel.SEATS[0], true, 0.0], _on_seat("cat", "sofa"), ["rabbit", CocoModel.SEATS[5], true, PI / 2]])
	await wait(0.4)
	await shoot("home", Vector3(-0.35, CocoHull.FLOOR + 1.55, 1.25), Vector3(0.15, -0.75, -3.0), 0.32, 78.0)
	await shoot("home_back", Vector3(0.2, CocoHull.FLOOR + 1.6, -1.75), Vector3(0.0, -0.85, 2.5), 0.32, 78.0)
	await shoot("home_night", Vector3(-0.35, CocoHull.FLOOR + 1.55, 1.25), Vector3(0.15, -0.75, -3.0), 0.78, 78.0)
	await shoot("home_out", Vector3(5.2, 0.6, -2.2), Vector3(0, 0.1, -0.2), 0.78, 55.0)


## The sparks and what runs on them, the garden corner, and fishing through the pool.
func _lived_in() -> void:
	if not any(["sparks", "sparks_empty", "garden", "garden_night", "tap", "sparks_near"]):
		return
	for id: int in ship.cabin.rooms.keys():
		ship.cabin.remove(id)
	var y := CocoHull.FLOOR
	put(SEA + Vector3(0, -9.0, 0), 0.5)
	friends([["fox", CocoModel.SEATS[0], true, 0.0], ["rabbit", Vector3(-0.55, y, 0.75), false, 1.9]])
	for thing: Array in [
		["planter", Vector3(-1.55, y, 0.05), PI / 2], [GrowShelf.KIND, Vector3(1.86, y, -0.15), -PI / 2], ["pot", Vector3(-1.35, y, 1.45), 0.0],
		["shell_lamp", Vector3(-1.25, y, -1.30), 0.6], ["music_box", Vector3(0.62, y, -0.95), 0.2], ["rug", Vector3(0.05, y, 0.0), 0.0]]:
		var at := near_spot(thing[0], thing[1], thing[2])
		ship.cabin.add(thing[0], Vector3i(-1, -1, 0), at, thing[2], {"flower": "daisy"} if thing[0] == "pot" else {})
	for p: Base.Piece in yard.things._made[ship.id].values():
		if p.kind in CocoThings.BEDS:
			for i in 6:
				p.data.plots[i] = Garden.plant(["tomato", "carrot", "pea", "tulip", "poppy", "pumpkin"][i], 1, [1.0, 0.8, 1.0, 1.0, 0.55, 0.8][i], 0.8)
			p.data.moisture = 0.6
			yard.things._dress(p)
	ship.jar = 1.0
	await wait(1.2)
	await shoot("sparks", Vector3(-0.15, y + 1.55, 0.6), Vector3(0.0, 0.05, -3.4), 0.32, 78.0)
	await shoot("sparks_near", Vector3(0.25, 0.75, -2.1), CocoSparks.GLASS, 0.32, 60.0)
	friends([["fox", CocoModel.SEATS[0], true, 0.0], ["cat", Vector3(-0.75, y, -1.35), false, 2.6]])
	await shoot("garden", Vector3(0.75, y + 1.6, 0.9), Vector3(-1.55, -0.75, -0.25), 0.32, 78.0)
	await shoot("garden_night", Vector3(-0.8, y + 1.5, 1.2), Vector3(1.5, -0.25, -0.5), 0.80, 78.0)
	await shoot("tap", Vector3(-0.9, y + 1.45, 1.6), CocoThings.TAP + Vector3.DOWN * 0.15, 0.32, 65.0)
	ship.jar = 0.0
	await wait(4.5)
	await shoot("sparks_empty", Vector3(-0.15, y + 1.55, 0.6), Vector3(0.0, 0.05, -3.4), 0.80, 78.0)
	ship.jar = 1.0
	await wait(4.5)
	await shoot("sparks_night", Vector3(-0.15, y + 1.55, 0.6), Vector3(0.0, 0.05, -3.4), 0.80, 78.0)
	for id: int in ship.cabin.rooms.keys():
		ship.cabin.remove(id)


func _below() -> void:
	if not any(["under_front", "under_side", "night", "pool_below", "floor", "floor_night", "floor_face"]):
		return
	put(SEA + Vector3(0, -12.0, 0), 0.5)
	friends(ABOARD)
	await wait(1.6)
	await shoot("under_front", Vector3(2.0, 0.4, -9.5), Vector3(0, 0.1, 0), 0.32, 55.0)
	await shoot("under_side", Vector3(-9.0, 1.2, -2.5), Vector3(0, 0.0, 0), 0.32, 55.0)
	await shoot("night", Vector3(5.2, 0.8, -7.6), Vector3(0, 0.0, 0), 0.78, 55.0)
	await shoot("pool_below", Vector3(0.6, -6.2, 5.4), Vector3(0, -1.6, 2.2), 0.32, 60.0)
	_settle(SHALLOW)
	await wait(1.5)
	await shoot("floor", Vector3(5.6, -1.9, -8.2), Vector3(0, -0.8, 0), 0.32, 55.0)
	ship.lamp = true
	ship.look_finished()
	await shoot("floor_night", Vector3(2.4, -1.5, -10.2), Vector3(0, -0.5, 0), 0.78, 52.0)
	ship.lamp = false
	ship.look_finished()
	await shoot("floor_face", Vector3(2.4, -1.5, -10.2), Vector3(0, -0.5, 0), 0.32, 52.0)


## The six night places from in here, with the lantern off: over the wheel, and out of a side
## window. night_1 to night_6, nightside_1 to nightside_6, and outside_4 from where the ship is.
func _nights() -> void:
	const HOW := [[13.0, 2.8, 3.2], [12.5, 2.2, 3.0], [15.0, 3.6, 5.0], [18.5, 5.5, 8.6], [14.5, 3.4, 4.6], [21.0, 5.4, 9.8]]
	const WHEN := [0.685, 0.665, 0.70, 0.652, 0.70, 0.70]
	Controls.clean = true
	for i in NightPlaces.size():
		for side: String in ["night", "nightside", "outside", "sparks"]:
			var title := "%s_%d" % [side, i + 1]
			if not (title in only if side in ["outside", "sparks"] else wanted(title)):
				continue
			friends([])
			var spot := world.nights.spot(i)
			var a: float = float(NightPlaces.LIST[i].seat) + 0.4
			var at := spot + Vector3(cos(a), 0, sin(a)) * float(HOW[i][0])
			at.y = maxf(world.terrain.height(at.x, at.z) + 3.2, spot.y + float(HOW[i][1]) + 0.6)
			var way := spot - at
			put(at, atan2(-way.x, -way.z) + (PI / 2 if side == "nightside" else 0.0))
			ship.lamp = false
			ship.put_fit("shell", true)
			ship.put_fit("hearth", true)
			ship.look_finished()
			me().hide()
			me().set_physics_process(false)
			me().global_position = at
			var from := Vector3(0.0, CocoHull.FLOOR + 1.30, -2.0) if side != "nightside" else Vector3(1.55, CocoHull.FLOOR + 1.38, 0.05)
			if side == "outside":
				from = Vector3(0, 0.6, -5.2)
			elif side == "sparks":                       # the spark glass, dim like the room
				from = Vector3(0.35, CocoHull.FLOOR + 1.45, -0.9)
			ship.visible = side != "outside"
			cam.fov = 78.0
			cam.make_current()
			Clock.now = NightPlaces.high_at(4, 1, WHEN[i] - 0.03)
			var left := 2.0 if side != "sparks" else 4.0           # until it's as dim as it gets
			while left > 0.0:
				var space := ship.drawn()
				var to := spot + Vector3.UP * float(HOW[i][2]) if side != "sparks" else space * Vector3(0, 0.55, -3.2)
				cam.look_at_from_position(space * from, to.lerp(space * (Vector3(0, -0.2, -4.4) if side == "night" else Vector3(2.98, 0.27, 0.05)), 0.0 if side in ["outside", "sparks"] else 0.35))
				await get_tree().process_frame
				left -= get_process_delta_time()
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/coco_%s.png" % [out, title])
			print("took %s, %.1f m down, %.2f of the round" % [title, -at.y, NightPlaces.phase()])
	ship.visible = true
	ship.put_fit("shell", false)
	ship.put_fit("hearth", false)


## Parked on a warm spring: the column of bubbles stays outside.
func _on_a_spring() -> void:
	if not any(["spring_in", "spring_out"]):
		return
	Controls.clean = true
	friends([["fox", CocoModel.SEATS[0], true, 0.0], ["rabbit", Vector3(1.2, CocoHull.FLOOR, -0.9), false, 0.6]])
	var at := world.springs.spots[6]
	put(at + Vector3(0.6, 3.3, 0.4), 0.9)
	_settle(at + Vector3(0.4, 3.6, 0.3))
	ship.jar = 0.35
	me().hide()
	me().set_physics_process(false)
	me().global_position = at + Vector3(0, 3, 0)
	await wait(2.0)
	await shoot("spring_in", Vector3(-0.15, CocoHull.FLOOR + 1.55, 1.2), Vector3(0.0, -0.05, -3.4), 0.32, 78.0)
	await shoot("spring_out", Vector3(-7.4, 0.4, -7.0), Vector3(0, -0.5, 0), 0.32, 56.0)
	ship.jar = 1.0


## A line through the pool, with the hook glass open.
func _fished() -> void:
	if not any(["fish_pool", "fish_up"]):
		return
	friends([["cat", CocoModel.SEATS[4], true, -PI / 2]])
	put(SEA + Vector3(0, -16.0, -16), 0.5)
	ship.crew[5] = 0
	ship.diving = true
	Controls.clean = false
	Settings.now.tips = false
	me().show()
	me().set_physics_process(true)
	me().camera.make_current()
	ship.crew[1] = me().id
	yard.riders[me().id] = ship
	await wait(0.6)
	me().deck.stand(Vector3(0.15, CocoHull.FLOOR, 0.75), ship)
	me().hold("rod")
	await wait(0.4)
	face(ship.drawn() * Vector3(0, CocoHull.FLOOR - 0.4, 2.9))
	await cast_to(0.6, 6.0)
	for f: Shoal.Fish in world.shoal.fish.values():
		if f.mode == Shoal.Mode.SWIM and world.shoal.wants(f.species, -me().hook.y - 5.0, false) and f.weight < 6.0:
			f.pos = me().hook + Vector3(randf_range(-2.4, 2.4), randf_range(-5.6, -4.0), randf_range(-2.4, 2.4))
			f.home = f.pos
	await wait(2.0)
	await seen("fish_pool", Vector3(0, CocoHull.FLOOR - 0.35, 2.9), 0.32)
	me().angler.cancel()
	yard._clear_seat(ship, me().id)
	me().teleport(Vector3(0, 3, -40))
	ship.crew[5] = 77


## A Hazelnut in the ropes under its stern.
func _cradle() -> void:
	if not any(["cradle_side", "cradle_below", "cradle_empty", "cradle_back", "cradle_floor", "cradle_pool", "cradle_near", "cradle_in"]):
		return
	Controls.clean = true
	put(SEA + Vector3(0, -12.0, 0), 0.5)
	ship.diving = true
	friends(ABOARD)
	await wait(1.2)
	await shoot("cradle_empty", Vector3(-6.6, -1.6, 7.4), Vector3(0, -0.9, 2.4), 0.32, 52.0)
	var nut := yard._new_ship(91, SEA + Vector3(0, -14, 8), 0.5, Ship.HAZELNUT)
	nut.title = "Pip"
	nut.look_finished()
	CocoCradle._hook(nut, ship, CocoCradle.PLACE, 0.0, 1.0)
	cruise = Vector3(0, 0, -2.4)
	await wait(1.0)
	await shoot("cradle_side", Vector3(-10.0, -1.2, 1.6), Vector3(0, -0.7, 0.9), 0.32, 55.0)
	await shoot("cradle_below", Vector3(-3.6, -6.4, 8.6), Vector3(0, -1.7, 2.6), 0.32, 58.0)
	await shoot("cradle_near", Vector3(-3.4, -1.9, 6.4), Vector3(0, -1.9, 4.2), 0.32, 55.0)
	await shoot("cradle_back", Vector3(1.6, -0.6, 11.0), Vector3(0, -0.9, 3.0), 0.32, 52.0)
	cruise = Vector3.ZERO
	ship.motion = Vector3.ZERO
	if wanted("cradle_pool") or wanted("cradle_in"):
		friends([])
		ship.crew[5] = 0
		Controls.clean = false
		Settings.now.tips = false
		me().show()
		me().set_physics_process(true)
		me().camera.make_current()
		CocoHands._coming = ["pool", yard._time]
		ship.crew[1] = me().id
		yard.riders[me().id] = ship
		await wait(0.6)
		me().deck.stand(Vector3(0.0, CocoHull.FLOOR, 0.85), ship)
		await wait(0.4)
		await seen("cradle_pool", Vector3(0, CocoHull.FLOOR - 0.5, 2.5), 0.32)
		yard.order(ship.id, "hop", {"to": nut.id})
		await wait(1.2)
		await seen("cradle_in", Vector3(0, -2.0, -6.0), 0.32)
		yard._clear_seat(nut, me().id)
		me().teleport(Vector3(0, 3, -40))
		Controls.clean = true
		ship.crew[5] = 77
	_settle(SHALLOW)
	await wait(1.5)
	friends(ABOARD)
	await shoot("cradle_floor", Vector3(-8.2, -1.3, 7.0), Vector3(0, -1.0, 1.6), 0.32, 52.0)
	yard.ships.erase(nut.id)
	nut.queue_free()


func _settle(at: Vector3) -> void:
	put(at, 0.9)
	var down := CocoDrive.clearance(ship)
	ship.global_position.y -= down - 0.02
	yard._snap(ship, ship.global_position, 0.9)


## Through a player's own eyes, with the hints on screen.
func _played() -> void:
	if not any(["seat", "seat_sea", "seat_deep", "play_pool", "play_ladder", "play_top", "play_hammer", "play_board", "play_window", "play_close"]):
		return
	friends([])
	ship.crew[5] = 0
	Settings.now.tips = false
	Controls.clean = false
	me().camera.make_current()
	put(SEA, 0.5)
	await wait(0.4)
	me().teleport(ship.global_transform * Vector3(-4.2, -0.9, -1.0))
	await wait(0.6)
	await seen("play_board", Vector3(0, 0.8, 0), 0.32)
	CocoHands.board(me(), ship)
	await wait(0.6)
	await seen("play_top", Vector3(CocoHull.LADDER.x, CocoHull.DECK, CocoHull.LADDER.y), 0.32)
	CocoHands._down(me(), ship)
	await wait(0.2)
	me().take_bench(ship, 0)
	await wait(0.5)
	await seen("seat_sea", Vector3(0, 0.0, -9.0), 0.32)
	put(SEA + Vector3(0, -9, 0), 0.5)
	await wait(0.8)
	await seen("seat", Vector3(0, -0.4, -9.0), 0.32)
	put(Vector3(16, -45, -100), 0.5)
	ship.lamp = true
	ship.look_finished()
	await wait(0.8)
	await seen("seat_deep", Vector3(0, -0.8, -9.0), 0.32)
	put(SEA + Vector3(0, -9, 0), 0.5)
	me().deck.stand(Vector3(-0.3, CocoHull.FLOOR, 0.6), ship)
	await wait(0.6)
	await seen("play_pool", Vector3(0, CocoHull.FLOOR - 0.1, 2.35), 0.32)
	await seen("play_ladder", Vector3(CocoHull.LADDER.x, -0.2, CocoHull.LADDER.y), 0.32)
	me().deck.stand(Vector3(2.0, CocoHull.FLOOR, 0.1), ship)
	await wait(0.4)
	await seen("play_window", Vector3(5.0, 0.1, 0.05), 0.32)
	await seen("play_close", Vector3(2.3, 0.0, -4.0), 0.32)
	me().deck.stand(Vector3(-0.2, CocoHull.FLOOR, 0.9), ship)
	Save.give({"plank": 30, "fibre": 20})
	Save.tools = ["rod", "hammer"]
	me().hold("hammer")
	me().hands.builder.choose("table")
	await seen("play_hammer", Vector3(0.7, CocoHull.FLOOR, -0.7), 0.32)
	me().hold("rod")
	yard._clear_seat(ship, me().id)
	Controls.clean = true
	ship.crew[5] = 77


func seen(title: String, at: Vector3, time: float) -> void:
	if not wanted(title):
		return
	Clock.now = Clock.DAY * (2.0 + time)
	var left := 1.0
	while left > 0.0:
		face(ship.drawn() * at)
		await get_tree().process_frame
		left -= get_process_delta_time()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/coco_%s.png" % [out, title])
	print("took ", title, "   ", me().hands.prompt, "   ", me().hands.keys)


func _menus() -> void:
	if not any(["menu_dock", "menu_looks", "menu_build", "menu_ideas"]):
		return
	Controls.clean = false
	Settings.now.tips = false
	me().camera.make_current()
	me().teleport(ShipDock.control_at(dock) + ShipDock.turn(dock) * Vector3(0, -0.6, -1.0))
	await wait(0.4)
	var panels: Panels = main.hud.panels
	for menu: Array in [["menu_dock", "dock", "", dock.id], ["menu_looks", "dock", "Looks", dock.id], ["menu_build", "build", "Docks", 0], ["menu_ideas", "ideas", "", 0]]:
		if not wanted(menu[0]):
			continue
		if menu[1] == "ideas":
			Net.set_rule("free_ideas", false)
			Net.set_rule("free_building", false)
			for id: String in ["pods", "windows", "acorn", "walnut"]:
				Ideas.bought[id] = true
			panels._ideas_tab = "Ideas"
		if menu[1] == "build":
			panels.tab = "Docks"
		main.hud._root.show()
		if menu[1] == "ideas":
			Save.money = 950
			panels.open_idea("coconut")
		else:
			panels.open("ship_looks" if menu[2] == "Looks" else menu[1], menu[3])
		await wait(0.3)
		if menu[1] == "ideas":
			for box: Node in panels.find_children("*", "ScrollContainer", true, false):
				(box as ScrollContainer).scroll_vertical = 860
		await wait(0.6)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/coco_%s.png" % [out, menu[0]])
		print("took ", menu[0])
		panels.close()
		await wait(0.2)
	Net.set_rule("free_ideas", true)
	Net.set_rule("free_building", true)
	Controls.clean = true


func _docked() -> void:
	if not any(["dock", "dock_side", "menu_dock", "menu_looks", "menu_build", "menu_ideas"]):
		return
	friends([])
	for z in range(-20, -14):
		for side: Array in [[Vector3i(-1, 0, z), 0], [Vector3i(1, 0, z), 2]]:
			if dock == null and world.base.why_not(ShipDock.COCONUT, side[0], side[1]).is_empty():
				me().teleport(Pieces.center(side[0] + Pieces.DIRS[side[1]]) + Vector3(0, 0.05, 0))
				await wait(0.3)
				world.base.build(ShipDock.COCONUT, side[0], side[1], Vector3.ZERO, 0.0)
				await wait(0.3)
				dock = world.base.piece_in(Base.key(side[0], 1))
	check(dock != null, "found a place for the dock")
	if dock == null:
		return
	yard._snap(ship, ShipDock.held_at(dock), yard._yaw_of(dock))
	yard._hold(ship, dock)
	await wait(0.6)
	var at := dock.at()
	var turn := ShipDock.turn(dock)
	await shoot("dock", at + turn * Vector3(-9.5, 5.0, 13.5), at + turn * Vector3(0, 0.2, 4.0), 0.32, 55.0, false)
	await _menus()
	await shoot("dock_side", at + turn * Vector3(4.6, 2.6, -4.4), at + turn * Vector3(-0.6, 0.6, 4.6), 0.32, 62.0, false)
