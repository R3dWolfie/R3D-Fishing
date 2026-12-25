extends Bot
## The Willow houseboat: its dock, sailing, walking about, rooms on its deck, beds,
## chests, lamps, saving, and a guest who builds and tries a few tricks.

const PORT := 19957

var yard: Shipyard
var ship: Ship
var dock: Base.Piece
var role := ""
var sync := ""
var said: Array[String] = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	yard = world.shipyard
	world.base.said.connect(func(words: String) -> void: said.append(words))
	Save.tools = ["rod", "hammer"]
	if role.is_empty() or role == "solo":
		await _solo()
	elif role == "host":
		await _host()
	else:
		await _guest()
	finish()


func _solo() -> void:
	Net.play_solo()
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	world.lurker.set_physics_process(false)
	await wait(0.25)
	me().angler.message.connect(func(words: String) -> void: said.append(words))
	if not await _dock_and_boat(false):
		return
	await _aboard()
	await _rooms()
	await _home_things()
	await _refusals()
	await _take_back()
	await _sail_and_dock()
	await _save_and_load()
	await _old_worlds()
	await _wake_aboard()


## The idea, the long slip beside the pier, and the boat it builds.
func _dock_and_boat(free: bool) -> bool:
	check(Ideas.LIST.has("houseboat") and Ideas.LIST.houseboat.needs == "acorn" and Ideas.LIST.houseboat.card == Vector2i(3, 0) and Ideas.for_piece(ShipDock.HOUSEBOAT) == "houseboat", "the houseboat idea comes after the sailing boat")
	if not free:
		Ideas.bought.erase("houseboat")
		check(world.base.why_not(ShipDock.HOUSEBOAT, Vector3i(-1, 0, -13), 0).begins_with("Idea: Willow houseboat, $420"), "the dock needs the idea first")
		Net.set_rule("free_ideas", true)
	var cell := Vector3i.ZERO
	var dir := 0
	var found := false
	for z in range(-19, -10):
		for side: Array in [[Vector3i(-1, 0, z), 0], [Vector3i(1, 0, z), 2]]:
			if world.base.why_not(ShipDock.HOUSEBOAT, side[0], side[1]).is_empty():
				cell = side[0]
				dir = side[1]
				found = true
				break
		if found:
			break
	check(found, "found open water beside the pier for a houseboat dock (%v)" % cell)
	if not found:
		return false
	me().teleport(Pieces.center(cell + Pieces.DIRS[dir]) + Vector3(0, 0.05, 0))
	await wait(0.3)
	Save.pack = {}
	check(world.base.build(ShipDock.HOUSEBOAT, cell, dir, Vector3.ZERO, 0.0) == "Not enough materials", "the dock checks the pack")
	Save.give(Base.price(ShipDock.HOUSEBOAT, 0))
	var why := world.base.build(ShipDock.HOUSEBOAT, cell, dir, Vector3.ZERO, 0.0)
	await wait(0.3)
	dock = world.base.piece_in(Base.key(cell, 1))
	check(why.is_empty() and dock != null and dock.kind == ShipDock.HOUSEBOAT and Save.pack.is_empty(), "built a houseboat dock in the Docks tab (%s)" % why)
	if dock == null:
		return false
	var out := cell - Pieces.DIRS[dir]
	check(world.base.why_not("floor", out, 0) == "Leave the water in the dock open" and world.base.why_not("floor", out + Pieces.DIRS[(dir + 1) % 4], 0) == "Leave the water in the dock open", "the long slip keeps its water open two cells out and to the side")
	check(world.base.why_not(ShipDock.SLIP, out, dir) != "", "no other dock goes in the slip")
	var cost: Dictionary = Ship.KINDS.willow.cost
	check(yard.buy(dock.id, "build", cost) == "Not enough materials", "the Willow checks the pack")
	Save.give(cost)
	why = yard.buy(dock.id, "build", Shipyard.price(cost))
	await wait(0.3)
	ship = yard.moored(dock.id)
	check(why.is_empty() and ship != null and ship.kind == Ship.WILLOW and ship.cabin != null and Save.pack.is_empty(), "paid for a Willow (%s)" % why)
	if ship == null:
		return false
	ship.build_left = minf(ship.build_left, 2.0)
	check(await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 6.0), "the slip finishes the Willow")
	var triangles := 0
	for node: Node in ship._body.find_children("*", "MeshInstance3D", true, false):
		var mesh: ArrayMesh = (node as MeshInstance3D).mesh as ArrayMesh
		if mesh != null and node.visible:
			triangles += mesh.surface_get_array_len(0) / 3
	check(triangles <= 16000, "Willow model uses %d triangles" % triangles)
	check(ship.crew.size() == 6 and ship.spec.speed == 3.5 and not ship.dives(), "room for six, slow and never dives")
	check(ship.fits(ship.global_position) and absf(angle_difference(ship.rotation.y, yard._yaw_of(dock))) < 0.02, "it lies in its slip with the bow out to sea")
	return true


func _feet(at: Vector3) -> void:
	me().deck.at = Vector3(at.x, ship.deck_height(at), at.z)
	me().deck.landed = true
	await wait(0.1)


func _point(local: Vector3) -> Vector3:
	return ship._body.global_transform * local


