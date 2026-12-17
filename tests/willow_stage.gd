extends Bot
## Pictures of the Willow for docs/houseboat: tools/shots.sh /folder willow [names]

var out := "/tmp"
var only := PackedStringArray()
var yard: Shipyard
var ship: Ship
var dock: Base.Piece
var crew: Array[Critter] = []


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
	await wait(0.3)
	if not await _dock():
		check(false, "found a place for the dock")
		finish()
		return
	_furnish()
	await wait(0.5)
	var berth := ship.global_transform
	await _view("dock", Vector3(7.8, 3.6, -6.5), Vector3(0, 1.0, 0.3), 0.30)
	await _view("dock_stern", Vector3(4.2, 1.2, 6.8), Vector3(0, 1.6, 2.4), 0.36)
	await _view("inside", Vector3(-1.35, WillowModel.DECK_Y - 0.1, -0.55), Vector3(0.9, WillowModel.DECK_Y + 0.55, 0.55), 0.42, true)
	await _view("bedroom", Vector3(0.35, WillowModel.DECK_Y - 0.1, 1.25), Vector3(-0.9, WillowModel.DECK_Y + 0.45, 2.3), 0.42, true)
	await _view("helm", WillowModel.SEATS[0] + Vector3(0, 0.3, 0.0), Vector3(0, 1.6, -14.0), 0.35, true)
	# Out at sea, with friends on the porch.
	yard._empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	var at := Vector3(14, 0, -78)
	yard._snap(ship, at, 0.5)
	ship.global_position.y = Ocean.height(at.x, at.z)
	_friends()
	await wait(1.0)
	await _view("sea", Vector3(-4.8, 2.3, -5.4), Vector3(0, 1.3, 0.4), 0.28)
	await _view("sea_side", Vector3(-8.5, 1.3, 1.5), Vector3(0, 1.4, 0.3), 0.33)
	ship.lamp = true
	ship.look_finished()
	await _view("dusk", Vector3(5.5, 1.6, -6.8), Vector3(0, 1.5, 0.2), 0.665)
	await _view("night", Vector3(-6.0, 2.0, 5.5), Vector3(0, 1.5, 0.6), 0.75)
	ship.global_transform = berth
	finish()


func _dock() -> bool:
	for z in range(-19, -10):
		for side: Array in [[Vector3i(-1, 0, z), 0], [Vector3i(1, 0, z), 2]]:
			if world.base.why_not(ShipDock.HOUSEBOAT, side[0], side[1]).is_empty():
				me().teleport(Pieces.center(side[0] + Pieces.DIRS[side[1]]) + Vector3(0, 0.05, 0))
				await wait(0.3)
				world.base.build(ShipDock.HOUSEBOAT, side[0], side[1], Vector3.ZERO, 0.0)
				await wait(0.3)
				dock = world.base.piece_in(Base.key(side[0], 1))
				if dock == null:
					return false
				yard.buy(dock.id, "build", {})
				await wait(0.3)
				ship = yard.moored(dock.id)
				if ship == null:
					return false
				ship.title = "Willow"
				ship.build_left = 0.05
				return true
	return false


func _furnish() -> void:
	var cabin := ship.cabin
	var y := WillowModel.DECK_Y
	# Two rooms: a sitting room in the middle and a bedroom at the back, under one roof.
	for edge: Array in [["window", Vector3i(0, 1, 2)], ["round_window", Vector3i(2, 1, 2)], ["round_window", Vector3i(0, 2, 2)], ["window", Vector3i(2, 2, 2)],
			["window", Vector3i(0, 1, 3)], ["door", Vector3i(1, 1, 3)], ["door", Vector3i(0, 2, 3)], ["wall", Vector3i(1, 2, 3)],
			["wall", Vector3i(0, 3, 3)], ["round_window", Vector3i(1, 3, 3)]]:
		cabin.add(edge[0], edge[1], Vector3.ZERO, 0.0, {"open": true} if edge[0] == "door" else {})
	for top: Array in [["roof", Vector3i(0, 1, 1)], ["skylight", Vector3i(1, 1, 1)], ["roof", Vector3i(0, 2, 1)], ["roof", Vector3i(1, 2, 1)]]:
		cabin.add(top[0], top[1], Vector3.ZERO, 0.0)
	for thing: Array in [
		["rug", Vector3(0.1, y, 0.1), 0.0], ["sofa", Vector3(0.55, y, 0.45), PI], ["bookshelf", Vector3(-1.05, y, 0.75), PI],
		["lamp", Vector3(-1.4, y, -0.35), 0.0], ["plush", Vector3(1.0, y + 0.52, 0.42), PI],
		["bed", Vector3(-0.5, y, 2.0), PI / 2], ["chest", Vector3(1.25, y, 1.72), PI / 2], ["lamp", Vector3(1.35, y, 2.55), 0.0],
		["table", Vector3(0.0, y, -1.65), 0.0], ["chair", Vector3(-1.05, y, -1.65), -PI / 2], ["chair", Vector3(1.05, y, -1.65), PI / 2],
		["pot", Vector3(-1.3, y, -2.4), 0.0], ["pot", Vector3(1.3, y, -2.4), 0.6], ["vase", Vector3(0.25, y + 0.77, -1.55), 0.0],
		["candle", Vector3(-0.3, y + 0.77, -1.75), 0.0], ["garden_light", Vector3(-1.45, y, -2.05), 0.0],
	]:
		cabin.add(thing[0], Vector3i(-1, -1, 0), thing[1], thing[2], {})


func _friends() -> void:
	for pose: Array in [["fox", WillowModel.SEATS[3], true], ["sheep", WillowModel.SEATS[5], true], ["cat", WillowModel.SEATS[0], true], ["rabbit", Vector3(0.9, WillowModel.DECK_Y, -1.0), false]]:
		var c := Critter.new()
		c.look = Wardrobe.of_animal(pose[0])
		c.sitting = pose[2]
		world.add_child(c)
		crew.append(c)
		c.set_meta("at", pose[1])
	_seat_friends()


func _seat_friends() -> void:
	for c: Critter in crew:
		var pose := ship.deck_pose(c.get_meta("at"), true)
		c.global_transform = pose


func wanted(title: String) -> bool:
	return only.is_empty() or title in only


## A picture from a spot in the boat's space, looking at another.
func _view(title: String, from: Vector3, to: Vector3, time: float, aboard := false) -> void:
	if not wanted(title):
		return
	Clock.now = Clock.DAY * (2.0 + time)
	var space := ship._body.global_transform
	me().set_physics_process(false)
	me().teleport(space * from + (Vector3.ZERO if aboard else Vector3.ZERO))
	me().velocity = Vector3.ZERO
	me().swimming = false
	_seat_friends()
	face(space * to)
	await wait(0.7)
	_seat_friends()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/willow_%s.png" % [out, title])
	print("took ", title)
	me().set_physics_process(true)