## Board from the jetty, stand up, walk to both ends.
func _aboard() -> void:
	me().teleport(world.base.pieces[dock.id].node.global_transform * Vector3(HouseboatDock.SIDE, 0.05, 1.5))
	await wait(0.3)
	face(ship.global_position + Vector3.UP * 0.8)
	await wait(0.1)
	check(me().hands.prompt.begins_with("E  Board"), "looking at the Willow offers to board (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.2)
	check(ship.rider(me().id) == 0 and me()._critter.sitting, "boarded and sat in the captain's chair")
	await wait(0.5)
	var low := me().camera.global_position.y - ship.global_position.y
	var ridge := WillowModel.DECK_Y + Cabin.TALL + Pieces.ROOF_RISE * Cabin.ROOF_LOOK.y
	check(low > ridge + 0.15, "the high chair sees over the roofs (%.2f m up, ridges at %.2f)" % [low, ridge])
	await tap("up")
	await wait(0.3)
	check(me().deck.up and me().deck.at.y > WillowModel.HIGH - 0.05, "Space stands us up on the stern deck")
	me().yaw = ship.rotation.y
	press("forward")
	await wait(4.0)
	press("forward", false)
	var at := me().deck.at
	check(at.z < WillowModel.PORCH and absf(at.y - WillowModel.DECK_Y) < 0.05, "walked down the steps and out onto the porch (%v)" % at)
	var inside := true
	for way: String in ["left", "back", "right", "forward", "left"]:
		press(way)
		press("sprint", way == "back")
		for i in 30:
			await get_tree().physics_frame
			at = me().deck.at
			inside = inside and absf(at.x) < WillowModel.deck_half(at.z) and at.z > WillowModel.DECK.x - 0.01 and at.z < WillowModel.DECK.y + 0.01
		press(way, false)
	press("sprint", false)
	check(inside and me().deck.up and ship.berth == Ship.Berth.HELD, "running about keeps us on the boards, and the boat stays tied")
	check(me().global_position.distance_to(ship.deck_pose(me().deck.at).origin) < 0.02, "our feet go where the boat goes")
	var packed := me().deck.pack()
	var other := DeckWalk.new()
	other.read(packed)
	other.fit(ship)
	check(other.at.distance_to(me().deck.at) < 0.08, "others read where we stand on the long deck (%v)" % other.at)


func _build_at(kind: String, local: Vector3, feet := Vector3(0, 0, 0.2)) -> String:
	await _feet(feet)
	me().hold("hammer")
	me().hands.builder.choose(kind)
	await wait(0.1)
	face(_point(local))
	await wait(0.15)
	said.clear()
	var before := ship.cabin.rooms.size()
	await tap("reel")
	await wait(0.25)
	if ship.cabin.rooms.size() > before:
		return ""
	return said[-1] if not said.is_empty() else "nothing happened"


func _buy(kind: String, pos: Vector3, yaw: float) -> String:
	said.clear()
	var before := ship.cabin.rooms.size()
	var why := yard.buy(ship.id, "room", Base.price(kind, 0), {"kind": kind, "slot": Vector3i(-1, -1, 0), "pos": pos, "yaw": yaw})
	await wait(0.25)
	if not why.is_empty():
		return why
	return "" if ship.cabin.rooms.size() > before else (said[-1] if not said.is_empty() else "nothing happened")


## A bedroom at the back: walls, a door, a round window, a half wall, a roof and a skylight.
## A bed, a chest, a lamp and a stool.
func _rooms() -> void:
	Save.pack = {}
	Save.give({"plank": 80, "glass": 12, "fibre": 30, "wood": 6, "copper": 6, "stone": 12, "rope": 4, "rug": 1})
	var planks := Save.count("plank")
	var why := await _build_at("wall", Cabin.edge_mid(Vector3i(0, 2, 2)) + Vector3.UP, Vector3(-0.6, 0, 0.6))
	check(why.is_empty() and ship.cabin.slots.has(Vector3i(0, 2, 2)), "built a wall with the hammer while standing on the deck (%s)" % why)
	check(Save.count("plank") == planks - 3, "it cost what a wall costs at home")
	for slot: Vector3i in [Vector3i(2, 2, 2), Vector3i(0, 3, 3)]:
		why = await _build_at("wall", Cabin.edge_mid(slot) + Vector3.UP, Vector3(0, 0, 1.9))
		check(why.is_empty() and ship.cabin.slots.has(slot), "a wall at %v (%s)" % [slot, why])
	why = await _build_at("round_window", Cabin.edge_mid(Vector3i(1, 2, 3)) + Vector3.UP, Vector3(0.6, 0, 0.2))
	check(why.is_empty() and ship.cabin.slots.has(Vector3i(1, 2, 3)), "a round window looks out to the bow (%s)" % why)
	why = await _build_at("door", Cabin.edge_mid(Vector3i(0, 2, 3)) + Vector3.UP, Vector3(-0.6, 0, 0.2))
	check(why.is_empty() and ship.cabin.slots.has(Vector3i(0, 2, 3)), "a door into the bedroom (%s)" % why)
	why = await _build_at("half_wall", Cabin.edge_mid(Vector3i(1, 3, 3)) + Vector3.UP * 0.5, Vector3(0.9, 0, 1.9))
	check(why.is_empty() and ship.cabin.slots.has(Vector3i(1, 3, 3)), "a half wall at the back (%s)" % why)
	why = await _build_at("roof", Cabin.cell_mid(Vector3i(0, 2, 1)) + Vector3.UP * 2.4, Vector3(-0.6, 0, -0.2))
	check(why.is_empty() and ship.cabin.slots.has(Vector3i(0, 2, 1)), "a roof on top (%s)" % why)
	why = await _build_at("skylight", Cabin.cell_mid(Vector3i(1, 2, 1)) + Vector3.UP * 2.4, Vector3(0.6, 0, -0.2))
	check(why.is_empty() and ship.cabin.slots.has(Vector3i(1, 2, 1)), "and a skylight beside it (%s)" % why)
	why = await _build_at("stool", Vector3(-1.2, WillowModel.DECK_Y, -0.4), Vector3(-0.2, 0, -1.4))
	check(why.is_empty() and _count("stool") == 1, "a stool on the open deck, put down with the hammer (%s)" % why)
	why = await _buy("bed", Vector3(-0.5, WillowModel.DECK_Y, 2.0), PI / 2)
	check(why.is_empty() and _count("bed") == 1, "a bed in the bedroom (%s)" % why)
	why = await _buy("chest", Vector3(1.25, WillowModel.DECK_Y, 1.7), PI / 2)
	check(why.is_empty() and _count("chest") == 1, "a chest beside it (%s)" % why)
	why = await _buy("lamp", Vector3(1.4, WillowModel.DECK_Y, -0.3), 0.0)
	check(why.is_empty() and _count("lamp") == 1, "a lamp out front (%s)" % why)
	why = await _buy("rug", Vector3(0.0, WillowModel.DECK_Y, 0.0), 0.0)
	check(why.is_empty() and _count("rug") == 1, "a rug under it all (%s)" % why)
	check(ship.cabin._lights.size() == 1, "the lamp lights up when it's put down")
	# Pieces are drawn as one mesh that leans with the boat, and one each for what moves, twinkles and steams.
	var meshes := ship.cabin._root.find_children("*", "MeshInstance3D", true, false).size()
	check(meshes <= 6 and ship.cabin._solid.mesh != null and ship.cabin._roof.mesh.get_surface_count() == 2 and ship.cabin._root.get_parent() == ship._body, "%d pieces share %d meshes, the roofs apart, riding with the hull" % [ship.cabin.rooms.size(), meshes])
	var bare := Node3D.new()
	var test := Cabin.new(ship, bare)
	var wall := test.add("wall", Vector3i(0, 0, 2), Vector3.ZERO, 0.0)
	test.add("roof", Vector3i(0, 0, 1), Vector3.ZERO, 0.0)
	var next := test.add("roof", Vector3i(1, 0, 1), Vector3.ZERO, 0.0)
	check(test.why_keep(wall.id) == "The roof rests on it" and test.why_keep(test.slots[Vector3i(0, 0, 1)]) == "The next roof rests on it" and test.why_keep(next.id).is_empty(), "walls hold roofs up, and roofs hold the next one")
	bare.free()


func _count(kind: String) -> int:
	var n := 0
	for room: Cabin.Room in ship.cabin.rooms.values():
		if room.kind == kind:
			n += 1
	return n


func _room(kind: String) -> Cabin.Room:
	for room: Cabin.Room in ship.cabin.rooms.values():
		if room.kind == kind:
			return room
	return null


## Walls stop you, an open door doesn't, a chest keeps things, a stool, a bed, a lamp.
func _home_things() -> void:
	me().hold("rod")
	await wait(0.1)
	# Inside the bedroom, walk back into the half wall.
	await _feet(Vector3(0.78, 0, 2.5))
	me().yaw = ship.rotation.y + PI
	press("forward")
	await wait(1.0)
	press("forward", false)
	check(me().deck.at.z < Cabin.FRONT + Cabin.CELL * 3.0 - 0.1 and me().deck.at.z > 2.3, "the half wall stops us (%v)" % me().deck.at)
	# From the front, walk back into the closed door.
	await _feet(Vector3(-0.9, 0, 0.5))
	me().yaw = ship.rotation.y + PI
	press("forward")
	await wait(1.0)
	press("forward", false)
	var line := Cabin.FRONT + Cabin.CELL * 2.0
	check(me().deck.at.z < line - 0.1, "so does the closed door (%v)" % me().deck.at)
	var door: Cabin.Room = ship.cabin.rooms[ship.cabin.slots[Vector3i(0, 2, 3)]]
	face(_point(Cabin.edge_mid(door.slot) + Vector3.UP * 1.1))
	await wait(0.1)
	check(me().hands.prompt == "E  Open", "looking at the door offers to open it (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.2)
	check(door.data.get("open", false), "the door opens")
	me().yaw = ship.rotation.y + PI
	press("forward")
	await wait(0.9)
	press("forward", false)
	check(me().deck.at.z > line + 0.05, "and we walk in through it (%v)" % me().deck.at)
	# The chest.
	var chest := _room("chest")
	await _feet(Vector3(0.75, 0, 1.4))
	face(_point(chest.pos + Vector3.UP * 0.4))
	await wait(0.1)
	check(me().hands.prompt == "E  Chest", "looking at the chest (%s)" % me().hands.prompt)
	Save.give({"stone": 5})
	var stones := Save.count("stone")
	var code := ship.id << 16 | chest.id
	check(Houseboat.chest_put(world, code, {"stone": 5}).is_empty(), "put stones in the boat's chest")
	await wait(0.2)
	check(chest.data.get("items", {}).get("stone", 0) == 5 and Save.count("stone") == stones - 5, "the chest keeps them (%s)" % str(chest.data.get("items")))
	await tap("interact")
	await wait(0.15)
	var content: Control = main.hud.panels.get_child(0).get_child(0)
	check(main.hud.panels.kind == "boat_chest" and content.size.x <= 901 and content.size.y <= 601, "E opens the chest window, within 900 x 600 (%v)" % content.size)
	main.hud.panels.close()
	Houseboat.chest_get(world, code, {"stone": 2})
	await wait(0.2)
	check(chest.data.items.stone == 3 and Save.count("stone") == stones - 3, "and gives some back")
	Save.pack = {}
	check(Houseboat.chest_put(world, code, {"stone": 1}) == "Check your pack" and chest.data.items.stone == 3, "nothing goes in that we don't have")
	# The lamp.
	var lamp := _room("lamp")
	await _feet(Vector3(0.6, 0, -1.0))
	face(_point(lamp.pos + Vector3.UP * 1.2))
	await wait(0.1)
	check(me().hands.prompt == "E  Put out", "looking at the lamp (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.2)
	check(not lamp.data.get("on", true) and ship.cabin._lights.is_empty(), "put the lamp out")
	await tap("interact")
	await wait(0.2)
	check(lamp.data.get("on", false) and ship.cabin._lights.size() == 1, "and lit it again")
	# The stool.
	var stool := _room("stool")
	await _feet(Vector3(-0.6, 0, -1.1))
	var stood := me().deck.at
	face(_point(stool.pos + Vector3.UP * 0.4))
	await wait(0.1)
	check(me().hands.prompt == "E  Sit", "looking at the stool (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(me().sitting and me()._critter.sitting and me().deck.resting and me().deck.at.distance_to(stool.pos + Vector3(0, 0.14, 0.02).rotated(Vector3.UP, stool.yaw)) < 0.1, "sat on the stool on board")
	check(me().global_position.distance_to(ship.deck_pose(me().deck.at).origin) < 0.02 and me().deck.pack() >> 44 & 1 == 1, "and stay on it, where others see us")
	await tap("up")
	await wait(0.2)
	check(not me().sitting and not me().deck.resting and me().deck.at.distance_to(stood) < 0.2, "Space stands us up where we were")
	# The bed: by day it becomes home, by night we sleep the night away.
	var bed := _room("bed")
	await _feet(Vector3(0.75, 0, 1.4))
	face(_point(bed.pos + Vector3.UP * 0.4))
	Clock.now = Clock.DAY * 0.4
	await wait(0.1)
	check(me().hands.prompt == "E  Wake up here from now on\nCosy 4 of 8. It wants a table", "looking at the bed by day says how cosy the cabin is (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.2)
	check(bed.data.get("who", "") == Net.name_of(me().id) and Houseboat.bed_spot(world, Net.name_of(me().id)).is_finite(), "we wake up on board from now on")
	Clock.now = Clock.DAY * 0.8
	var day := Clock.day()
	await wait(0.1)
	await tap("interact")
	await wait(0.4)
	check(Clock.day() == day + 1 and not Clock.is_night() and not me().asleep, "slept till morning on the boat, day %d" % Clock.day())
	check(absf(float(Save.buffs.get(Cosy.BUFF, 0.0)) - Clock.DAY * Cosy.PER_COMFORT * 4.0) < 2.0, "and woke up a little rested in the cosy cabin (%.0f s)" % float(Save.buffs.get(Cosy.BUFF, 0.0)))
	await wait(0.2)
	check(not me().deck.resting and me().deck.up, "and got up")
	# Rain stays off under the roof, not out on deck.
	var under := _point(Cabin.cell_mid(Vector3i(0, 2, 1)) + Vector3.UP * 1.2)
	var out := _point(Vector3(0, WillowModel.DECK_Y + 1.2, -3.1))
	check(Houseboat.roofed(world, under) and not world.weather.exposed(under), "under its roof the rain stays off")
	check(not Houseboat.roofed(world, out) and world.weather.exposed(out), "out on the porch it doesn't")
	await _rain_on_roofs()


## The drops are drawn on the graphics card around the camera. They end at the boat's
## roofs however the boat turns and leans, and still fall on the open deck.
func _rain_on_roofs() -> void:
	var source := FileAccess.get_file_as_string("res://shaders/rain.gdshader")
	check(source.contains("roof_stop(at)") and source.contains("uniform vec4 boat_rows[%d]" % (WillowRain.MOST * 3)), "the rain shader asks about boat roofs")
	var bits := 1 << (2 * Cabin.COLS) | 1 << (2 * Cabin.COLS + 1)
	check(ship.cabin.roof_cells == bits, "the boat knows which cells are roofed (%d)" % ship.cabin.roof_cells)
	var turn := ship.rotation.y
	for lean: Vector3 in [Vector3.ZERO, Vector3(0.08, 0.9, -0.06)]:
		ship.rotation.y = turn + lean.y
		await get_tree().physics_frame
		await get_tree().physics_frame
		ship._body.rotation = Vector3(lean.x, 0, lean.z)
		var found := WillowRain.gather(world, ship.global_position)
		var space := ship.get_global_transform_interpolated() * ship._body.transform
		var bed := space * Vector3(Cabin.cell_mid(Vector3i(0, 2, 1)).x, WillowRain.ROOF_TOP, Cabin.cell_mid(Vector3i(0, 2, 1)).z + 0.6)
		var pane := space * Vector3(Cabin.cell_mid(Vector3i(1, 2, 1)).x - 0.5, WillowRain.ROOF_TOP, Cabin.cell_mid(Vector3i(1, 2, 1)).z - 0.6)
		var porch := space * Vector3(0.3, WillowModel.DECK_Y, -3.1)
		var middle := space * Vector3(0.9, WillowModel.DECK_Y, Cabin.cell_mid(Vector3i(1, 0, 1)).z)
		var under := WillowRain.stop(found, Vector2(bed.x, bed.z))
		var ceiling := WillowModel.DECK_Y + Cabin.TALL + (Pieces.ROOF_RISE - 0.1) * Cabin.ROOF_LOOK.y
		var high := (space.affine_inverse() * Vector3(bed.x, under, bed.z)).y
		check(found[2] == 1 and absf(under - bed.y) < 0.03 and high > ceiling, "rain stops at the bedroom roof, %.2f m over the deck, above its ceiling (lean %v)" % [high - WillowModel.DECK_Y, lean])
		check(absf(WillowRain.stop(found, Vector2(pane.x, pane.z)) - pane.y) < 0.03, "and under the skylight")
		check(is_inf(WillowRain.stop(found, Vector2(porch.x, porch.z))) and is_inf(WillowRain.stop(found, Vector2(middle.x, middle.z))), "but falls on the porch and the open deck")
	ship.rotation.y = turn
	await get_tree().physics_frame
	check(WillowRain.gather(world, ship.global_position + Vector3(WillowRain.NEAR + 5.0, 0, 0))[2] == 0, "boats out of the rain's reach cost nothing")


func _refusals() -> void:
	Save.give({"plank": 20, "stone": 12, "copper": 3, "glass": 1, "wood": 3})
	var why := await _build_at("campfire", Vector3(0, WillowModel.DECK_Y, -2.0), Vector3(0, 0, -1.0))
	check(why == "An open fire would burn the deck. A clay stove is safe" and _count("campfire") == 0, "no campfire on a wooden deck (%s)" % why)
	why = await _buy("stove", Vector3(0.4, WillowModel.DECK_Y, -1.75), 0.0)
	check(why.is_empty() and _count("stove") == 1, "a clay stove is fine (%s)" % why)
	why = await _build_at("planter", Vector3(-0.9, WillowModel.DECK_Y, -2.2), Vector3(0, 0, -1.0))
	check(why.begins_with("Earth is too heavy for this boat"), "planters stay ashore (%s)" % why)
	# Overlaps.
	why = await _buy("chest", _room("bed").pos + Vector3(0.1, 0, 0.1), 0.0)
	check(why.ends_with("is in the way") and _count("chest") == 1, "a chest won't go on the bed (%s)" % why)
	why = ship.cabin.why_not("wall", Vector3i(1, 2, 2), Vector3.ZERO, 0.0)
	check(why == "The bed is in the way", "no wall through the furniture (%s)" % why)
	why = await _buy("stool", Vector3(0.5, WillowModel.DECK_Y, WillowModel.BENCH_Z), 0.0)
	check(why == "Leave the bench free", "the porch bench stays free (%s)" % why)
	why = await _buy("table", Vector3(1.6, WillowModel.DECK_Y, -1.0), 0.0)
	check(why == "Keep it on the boards", "nothing hangs over the side (%s)" % why)
	# Too far: from the tip of the porch to the very back.
	await _feet(Vector3(0, 0, -3.4))
	var planks := Save.count("plank")
	why = await _buy("stool", Vector3(1.2, WillowModel.DECK_Y, 2.5), 0.0)
	check(why == "Too far away" and Save.count("plank") == planks, "too far away, and the plank comes back (%s)" % why)
	# No money.
	var pack := Save.pack.duplicate()
	Save.pack = {}
	why = await _build_at("wall", Cabin.edge_mid(Vector3i(0, 0, 3)) + Vector3.UP, Vector3(0, 0, -1.6))
	check(why == "Not enough materials" and not ship.cabin.slots.has(Vector3i(0, 0, 3)), "no planks, no wall (%s)" % why)
	Save.pack = pack
	# Roofs.
	why = await _build_at("roof", Cabin.cell_mid(Vector3i(0, 1, 1)) + Vector3.UP * 2.4, Vector3(-0.6, 0, -1.6))
	check(why.is_empty() and ship.cabin.slots.has(Vector3i(0, 1, 1)), "a roof reaches over the next cell (%s)" % why)
	check(ship.cabin.why_not("roof", Vector3i(1, 0, 1), Vector3.ZERO, 0.0) == "A roof needs a wall under it", "but not two cells out")
	check(ship.cabin.why_not("roof", Vector3i(5, 1, 1), Vector3.ZERO, 0.0) == "Roofs go over the deck", "and not off the grid")


func _take_back() -> void:
	me().hold("hammer")
	me().hands.builder.choose("")
	var chest := _room("chest")
	check(ship.cabin.why_keep(chest.id) == "Empty it first", "a chest with things in it stays")
	var rug := _room("rug")
	await _feet(Vector3(0.9, 0, -1.0))
	face(_point(rug.pos + Vector3(-0.5, 0.02, 0.3)))
	await wait(0.15)
	Save.pack = {}
	await tap("take_down")
	await wait(0.25)
	check(_room("rug") == null and Save.count("rug") == 1, "took the rug back with X")
	var stool := _room("stool")
	await _feet(Vector3(-0.9, 0, -0.95))
	face(_point(stool.pos + Vector3.UP * 0.3))
	await wait(0.15)
	await tap("take_down")
	await wait(0.25)
	check(_room("stool") == null and Save.count("plank") + PieceItems.count("stool") == 1, "and the stool, plank and all")
	yard.order(ship.id, "unroom", {"piece": stool.id})
	await wait(0.25)
	check(Save.count("plank") + PieceItems.count("stool") == 1, "asking twice gives nothing twice")


func _sail_and_dock() -> void:
	me().hold("rod")
	await _feet(Vector3(0, 0, 3.25))
	face(ship.deck_pose(WillowModel.SEATS[0] + Vector3.UP * 0.36).origin)
	await wait(0.1)
	check(me().hands.prompt == "E  Steer", "the high chair offers to steer (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(not me().deck.up and ship.rider(me().id) == 0, "back in the captain's chair")
	await wait(0.8)
	var eye := ship.global_transform.affine_inverse() * me().camera.global_position
	var ridge := WillowModel.DECK_Y + Cabin.TALL + Pieces.ROOF_RISE * Cabin.ROOF_LOOK.y
	check(ship.cabin.see_through() > Cabin.HELM_SEE - 0.02, "the roofs go see-through for whoever steers (%.2f)" % ship.cabin.see_through())
	check(eye.y > ridge + Cabin.HELM_LIFT, "and the captain sits up taller under a roof (%.2f m up, ridges at %.2f)" % [eye.y, ridge])
	var sea := Vector3(0, 0, WillowModel.SEATS[0].z - 18.0)
	check(_in_sight(eye, sea, false) and not _in_sight(eye, sea, true), "from the wheel the sea 18 m ahead is in sight over the walls, though the roofs would hide it")
	var rooms := ship.cabin.rooms.size()
	await tap("forward")
	check(await until(func() -> bool: return ship.berth == Ship.Berth.FREE, 1.5), "casts off with the forward key")
	var from := ship.global_position
	press("forward")
	await wait(8.0)
	var pace := ship.motion.length()
	press("forward", false)
	check(pace > 3.0 and pace < 4.2 and ship.global_position.distance_to(from) > 12.0, "sails slowly, %.1f m/s" % pace)
	var heading := ship.rotation.y
	press("left")
	await wait(1.0)
	press("left", false)
	var turned := absf(angle_difference(heading, ship.rotation.y))
	check(turned > 0.15 and turned < 0.7, "and turns slowly (%.2f rad in a second)" % turned)
	press("down")
	await wait(1.0)
	press("down", false)
	check(absf(ship.global_position.y - Ocean.height(ship.global_position.x, ship.global_position.z)) < 0.05, "a houseboat never dives")
	await wait(1.5)
	check(yard.dock_for(ship) == dock or ship.global_position.distance_to(ShipDock.released_at(dock)) > HouseboatDock.LANE, "the dock is offered when close")
	# Back in: bring it in front of the slip and press E.
	yard._snap(ship, ShipDock.released_at(dock) + ShipDock.turn(dock) * Vector3(0.5, 0, 7.85), yard._yaw_of(dock) + 0.15)
	ship.global_position.y = Ocean.height(ship.global_position.x, ship.global_position.z)
	await wait(0.4)
	check(yard.dock_for(ship) == dock and me().hands.prompt == "E  Dock", "offers the houseboat dock (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 30.0), "one key brings it into the long slip (%v)" % ShipDock.seen_from(dock, ship.global_position))
	check(ship.cabin.rooms.size() == rooms, "with everything still on board")
	var exit := yard.exit_at(ship, 0)
	check(exit.is_finite() and ShipDock.seen_from(dock, exit).z < HouseboatDock.REACH, "steps off onto the jetty (%v)" % ShipDock.seen_from(dock, exit))
	await tap("up")
	await wait(0.7)
	check(me().deck.up and ship.cabin.see_through() == 0.0, "standing up, the roofs are solid again")


## Is the line from `eye` to `to`, both in the boat's space, clear of walls and furniture,
## and of roofs too when they count?
func _in_sight(eye: Vector3, to: Vector3, roofs: bool) -> bool:
	var look := (to - eye).normalized()
	for room: Cabin.Room in ship.cabin.rooms.values():
		if room.kind in Cabin.TOPS and not roofs:
			continue
		var box := ship.cabin._box(room)
		var t := Cabin._ray_box(eye, look, box[0], box[1])
		if t >= 0.0 and t < eye.distance_to(to):
			return false
	return true


func _save_and_load() -> void:
	var chest := _room("chest")
	var rooms := ship.cabin.rooms.size()
	var items: Dictionary = chest.data.items.duplicate()
	var title := ship.title
	world.save_world()
	world.load_world()
	await wait(0.4)
	ship = null
	for s: Ship in yard.ships.values():
		if s.kind == Ship.WILLOW:
			ship = s
	check(ship != null and ship.cabin.rooms.size() == rooms and ship.title == title, "the Willow comes back from the save with its rooms (%d)" % (ship.cabin.rooms.size() if ship != null else 0))
	if ship == null:
		return
	chest = _room("chest")
	check(chest != null and chest.data.get("items", {}) == items, "the chest still holds its things")
	check(_room("bed").data.get("who", "") == Net.name_of(me().id), "and the bed is still ours")
	check(ship.cabin.slots.has(Vector3i(0, 1, 1)) and ship.cabin.has_roof() and ship.cabin._lights.size() >= 1, "the roof and the lit lamp too")
	dock = yard.dock_piece(ship.home)
	check(ship.berth == Ship.Berth.HELD and dock != null and dock.kind == ShipDock.HOUSEBOAT, "lying in its own slip")


## A ship card from before houseboats, and a piece this copy doesn't know.
func _old_worlds() -> void:
	var cards := yard.save_state()
	var willow: Dictionary = {}
	for card: Dictionary in cards:
		if card.kind == Ship.WILLOW:
			willow = card
	var odd: Array = willow.rooms.duplicate()
	odd.append([900, "mystery_mod_lamp", Vector3i(-1, -1, 0), Vector3(0, WillowModel.DECK_Y, -3.0), 0.0, {"glow": 3}])
	willow["rooms"] = odd
	var acorn := {"id": 77, "at": Vector3(40, 0, -110), "yaw": 0.0, "kind": Ship.ACORN, "title": "Old Acorn"}
	var walnut := {"id": 78, "at": Vector3(48, -0.1, -110), "yaw": 0.0, "title": "Old Walnut"}
	yard.load_state([willow, acorn, walnut])
	await wait(0.3)
	ship = yard.ships.get(willow.id)
	check(ship != null and ship.cabin.strangers.size() == 1 and ship.cabin.save().size() == odd.size(), "a mod piece nobody has any more is kept in the save")
	check(yard.ships.has(77) and yard.ships[77].kind == Ship.ACORN and yard.ships[77].cabin == null and yard.ships.has(78) and yard.ships[78].kind == Ship.WALNUT, "older ships load as they were")
	yard.ships[77].queue_free()
	yard.ships.erase(77)
	yard.ships[78].queue_free()
	yard.ships.erase(78)
	dock = yard.dock_piece(ship.home)


## Black out, and wake up on board by the bed.
func _wake_aboard() -> void:
	if ship.rider(me().id) >= 0:
		yard._clear_seat(ship, me().id)
	me().teleport(Vector3(20, 1.3, -60))
	await wait(0.3)
	world._on_black_out("test")
	check(await until(func() -> bool: return ship.rider(me().id) >= 0 and me().deck.up, 5.0), "blacked out and woke up on board")
	var bed := _room("bed")
	check(bed != null and me().deck.at.distance_to(bed.pos) < 1.6, "beside the bed (%v)" % me().deck.at)


# ------------------------------------------------------------------ host and guest

func _mark(stage: String) -> void:
	FileAccess.open(sync.path_join(stage), FileAccess.WRITE).store_string(stage)


func _seen(stage: String) -> bool:
	return FileAccess.file_exists(sync.path_join(stage))


func _host() -> void:
	Save.player_name = "Host"
	check(Net.host({"port": coop_port(PORT)}) == "", "host opens the world")
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("free_ideas", true)
	world.lurker.set_physics_process(false)
	await wait(0.4)
	if not await _dock_and_boat(true):
		_mark("ready")
		return
	_mark("ready")
	check(await until(func() -> bool: return _seen("guest_built"), 40.0), "the guest built on the boat")
	var wall: int = ship.cabin.slots.get(Vector3i(0, 1, 3), 0)
	check(wall > 0 and ship.cabin.rooms[wall].kind == "wall", "the host sees the guest's wall")
	check(not ship.cabin.slots.has(Vector3i(1, 1, 3)) and not ship.cabin.slots.has(Vector3i(1, 0, 3)), "no free walls for the guest's tricks")
	check(await until(func() -> bool: return _seen("guest_door"), 20.0), "the guest opened the door")
	var door: int = ship.cabin.slots.get(Vector3i(0, 0, 3), 0)
	check(door > 0 and ship.cabin.rooms[door].data.get("open", false), "the host sees the door open")
	check(await until(func() -> bool: return _seen("guest_helm"), 20.0), "the guest took the wheel")
	await wait(0.3)
	check(ship.cabin.slots.has(Vector3i(0, 0, 1)) and ship.crew[0] > 1 and ship.cabin.see_through() == 0.0, "the host sees the guest's roof, solid as ever (%.2f)" % ship.cabin.see_through())
	check(WillowRain.gather(world, ship.global_position)[2] == 1, "and the rain stops at it here too")
	_mark("host_done")
	await until(func() -> bool: return _seen("guest_done"), 20.0)


func _guest() -> void:
	Save.player_name = "Guest"
	if not await until(func() -> bool: return _seen("ready"), 40.0):
		check(false, "the host got ready")
		return
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest joins")
	if not await until(func() -> bool: return Net.active and me() != null and yard.ships.size() == 1, 15.0):
		check(false, "the guest receives the Willow")
		return
	ship = yard.ships.values()[0]
	await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 6.0)
	dock = yard.dock_piece(ship.home)
	check(ship.kind == Ship.WILLOW and ship.cabin != null and dock != null and dock.kind == ShipDock.HOUSEBOAT, "the guest sees the Willow in its slip")
	# Not aboard: no building.
	Save.give({"plank": 30, "glass": 4})
	var planks := Save.count("plank")
	yard.buy(ship.id, "room", Base.price("wall", 0), {"kind": "wall", "slot": Vector3i(1, 0, 3), "pos": Vector3.ZERO, "yaw": 0.0})
	await wait(0.6)
	check(not ship.cabin.slots.has(Vector3i(1, 0, 3)) and Save.count("plank") == planks, "building from the jetty is refused and paid back (%s)" % (said[-1] if said else ""))
	me().teleport(world.base.pieces[dock.id].node.global_transform * Vector3(HouseboatDock.SIDE, 0.05, 1.5))
	await wait(0.5)
	yard.order(ship.id, "board")
	check(await until(func() -> bool: return ship.rider(me().id) >= 0, 3.0), "the guest climbs aboard")
	await tap("up")
	await wait(0.4)
	check(me().deck.up, "and stands up")
	me().angler.message.connect(func(words: String) -> void: said.append(words))
	Save.pack = {"plank": 30, "glass": 4}
	var why := await _build_at("wall", Cabin.edge_mid(Vector3i(0, 1, 3)) + Vector3.UP, Vector3(-0.6, 0, -0.4))
	await until(func() -> bool: return ship.cabin.slots.has(Vector3i(0, 1, 3)), 2.0)
	check(ship.cabin.slots.has(Vector3i(0, 1, 3)) and Save.count("plank") == 27, "the guest builds a wall and pays for it (%s)" % why)
	why = await _build_at("door", Cabin.edge_mid(Vector3i(0, 0, 3)) + Vector3.UP, Vector3(-0.6, 0, -0.4))
	await until(func() -> bool: return ship.cabin.slots.has(Vector3i(0, 0, 3)), 2.0)
	check(ship.cabin.slots.has(Vector3i(0, 0, 3)), "and a door (%s)" % why)
	# Tricks: claim to have paid, with nothing; ask for a piece that isn't there; a fire.
	said.clear()
	yard._pay_request(ship.id, "room", {"kind": "wall", "slot": Vector3i(1, 1, 3), "pos": Vector3.ZERO, "yaw": 0.0, "paid": {}, "from": {}}, {})
	await wait(0.3)
	yard._request.rpc_id(1, ship.id, "room", {"kind": "glass_wall", "slot": Vector3i(1, 1, 3), "paid": {"plank": 2, "glass": 5}, "from": {}}, 0)
	await wait(0.3)
	yard._request.rpc_id(1, ship.id, "cabin", {"piece": 999, "what": "get", "items": {"plank": 50}}, 0)
	await wait(0.3)
	yard._request.rpc_id(1, ship.id, "room", {"kind": "kiln", "pos": Vector3(0, WillowModel.DECK_Y, -3.0), "yaw": 0.0, "paid": {"stone": 12}, "from": {}}, 77)
	await wait(0.6)
	check(not ship.cabin.slots.has(Vector3i(1, 1, 3)) and Save.count("plank") == 23 and _count("kiln") == 0, "free walls, fake chests and fires are all refused (%s)" % ", ".join(said))
	_mark("guest_built")
	await _feet(Vector3(-0.9, 0, -1.4))
	face(_point(Cabin.edge_mid(Vector3i(0, 0, 3)) + Vector3.UP * 1.1))
	await wait(0.15)
	check(me().hands.prompt == "E  Open", "the guest looks at the door (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return ship.cabin.rooms[ship.cabin.slots[Vector3i(0, 0, 3)]].data.get("open", false), 3.0), "the guest opens the door on board")
	_mark("guest_door")
	Save.give({"plank": 3})
	why = await _build_at("roof", Cabin.cell_mid(Vector3i(0, 0, 1)) + Vector3.UP * 2.4, Vector3(-0.6, 0, 0.5))
	await until(func() -> bool: return ship.cabin.slots.has(Vector3i(0, 0, 1)), 2.0)
	check(ship.cabin.slots.has(Vector3i(0, 0, 1)) and ship.cabin.roof_cells == 1, "the guest puts a roof over the front room (%s)" % why)
	await _feet(Vector3(0, 0, 3.25))
	face(ship.deck_pose(WillowModel.SEATS[0] + Vector3.UP * 0.36).origin)
	await wait(0.15)
	await tap("interact")
	await wait(0.9)
	check(not me().deck.up and ship.rider(me().id) == 0 and ship.cabin.see_through() > Cabin.HELM_SEE - 0.02, "at the wheel the guest sees through it (%.2f)" % ship.cabin.see_through())
	_mark("guest_helm")
	await until(func() -> bool: return _seen("host_done"), 20.0)
	_mark("guest_done")
	Net.leave()
