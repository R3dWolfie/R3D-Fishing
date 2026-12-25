extends Bot
## The Coconut: its dock, steering and diving, walking about inside, the pool, the sand on
## top, furniture, beds and chests, parking on the sea floor, saving, and a guest on a
## second computer who lives in it too and tries a few tricks.

const PORT := 19993
const More := preload("res://tests/coconut_more.gd")
const FLOOR := CocoHull.FLOOR
const DECK := CocoHull.DECK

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
	if not More.parts().is_empty():
		await More.new(self).solo()
		return
	_sums()
	if not await _dock_and_ship(false):
		return
	await _aboard()
	await _furnish()
	await _set_off()
	await _dive_and_walk()
	await _pool(2.0)
	await _pool(40.0)
	await _too_fast()
	await _on_top()
	await _on_the_floor()
	await _husk()
	await _deep()
	await _home_again()
	await _save_and_load()
	await _wake_aboard()
	await More.new(self).solo()


func _feet(at: Vector3) -> void:
	me().deck.at = Vector3(at.x, ship.deck_height(at), at.z)
	me().deck.landed = true
	me().deck.pace = Vector2.ZERO
	await wait(0.1)


func _point(local: Vector3) -> Vector3:
	return ship._body.global_transform * local


func _look(local: Vector3) -> String:
	face(_point(local))
	await wait(0.12)
	return me().hands.prompt


## What the shape says, without a ship in the water.
func _sums() -> void:
	var spec: Dictionary = Ship.KINDS[Ship.COCONUT]
	check(spec.seats.size() == 6 and spec.dives and spec.safe == [80.0, 130.0, 200.0] and spec.speed == 2.6, "seats for six, slow, and 80, 130 and 200 m down")
	check(Ideas.LIST.coconut.needs == "walnut" and Ideas.LIST.coconut.branch == "Under water" and Ideas.LIST.coconut.card.y == 4 and Ideas.for_piece(CocoDock.KIND) == "coconut", "its idea comes after the submarine, in a row of its own under water")
	var clear := true
	for id: String in Ideas.LIST:
		if id != "coconut" and Ideas.LIST[id].branch == "Under water" and Ideas.LIST[id].card == Ideas.LIST.coconut.card:
			clear = false
	check(clear, "no other card lies on its place")
	# Heads and hats: everybody has room, standing at the wall and sitting anywhere.
	var worst := 0.0
	var who := ""
	var lowest := INF
	for look: Dictionary in _looks():
		var body := SubSnug.body_of(look, 0, hash(look))
		var points := PackedVector3Array()
		for part: String in ["trunk", "back", "tail"]:
			points.append_array(body[part])
		points.append_array(SubSnug.head_points(body, "face", 0.0, Vector2.ZERO))
		points.append_array(SubSnug.head_points(body, "ears", 0.0, Vector2.ZERO))
		var tall := 0.0
		for p in points:
			tall = maxf(tall, p.y)
		lowest = minf(lowest, CocoHull.IN.y - FLOOR - tall)
		for n in 6:
			var turn := Basis(Vector3.UP, CocoModel.TURNS[n])
			for p in points:
				var k := CocoHull.out_in(CocoModel.SEATS[n] + turn * p)
				if k > worst:
					worst = k
					who = "%s in seat %d" % [look.animal, n]
		# On their feet right at the wall, turned any way.
		var stands := PackedVector3Array()
		for p in points:
			if p.y > 0.55 or Vector2(p.x, p.z).length() < 0.3:
				stands.append(p)
		for i in 12:
			var a := TAU * i / 12.0
			var size := CocoHull.floor_size(CocoWalk.ROOM)
			var foot := Vector3(cos(a) * size.x, FLOOR, sin(a) * size.y)
			for p in stands:
				var k := CocoHull.out_in(foot + Basis(Vector3.UP, atan2(-foot.x, -foot.z)) * Vector3(p.x, p.y, minf(p.z, 0.40)))
				if k > worst + 0.06:
					worst = k
					who = "%s standing at %.1f" % [look.animal, a]
	check(worst < 1.0, "no head, hat, ear or tail goes through the wall, sitting or standing (%.3f, %s)" % [worst, who])
	check(lowest > 0.6, "%.2f m over the tallest hat" % lowest)
	# Others see where we are as exactly as they need to.
	var d := DeckWalk.new()
	var off := 0.0
	var ground := 0.0
	var boat := Ship.new()
	boat.kind = Ship.COCONUT
	boat.spec = spec
	for at: Vector3 in [Vector3(0.4, FLOOR, 1.0), Vector3(-1.9, FLOOR, -0.7), Vector3(0.3, FLOOR, -3.0), Vector3(0.6, DECK, -1.9), Vector3(-1.1, DECK - 0.32, 0.8), Vector3(0.95, FLOOR + 0.30, 2.2)]:
		d.stand(at, boat)
		d.at = at
		var other := DeckWalk.new()
		other.read(d.pack())
		other.fit(boat)
		off = maxf(off, Vector2(other.at.x - at.x, other.at.z - at.z).length())
		ground = maxf(ground, absf(other.at.y - at.y))
	check(off < 0.08 and ground < 0.035, "others see us stand within %.0f cm, and nobody floats (%.1f cm)" % [off * 100.0, ground * 100.0])
	var liar := DeckWalk.new()
	liar.read(1 << 44 | 63 << 45 | 127 << 51 | 4 << 58)
	liar.fit(boat)
	check((Vector2(liar.at.x, liar.at.z) / CocoHull.floor_size()).length() < 1.0, "a place outside the wall is taken as one inside it (%v)" % liar.at)
	boat.free()


func _looks() -> Array:
	var out: Array = []
	for animal: String in Wardrobe.ANIMALS:
		out.append(Wardrobe.of_animal(animal))
	for id: String in Wardrobe.CLOTHES:
		if Wardrobe.CLOTHES[id].slot in ["hat", "back"]:
			for animal: String in ["cat", "rabbit", "dragon"]:
				var look := Wardrobe.of_animal(animal)
				look.wear = {Wardrobe.CLOTHES[id].slot: [id, 1]}
				out.append(look)
	var most := Wardrobe.of_animal("rabbit")
	most.merge({"horns": "antlers", "tail": "squirrel", "body": "rounder", "wear": {"hat": ["witch_hat", 1], "back": ["moth_wings", 5]}}, true)
	out.append(most)
	return out


## The idea, the sling between two palms off the end of the pier, and the ship.
func _dock_and_ship(free: bool) -> bool:
	if not free:
		Ideas.bought.erase("coconut")
		check(world.base.why_not(CocoDock.KIND, Vector3i(-1, 0, -17), 0).begins_with("Idea: Coconut submarine, $1800"), "the dock needs the idea first (%s)" % world.base.why_not(CocoDock.KIND, Vector3i(-1, 0, -17), 0))
	Net.set_rule("free_ideas", true)
	check(world.base.why_not(CocoDock.KIND, Vector3i(-1, 0, -13), 0).begins_with("Too shallow"), "close to the beach it's too shallow (%s)" % world.base.why_not(CocoDock.KIND, Vector3i(-1, 0, -13), 0))
	var cell := Vector3i.ZERO
	var dir := -1
	for z in range(-20, -13):
		for side: Array in [[Vector3i(-1, 0, z), 0], [Vector3i(1, 0, z), 2]]:
			if dir < 0 and world.base.why_not(CocoDock.KIND, side[0], side[1]).is_empty():
				cell = side[0]
				dir = side[1]
	check(dir >= 0, "deep water beside the far end of the pier takes one (%v)" % cell)
	if dir < 0:
		return false
	me().teleport(Pieces.center(cell + Pieces.DIRS[dir]) + Vector3(0, 0.05, 0))
	await wait(0.3)
	Save.pack = {}
	check(world.base.build(CocoDock.KIND, cell, dir, Vector3.ZERO, 0.0) == "Not enough materials", "the dock checks the pack")
	Save.give(Base.price(CocoDock.KIND, 0))
	var why := world.base.build(CocoDock.KIND, cell, dir, Vector3.ZERO, 0.0)
	await wait(0.3)
	dock = world.base.piece_in(Base.key(cell, 1))
	check(why.is_empty() and dock != null and dock.kind == CocoDock.KIND and Save.pack.is_empty(), "built its dock (%s)" % why)
	if dock == null:
		return false
	var out := cell - Pieces.DIRS[dir]
	var shut := true
	for along in 3:
		shut = shut and world.base.why_not("floor", out - Pieces.DIRS[dir] * along, 0) == "Leave the water in the dock open"
	check(shut, "the water of its slip stays open three cells out")
	var cost: Dictionary = Ship.KINDS.coconut.cost
	check(yard.buy(dock.id, "build", cost) == "Not enough materials", "the Coconut checks the pack")
	Save.give(cost)
	why = yard.buy(dock.id, "build", Shipyard.price(cost))
	await wait(0.3)
	ship = yard.moored(dock.id)
	check(why.is_empty() and ship != null and ship.kind == Ship.COCONUT and ship.cabin != null and Save.pack.is_empty(), "paid for a Coconut (%s)" % why)
	if ship == null:
		return false
	check(not CocoHull.dry(ship.global_position), "nothing is dry in there while it's being built")
	ship.build_left = minf(ship.build_left, 1.0)
	check(await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 6.0), "the sling finishes it")
	var triangles := 0
	var draws := 0
	for node: Node in ship._body.find_children("*", "MeshInstance3D", true, false):
		var mesh: ArrayMesh = (node as MeshInstance3D).mesh as ArrayMesh
		if mesh != null and node.visible and mesh.get_surface_count() > 0:
			triangles += mesh.surface_get_array_len(0) / 3
			draws += 1
	check(triangles <= 90000 and draws <= 42, "its model takes %d triangles in %d pieces" % [triangles, draws])
	check(ship.fits(ship.global_position) and absf(angle_difference(ship.rotation.y, yard._yaw_of(dock))) < 0.02, "it lies in its sling with its face out to sea")
	check(absf(ship.global_position.y - Ocean.height(ship.global_position.x, ship.global_position.z)) < 0.12, "and floats there")
	return true


## From the walkway into the captain's seat, on our feet, round the room, up the ladder.
func _aboard() -> void:
	me().teleport(dock.node.global_transform * Vector3(CocoDock.JETTY, 0.05, 3.0))
	await wait(0.3)
	face(ship.global_position + Vector3.UP * 0.6)
	await wait(0.1)
	check(me().hands.prompt.begins_with("E  Board Coconut"), "from the jetty E boards it (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(ship.rider(me().id) == 0 and not me().deck.up and me()._critter.sitting, "and we sit at the wheel")
	check(me().hands.prompt == "E  Step out", "at the dock E steps out again (%s)" % me().hands.prompt)
	check(me().hands.keys.contains("Space  Stand up"), "and Space is there to look round the room (%s)" % me().hands.keys)
	var eye := ship.global_transform.affine_inverse() * me().camera.global_position
	check(CocoHull.out_in(eye) < 0.8 and eye.z < -2.3 and eye.y > -0.35 and eye.y < 0.2, "looking out of the big window (%v)" % eye)
	await tap("up")
	await wait(0.2)
	check(me().deck.up and absf(me().deck.at.y - FLOOR) < 0.02, "Space stands us up on the boards (%v)" % me().deck.at)
	# All round the room with every key. The wall holds, and so do the ship's own things.
	var inside := true
	var clear := true
	for way: String in ["left", "back", "right", "forward", "left", "back"]:
		press(way)
		press("sprint", way in ["back", "right"])
		for i in 45:
			await get_tree().physics_frame
			if not me().deck.up:
				break
			var at := me().deck.at
			inside = inside and CocoHull.out_in(at + Vector3.UP * 0.05) < 0.97 and absf(at.y - me().global_position.y + ship.global_position.y) < 0.03
			for post: Array in CocoWalk.POSTS:
				clear = clear and Vector2(at.x, at.z).distance_to(post[0]) > float(post[1]) - 0.02
		press(way, false)
		if not me().deck.up:
			break
	press("sprint", false)
	check(inside and clear and me().deck.up, "running about, the round wall and the ladder stop us (%v)" % me().deck.at)
	await _feet(Vector3(0.4, FLOOR, 0.2))
	check(await _look(Vector3(CocoHull.LADDER.x, 0.1, CocoHull.LADDER.y)) == "E  Climb up on top", "the ladder leads up (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(CocoWalk.on_top(me().deck.at) and absf(me().global_position.y - ship.global_position.y - DECK) < 0.03, "onto the sand")
	check(await _look(Vector3(0, 1.9, -9.0)) == "E  Step out", "and off it at the dock (%s)" % me().hands.prompt)
	check(await _look(Vector3(CocoHull.LADDER.x, DECK, CocoHull.LADDER.y)) == "E  Climb down inside", "or down the hatch again (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.2)
	check(not CocoWalk.on_top(me().deck.at), "back inside")


func _build_at(kind: String, local: Vector3, feet: Vector3) -> String:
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


func _count(kind: String) -> int:
	return ship.cabin.rooms.values().filter(func(r: Cabin.Room) -> bool: return r.kind == kind).size()


func _room(kind: String) -> Cabin.Room:
	for room: Cabin.Room in ship.cabin.rooms.values():
		if room.kind == kind:
			return room
	return null


## Our own things inside, with the hammer, paid and given back.
func _furnish() -> void:
	Save.pack = {}
	Save.give({"plank": 80, "glass": 12, "fibre": 40, "wood": 10, "copper": 10, "stone": 20, "rope": 6, "rug": 1})
	var planks := Save.count("plank")
	var why := await _build_at("stool", Vector3(0.75, FLOOR, 0.2), Vector3(-0.4, 0, 0.5))
	check(why.is_empty() and _count("stool") == 1 and Save.count("plank") == planks - int(Base.price("stool", 0).get("plank", 0)), "a stool with the hammer, at the price it has at home (%s)" % why)
	why = await _buy("bed", Vector3(-1.6, FLOOR, -0.1), 0.0)
	check(why.is_empty() and _count("bed") == 1, "a bed along the wall (%s)" % why)
	why = await _buy("lamp", Vector3(-1.5, FLOOR, 1.35), 0.0)
	check(why.is_empty() and _count("lamp") == 1 and ship.cabin._lights.size() == 1, "a lamp, and it lights up (%s)" % why)
	why = await _buy("chest", Vector3(1.75, FLOOR, -0.45), -PI / 2)
	check(why.is_empty() and _count("chest") == 1, "a chest across from it (%s)" % why)
	why = await _buy("rug", Vector3(0.0, FLOOR, -0.4), 0.0)
	check(why.is_empty() and _count("rug") == 1, "a rug (%s)" % why)
	# What doesn't go.
	for no: Array in [["chest", Vector3(2.25, FLOOR, 0.0), "The wall is in the way", "not through the round wall"],
			["stool", Vector3(0.0, FLOOR, -2.6), "Leave the captain some room", "the captain's seat stays free"],
			["stool", Vector3(0.0, FLOOR, 2.3), "Leave the pool free", "so does the pool"],
			["stool", Vector3(1.0, FLOOR, 0.9), "Leave the ladder free", "and the ladder"],
			["chest", Vector3(-1.4, FLOOR, 0.3), "The bed is in the way", "nothing goes into other furniture"],
			["stool", Vector3(0.0, FLOOR + 1.0, 0.0), "Needs a flat place to stand", "or hangs in the air"],
			["wall", Vector3.ZERO, "The hull is wall and roof enough", "no walls are needed"],
			["campfire", Vector3(0, FLOOR, 0), "An open fire is too smoky in here. A clay stove is fine", "no open fire"],
			["compost_bin", Vector3(0, FLOOR, 0), "That needs a garden under it", "compost stays ashore"]]:
		why = ship.cabin.why_not(no[0], Vector3i(0, 1, 2) if no[0] == "wall" else Vector3i(-1, -1, 0), no[1], 0.0)
		check(why == no[2], "%s (%s)" % [no[3], why])
	# Everything that may stand somewhere at the wall stays inside it, whatever its height.
	var worst := 0.0
	for kind: String in ["bookshelf", "stove", "sofa", "table", "chest", "parts_shelf"]:
		var half := Base.size_of(kind, {}) * 0.5
		for i in 48:
			var a := TAU * i / 48.0
			for r in 14:
				var at := Vector3(cos(a) * (1.0 + r * 0.1), FLOOR, sin(a) * (1.4 + r * 0.17))
				if not ship.cabin.plan.why_not(at, a, half).is_empty():
					continue
				for x: float in [-1.0, 1.0]:
					for z: float in [-1.0, 1.0]:
						for y: float in [0.0, 1.0, 2.0]:
							worst = maxf(worst, CocoHull.out_in(at + Basis(Vector3.UP, a) * Vector3(x * half.x, y * half.y, z * half.z)))
	check(worst < 0.995, "tall and wide things stay inside the wall wherever they're allowed (%.3f)" % worst)
	var pack := Save.pack.duplicate()
	why = await _buy("table", Vector3(2.4, FLOOR, 0.4), 0.0)
	check(not why.is_empty() and Save.pack == pack, "a refused table is paid back (%s)" % why)
	# Living with it.
	me().hold("rod")
	await _feet(Vector3(0.75, FLOOR, -0.45))
	check(await _look(_room("chest").pos + Vector3.UP * 0.35) == "E  Chest", "the chest opens (%s)" % me().hands.prompt)
	var code := ship.id << 16 | _room("chest").id
	check(Houseboat.chest_put(world, code, {"wood": 5}).is_empty(), "and takes things")
	await wait(0.3)
	check(_room("chest").data.get("items", {}).get("wood", 0) == 5, "five logs lie in it")
	check(await _look(_room("lamp").pos + Vector3.UP * 0.9) == "E  Put out", "the lamp has its switch (%s)" % me().hands.prompt)
	await _feet(Vector3(-0.3, FLOOR, 0.3))
	var words := await _look(_room("bed").pos + Vector3.UP * 0.4)
	check(words.begins_with("E  ") and "Cosy" in words, "the bed says how cosy it is in here (%s)" % words.replace("\n", ", "))
	check(Cosy.of_cabin(ship.cabin, _room("bed")).have.has("walls"), "round windows count as something on the walls")
	me().deck.at = Vector3(0.1, FLOOR, -0.3)
	me().yaw = ship.rotation.y + PI / 2
	press("forward")
	await wait(1.2)
	press("forward", false)
	check(me().deck.at.x > _room("bed").pos.x + 0.3, "furniture stops a step (%v)" % me().deck.at)


## Off to sea: E at the wheel, W, and it goes slowly. It stops where we let go.
func _set_off() -> void:
	await _feet(Vector3(0.3, FLOOR, -1.6))
	check(await _look(CocoModel.SEATS[0] + Vector3.UP * 0.4) == "E  Steer", "the captain's seat offers to steer (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(not me().deck.up and ship.rider(me().id) == 0, "sat at the wheel")
	await tap("forward")
	check(await until(func() -> bool: return ship.berth == Ship.Berth.FREE, 1.5), "W casts off")
	var from := ship.global_position
	press("forward")
	await wait(11.0)
	var pace := ship.motion.length()
	press("sprint")
	await wait(3.0)
	var fast := ship.motion.length()
	press("sprint", false)
	press("forward", false)
	check(pace > 2.2 and pace < 2.9 and fast > pace + 0.4 and fast < 3.9, "it goes %.1f m/s, and %.1f with the run key" % [pace, fast])
	check(ship.global_position.distance_to(from) > 20.0, "out of its sling and away (%.0f m)" % ship.global_position.distance_to(from))
	var heading := ship.rotation.y
	press("left")
	await wait(2.0)
	press("left", false)
	var turned := absf(angle_difference(heading, ship.rotation.y))
	check(turned > 0.25 and turned < 1.05, "and turns slowly (%.2f rad in two seconds)" % turned)
	yard._snap(ship, Vector3(16, 0, -84), 0.4)
	await wait(1.0)


func _at_depth(deep: float) -> void:
	yard._snap(ship, Vector3(16, -deep, -84) if deep < 30.0 else Vector3(16, -deep, -100), 0.4)
	await wait(0.4)


## Down with Ctrl, up with Space, and everything stays dry while somebody walks about.
func _dive_and_walk() -> void:
	press("down")
	await wait(4.0)
	press("down", false)
	await wait(2.5)
	var deep := -ship.global_position.y
	check(deep > 3.0 and deep < 9.0, "Ctrl takes it down (%.1f m)" % deep)
	check(not me().under and not me().swimming and me().oxygen >= Save.tank_seconds() - 0.5, "dry at the wheel, with air")
	await wait(2.5)
	check(absf(-ship.global_position.y - deep) < 0.25, "with the keys let go it stays at that depth (%.2f m)" % (-ship.global_position.y - deep))
	await tap("up")
	await wait(0.3)
	check(not me().deck.up, "under water Space is for going up, not for standing up")
	await _at_depth(25.0)
	await tap("interact")
	await wait(0.2)
	check(me().deck.up and me().hands.prompt != "E  Get out", "E lets go of the wheel")
	# A friend steers: the ship moves and turns under us.
	ship.crew[1] = me().id
	ship.crew[0] = 0
	me()._ship_seat = 1
	await _feet(Vector3(-1.0, FLOOR, -0.2))
	var stood := me().deck.at
	for i in 90:
		ship.motion = ship.basis * Vector3(0, -0.4, -2.4)
		ship.spin = 0.4
		ship.rotation.y -= 0.4 / 60.0
		ship.global_position += ship.motion / 60.0
		await get_tree().physics_frame
	check(me().deck.at.distance_to(stood) < 0.001 and me().global_position.distance_to(ship.deck_pose(stood).origin) < 0.12, "nobody slides while it dives and turns")
	press("forward")
	var dry := true
	for i in 60:
		await get_tree().physics_frame
		dry = dry and not world.base.is_wet(me().eye()) and not me().under
	press("forward", false)
	check(dry and not me().swimming, "walking about 25 m down, dry all the way")
	check(world.base.is_wet(ship.global_transform * Vector3(0, 0, -5.4)) and world.base.is_wet(ship.global_transform * Vector3(3.4, 0, 0)), "and the sea is right outside")
	check(world.wind_sheltered(me().eye()) and world.sheltered(me().eye()) and Weather.rain_at(me().eye(), world) == 0.0, "no wind, no rain, and nothing can follow us in")
	check(await _look(Vector3(CocoHull.LADDER.x, 0.2, CocoHull.LADDER.y)) in ["The hatch opens at the surface", me().hands.prompt] and not CocoWalk.on_top(me().deck.at), "the hatch stays shut down here (%s)" % me().hands.prompt)
	ship.motion = Vector3.ZERO


## Out by the pool and in again, at a depth.
func _pool(deep: float) -> void:
	await _at_depth(deep)
	await _feet(Vector3(0.0, FLOOR, 0.95))
	var words := await _look(Vector3(0, FLOOR - 0.1, 2.35))
	check(words == "E  Dive out", "at %.0f m the pool offers to dive out (%s)" % [deep, words])
	await tap("interact")
	check(await until(func() -> bool: return ship.rider(me().id) < 0, 2.0), "E, and we're out")
	await wait(0.3)
	var at := ship.global_transform.affine_inverse() * me().global_position
	check(me().swimming and me().under and CocoHull.out(at + Vector3.UP * 0.75) > 1.0 and not world.is_rock(me().global_position), "swimming under the ship (%v)" % at)
	face(ship.global_position + Vector3.DOWN * 1.5)
	await wait(0.15)
	check(me().hands.prompt == "E  Swim into Coconut", "it offers to let us in (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.4)
	check(ship.rider(me().id) >= 0 and me().deck.up and not CocoWalk.on_top(me().deck.at) and not me().under and not me().swimming, "E, and we stand by the pool, dry (%v)" % me().deck.at)
	# The other way: walk in, and come up through the hole.
	await _feet(Vector3(0.0, FLOOR, 1.15))
	me().yaw = ship.rotation.y + PI
	press("forward")
	var out := await until(func() -> bool: return ship.rider(me().id) < 0, 3.0)
	press("forward", false)
	check(out, "walking into the pool does it too")
	me().teleport(ship.global_transform * Vector3(0, -4.4, 2.35))
	await wait(0.1)
	press("up")
	var back := await until(func() -> bool: return ship.rider(me().id) >= 0, 5.0)
	press("up", false)
	await wait(0.2)
	check(back and me().deck.up, "and swimming up into it brings us in (%v)" % (ship.global_transform.affine_inverse() * me().global_position))


func _too_fast() -> void:
	await _at_depth(12.0)
	await _feet(Vector3(0.0, FLOOR, 1.0))
	face(_point(Vector3(0, FLOOR - 0.1, 2.35)))
	var asked := ""
	for i in 40:
		ship.motion = ship.basis * Vector3(0, 0, -2.6)
		await get_tree().physics_frame
		asked = me().hands.prompt
	check(asked == "Too fast to hop out. Slow down first", "nobody hops out at full speed (%s)" % asked)
	ship.motion = ship.basis * Vector3(0, 0, -2.6)
	yard._request.rpc_id(1, ship.id, "leave", {"by": "pool"}, 0)
	await wait(0.1)
	check(ship.rider(me().id) >= 0, "the host says so too")
	ship.motion = Vector3.ZERO
	await wait(0.4)


## Up the ladder at sea: the sand, a rod, over the rope and back up. Then it dives.
func _on_top() -> void:
	yard._snap(ship, Vector3(16, 0, -84), 0.4)
	await wait(1.2)
	await _feet(Vector3(0.5, FLOOR, 0.3))
	check(await _look(Vector3(CocoHull.LADDER.x, 0.1, CocoHull.LADDER.y)) == "E  Climb up on top", "at the surface the hatch opens (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(CocoWalk.on_top(me().deck.at) and me().eye().y > 3.0, "up on the sand, over the waves")
	me().hold("rod")
	await wait(0.1)
	check(me().can_fish_aboard() and "LMB  Cast" in me().hands.keys, "you can fish from there (%s)" % me().hands.keys)
	check(await _look(Vector3(-0.5, DECK, 0.7)) == "E  Sit in the sand", "and sit down (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(me().sitting and me().deck.resting and me()._critter.sitting and me().can_fish_aboard(), "sat in the sand")
	await tap("interact")
	await wait(0.2)
	check(not me().sitting and CocoWalk.on_top(me().deck.at), "and up again")
	# A line cast right at our feet rolls off the husk, and a fish can be landed from any side.
	for turn: float in [0.0, 1.4, PI, 4.4]:
		await _feet(Vector3(0.0, DECK, 0.3))
		me().yaw = ship.rotation.y + turn
		me().pitch = -0.9
		await tap("reel")
		await until(func() -> bool: return me().angler.state != Angler.State.FLY and me().angler.state != Angler.State.CHARGE, 4.0)
		var float_at := ship.global_transform.affine_inverse() * me().bobber
		check(me().angler.state == Angler.State.WAIT and CocoHull.out(float_at) > 1.0, "the float lies beside the ship (%v)" % float_at)
		me().angler._cast_dir = Basis(Vector3.UP, me().yaw) * Vector3.FORWARD
		var up_at := me().angler.surfacing_point()
		check(CocoHull.gap(ship, up_at) > 0.4 and up_at.distance_to(CocoHull.reach_from(me(), up_at)) < 2.6 and world.shoal._can_net(me(), up_at, 3.2), "and a fish comes up within reach (%.1f m)" % up_at.distance_to(CocoHull.reach_from(me(), up_at)))
		me().angler.cancel()
	me().pitch = 0.0
	# The rope stops a walk, a hop goes over it.
	await _feet(Vector3(-0.9, DECK, 0.4))
	me().yaw = ship.rotation.y + PI / 2
	press("forward")
	await wait(1.0)
	check(me().deck.up and me().deck.at.x > -CocoHull.SAND.x, "the rope stops us (%v)" % me().deck.at)
	press("sprint")
	await tap("up")
	var over := await until(func() -> bool: return ship.rider(me().id) < 0, 2.0)
	press("forward", false)
	press("sprint", false)
	check(over, "a hop goes over it")
	check(await until(func() -> bool: return me().swimming, 4.0), "splash")
	press("up")
	await wait(2.0)
	press("up", false)
	var at := ship.global_transform.affine_inverse() * me().global_position
	check(CocoHull.out(at + Vector3.UP * 0.8) > 1.0, "beside the husk, not in it (%v)" % at)
	face(ship.global_position + Vector3.UP * 0.7)
	await wait(0.15)
	check(me().hands.prompt == "E  Climb up on Coconut", "E climbs back up (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.4)
	check(ship.rider(me().id) >= 0 and CocoWalk.on_top(me().deck.at), "on the sand again (%v)" % me().deck.at)
	# Somebody at the wheel goes down.
	said.clear()
	var wet := false
	yard.set_physics_process(false)
	for i in 100:
		ship.global_position.y -= 1.2 / 60.0
		await get_tree().physics_frame
		wet = wet or me().under or world.base.is_wet(me().global_position + Vector3.UP * 0.1) or ship.rider(me().id) < 0
	yard.set_physics_process(true)
	check(not wet and not CocoWalk.on_top(me().deck.at) and me().deck.up, "when it dives we're inside before the water comes (%s)" % (said[-1] if said else ""))
	check(said.any(func(w: String) -> bool: return w.begins_with("Going down")), "and told why")


## Down on its feet on the sand, and out by the pool from there.
func _on_the_floor() -> void:
	await _feet(Vector3(0.3, FLOOR, -1.6))
	yard._snap(ship, Vector3(17, -2.0, -57), 0.9)
	await wait(0.3)
	face(_point(CocoModel.SEATS[0] + Vector3.UP * 0.4))
	await wait(0.12)
	await tap("interact")
	await wait(0.3)
	check(ship.crew[0] == me().id and not me().deck.up, "at the wheel over the sand")
	press("down")
	var fastest := 0.0
	var landed := false
	for i in 900:
		await get_tree().physics_frame
		if CocoDrive.clearance(ship) < 0.35:
			fastest = maxf(fastest, -ship.motion.y)
		if CocoDrive.clearance(ship) < 0.12 and ship.motion.length() < 0.25:
			landed = true
			break
	press("down", false)
	await wait(1.5)
	check(landed and fastest < 1.0, "holding Ctrl sets it down softly (%.2f m over the sand, last at %.2f m/s)" % [CocoDrive.clearance(ship), fastest])
	var soles := 0.0
	for foot: MeshInstance3D in ship._model.feet:
		var sole := foot.global_position
		soles = maxf(soles, absf(sole.y - world.ground_at(sole + Vector3.UP * 0.6)))
	check(soles < 0.22, "all three feet reach the ground (%.2f m off at most)" % soles)
	check(ship._body.rotation.length() < 0.2, "and it hardly leans")
	await tap("interact")
	await wait(0.2)
	await _feet(Vector3(0.0, FLOOR, 1.0))
	check(await _look(Vector3(0, FLOOR - 0.1, 2.35)) == "E  Dive out", "parked on the sea floor there's a way out too (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return ship.rider(me().id) < 0, 2.0), "between its feet")
	await wait(0.4)
	var at := ship.global_transform.affine_inverse() * me().global_position
	check(me().swimming and CocoHull.out(at + Vector3.UP * 0.75) > 1.0 and not world.is_rock(me().global_position + Vector3.UP * 0.2), "swimming behind it (%v)" % at)
	face(ship.global_transform * Vector3(0, -1.2, 2.4))
	await wait(0.2)
	check(me().hands.prompt == "E  Swim into Coconut", "and back in from there (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.4)
	check(ship.rider(me().id) >= 0 and me().deck.up, "home")
	# Nothing but rock below: it says so.
	var kept := ship.global_position
	ship.global_position.y -= 4.0
	check(CocoHull.why_in(ship) == "No room below. Rise a little first", "stuck in the ground nobody gets out (%s)" % CocoHull.why_in(ship))
	ship.global_position = kept


## A diver can't swim through the husk from any side.
func _husk() -> void:
	await _at_depth(10.0)
	yard._clear_seat(ship, me().id)
	await wait(0.1)
	var through := 0
	for from: Vector3 in [Vector3(0, 0, -8), Vector3(6, 0.4, 0), Vector3(-6, -0.5, 1.5), Vector3(0.5, 6, 0.3), Vector3(1.0, -5.5, -1.5), Vector3(3.5, 2.5, -3.5)]:
		me().teleport(ship.global_transform * from)
		me().oxygen = Save.tank_seconds()
		await wait(0.1)
		press("forward")
		for i in 110:
			face(ship.global_position)
			await get_tree().physics_frame
			if ship.rider(me().id) >= 0:
				break
			if CocoHull.out(ship.global_transform.affine_inverse() * (me().global_position + Vector3.UP * 0.8)) < 0.93:
				through += 1
		press("forward", false)
	check(through == 0 and ship.rider(me().id) < 0, "the husk keeps a diver out from every side (%d)" % through)
	# It comes over somebody: they're pushed aside.
	me().teleport(ship.global_transform * Vector3(0.6, -0.8, -6.0))
	for i in 150:
		ship.global_position += ship.basis * Vector3(0, 0, -2.6) / 60.0
		await get_tree().physics_frame
	var at := ship.global_transform.affine_inverse() * (me().global_position + Vector3.UP * 0.8)
	check(CocoHull.out(at) > 0.97 and ship.rider(me().id) < 0, "and pushes one aside when it swims by (%v)" % at)


## As deep as its shells let it, with fittings in and out.
func _deep() -> void:
	check(ship.depth_limit() == 80.0, "safe to 80 m as built")
	ship.put_fit("shell", true)
	check(ship.depth_limit() == 130.0, "130 m with a thicker shell")
	ship.put_fit("hearth", true)
	check(ship.depth_limit() == 200.0, "and 200 m lined with warm stones")
	check(SubFittings.why_not(ship, "drill") == "That doesn't fit this ship" and SubFittings.why_not(ship, "arm") == "That doesn't fit this ship" and SubFittings.why_not(ship, "bowl") == "That doesn't fit this ship" and SubFittings.why_not(ship, "jar") == "That doesn't fit this ship", "claw, drill, bowl and jar are for the small ones")
	for id: String in SubFittings.ORDER:
		if SubFittings.suits(ship, id):
			ship.put_fit(id, true)
	ship.look_finished()
	await wait(0.3)
	check(ship.fitted.size() == 8 and ship.fitted.size() <= SubFittings.sockets(ship), "all eight others fit together")
	# None of them hangs in the glass or in the room.
	var bad := PackedStringArray()
	for id: String in ship.fitted:
		var place := SubFittingModels.mount(ship.kind, id)
		if not place.has("at"):
			continue
		if CocoHull.out(place.at) < 1.0:
			bad.append(id)
		for w: Array in CocoHull.WINDOWS:
			var off: Vector3 = place.at - w[0]
			if (off - w[1] * off.dot(w[1])).length() < float(w[2]) + 0.12 and off.dot(w[1]) > -0.4:
				bad.append(id + " before a window")
	check(bad.is_empty(), "every fitting sits outside, beside the windows (%s)" % ", ".join(bad))
	for id: String in ship.fitted.duplicate():
		ship.put_fit(id, false)
	ship.look_finished()


## The bell brings it back, or one key from close by.
func _home_again() -> void:
	me().teleport(ShipDock.control_at(dock) + ShipDock.turn(dock) * Vector3(0, -0.6, -1.0))
	await wait(0.3)
	yard.order(dock.id, "bell")
	await wait(0.4)
	check(ship.berth == Ship.Berth.HELD and ship.global_position.distance_to(ShipDock.held_at(dock)) < 0.2, "the bell calls it home")
	check(ship.cabin.rooms.size() == 5, "with everything still inside (%d)" % ship.cabin.rooms.size())
	yard.order(ship.id, "board", {"by": "helm"})
	await wait(0.4)
	check(ship.crew[0] == me().id, "at the wheel again")
	yard._release(ship)
	yard._snap(ship, ShipDock.released_at(dock) + ShipDock.turn(dock) * Vector3(0.6, 0, 8.5), yard._yaw_of(dock) + 0.2)
	await wait(0.6)
	check(me().hands.prompt == "E  Dock", "close by it offers to dock (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 40.0), "and turns and backs in by itself (%v)" % ShipDock.seen_from(dock, ship.global_position))
	await tap("interact")
	await wait(0.4)
	check(ship.rider(me().id) < 0 and not me().swimming and ShipDock.seen_from(dock, me().global_position).y > -0.2, "E steps out onto the boards (%v)" % ShipDock.seen_from(dock, me().global_position))
	# Something in the way: it stays where it is.
	yard._release(ship)
	yard._snap(ship, Vector3(16, -6, -84), 0.4)
	var rock := StaticBody3D.new()
	var ball := CollisionShape3D.new()
	ball.shape = SphereShape3D.new()
	rock.add_child(ball)
	rock.position = ShipDock.held_at(dock) + Vector3.UP * 0.3
	world.add_child(rock)
	await wait(0.2)
	said.clear()
	yard.order(dock.id, "bell")
	await wait(0.3)
	check(ship.berth == Ship.Berth.FREE and said.has("Something is in the way at the dock"), "with something in its place it stays away (%s)" % (said[-1] if said else ""))
	rock.queue_free()
	await wait(0.3)
	yard.order(dock.id, "bell")
	await wait(0.3)
	await More.new(self).called_home()


func _save_and_load() -> void:
	ship.title = "Coco"
	_room("bed").data["who"] = Net.name_of(me().id)
	ship.cabin.refresh()
	yard._empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	yard._snap(ship, Vector3(16, -14, -84), 0.7)
	var rows := ship.cabin.save()
	world.save_world()
	world.load_world()
	await wait(0.4)
	ship = null
	for s: Ship in yard.ships.values():
		if s.kind == Ship.COCONUT:
			ship = s
	check(ship != null and ship.title == "Coco" and ship.cabin.save() == rows, "it comes back from the save with its name and everything inside")
	if ship == null:
		return
	check(ship.berth == Ship.Berth.FREE and absf(ship.global_position.y + 14.0) < 0.3 and absf(ship.rotation.y - 0.7) < 0.01, "where it was parked, 14 m down (%v)" % ship.global_position)
	check(CocoHull.afloat.size() == 1 and CocoHull.dry(ship.global_transform * Vector3(0, 0, 0)), "and dry inside")
	check(_room("chest").data.get("items", {}).get("wood", 0) == 5, "the chest kept its logs")
	dock = yard.dock_piece(ship.home)


## Black out on land, wake up beside the bed, 14 m under water. Then sleep.
func _wake_aboard() -> void:
	me().teleport(Vector3(2, 2.0, -34))
	await wait(0.3)
	world._on_black_out("test")
	check(await until(func() -> bool: return ship.rider(me().id) >= 0 and me().deck.up, 5.0), "blacked out, and woke up in the Coconut")
	await wait(0.3)
	var bed := _room("bed")
	check(me().deck.at.distance_to(bed.pos) < 1.7 and not me().under and CocoHull.out_in(me().deck.at + Vector3.UP * 0.1) < 1.0, "beside the bed and dry (%v)" % me().deck.at)
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 0.8)
	await _feet(Vector3(-0.3, FLOOR, 0.3))
	await _look(bed.pos + Vector3.UP * 0.4)
	check(me().hands.prompt.begins_with("E  Sleep"), "at night the bed is for sleeping (%s)" % me().hands.prompt.replace("\n", ", "))
	await tap("interact")
	await wait(0.2)
	check(me().asleep or not Clock.is_night(), "asleep on the sea floor")
	check(await until(func() -> bool: return not me().asleep, 12.0) and ship.rider(me().id) >= 0 and me().deck.up, "and up again in the morning, still aboard")


# ------------------------------------------------------------------ host and guest

func _mark(stage: String) -> void:
	FileAccess.open(sync.path_join(stage), FileAccess.WRITE).store_string(stage)


func _seen(stage: String) -> bool:
	return FileAccess.file_exists(sync.path_join(stage))


func _friend() -> Player:
	for p: Player in world.players.values():
		if p != me():
			return p
	return null


func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT)}) == "", "host opens the world")
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("free_ideas", true)
	world.lurker.set_physics_process(false)
	await wait(0.4)
	if not await _dock_and_ship(true):
		_mark("ready")
		return
	yard._empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	yard._snap(ship, Vector3(16, 0, -84), 0.4)
	yard._publish(ship)
	me().teleport(ship.global_transform * Vector3(0, -4.2, 2.35))
	await wait(0.3)
	CocoHands.board(me(), ship)
	await wait(0.4)
	check(ship.rider(me().id) > 0 and me().deck.up, "the host is aboard, on their feet")
	me().take_bench(ship, 0)
	await wait(0.4)
	check(ship.crew[0] == me().id and not me().deck.up, "and at the wheel")
	_mark("ready")
	check(await until(func() -> bool: return _seen("guest_top"), 40.0), "the guest climbed on top")
	var guest := _friend()
	check(guest != null and await until(func() -> bool: return guest.deck.up and CocoWalk.on_top(guest.deck.at), 3.0), "the host sees them on the sand")
	# Down with somebody up there: the ship waits, and they come in.
	press("down")
	var wet := false
	var came := false
	for i in 600:
		await get_tree().physics_frame
		var top := guest.deck.up and CocoWalk.on_top(guest.deck.at)
		if top and ship.waterline(ship.global_position) - ship.global_position.y > 1.6:
			wet = true
		if not top and -ship.global_position.y > 8.0:
			came = true
			break
	press("down", false)
	check(came and not wet and ship.rider(guest.id) >= 0, "it dives only after the guest came inside (%.1f m)" % -ship.global_position.y)
	await wait(1.0)
	_mark("host_down")
	# Steering in a round while the guest walks about.
	press("forward")
	press("left")
	var held := true
	var farthest := 0.0
	var stop := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < stop:
		await get_tree().physics_frame
		held = held and guest.deck.up and CocoHull.out_in(guest.deck.at + Vector3.UP * 0.05) < 1.0
		farthest = maxf(farthest, guest.net_position.distance_to(ship.global_position))
	press("forward", false)
	press("left", false)
	check(held and farthest < 4.4, "on the host the guest stays inside while it swims in a round (%.1f m)" % farthest)
	_mark("host_round")
	check(await until(func() -> bool: return _seen("guest_built"), 40.0), "the guest put furniture in")
	check(_count("chest") == 1 and _count("bed") == 1 and ship.cabin.rooms.size() == 2, "the host sees a chest and a bed and nothing that was refused (%d)" % ship.cabin.rooms.size())
	check(await until(func() -> bool: return _seen("guest_out"), 30.0) and ship.rider(guest.id) < 0, "the guest went out by the pool")
	check(guest.swimming, "and swims")
	# The one at the wheel leaves: it stays where it is.
	_mark("host_leaves")
	me().take_bench(ship, 0)
	yard.order(ship.id, "detach")
	me().teleport(Vector3(0, 2.0, -40))
	var was := ship.global_position
	await wait(1.5)
	check(ship.crew[0] == 0 and ship.global_position.distance_to(was) < 1.2, "with nobody at the wheel it stays where it is (%.2f m)" % ship.global_position.distance_to(was))
	check(await until(func() -> bool: return _seen("guest_back"), 20.0) and ship.rider(guest.id) >= 0, "the guest is aboard again, on their own")
	await More.new(self).host(guest)
	check(await until(func() -> bool: return _seen("guest_helm"), 20.0) and ship.crew[0] == guest.id, "and took the wheel")
	_mark("host_done")
	await until(func() -> bool: return _seen("guest_done"), 20.0)
	check(await until(func() -> bool: return ship.crew[0] == 0 and not ship.occupied(), 8.0), "the guest left the game at the wheel: the seat is free")
	await wait(1.5)                    # it still glides a little
	was = ship.global_position
	await wait(1.0)
	check(ship.global_position.distance_to(was) < 0.6, "and the ship waits")


func _guest() -> void:
	Save.player_name = "Moss"
	if not await until(func() -> bool: return _seen("ready"), 60.0):
		check(false, "the host got ready")
		return
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest joins")
	if not await until(func() -> bool: return Net.active and me() != null and yard.ships.size() == 1, 15.0):
		check(false, "the guest receives the Coconut")
		return
	ship = yard.ships.values()[0]
	me().angler.message.connect(func(words: String) -> void: said.append(words))
	check(ship.kind == Ship.COCONUT and ship.cabin != null and CocoHull.afloat.size() == 1, "the guest sees the Coconut out at sea")
	# From far away nobody gets in.
	me().teleport(Vector3(0, 2.0, -40))
	await wait(0.4)
	yard.order(ship.id, "board", {"by": "pool"})
	await wait(0.6)
	check(ship.rider(me().id) < 0, "not from the pier (%s)" % (said[-1] if said else ""))
	me().teleport(ship.global_transform * Vector3(-4.0, -0.9, 0.6))
	await wait(0.6)
	face(ship.global_position + Vector3.UP * 0.6)
	await wait(0.2)
	check(me().hands.prompt == "E  Climb up on Coconut", "swimming beside it (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return ship.rider(me().id) > 0 and me().deck.up and CocoWalk.on_top(me().deck.at), 3.0), "the guest climbs up on the sand, and doesn't take the wheel")
	await wait(0.4)
	_mark("guest_top")
	check(await until(func() -> bool: return _seen("host_down"), 40.0), "the host dived")
	check(me().deck.up and not CocoWalk.on_top(me().deck.at) and not me().under and not me().swimming and ship.rider(me().id) > 0, "the guest came in dry (%v, %.1f m)" % [me().deck.at, -ship.global_position.y])
	# Round the room while the ship goes round.
	var dry := true
	var inside := true
	var n := 0
	while not _seen("host_round") and n < 900:
		if n % 40 == 0:
			for way: String in ["left", "back", "right", "forward"]:
				press(way, way == ["left", "forward", "right", "back"][(n / 40) % 4])
		n += 1
		await get_tree().physics_frame
		if ship.rider(me().id) < 0:
			break
		dry = dry and not me().under and not world.base.is_wet(me().camera.global_position)
		inside = inside and CocoHull.out_in(me().deck.at + Vector3.UP * 0.05) < 1.0
	let_go()
	check(dry and inside and me().deck.up, "walking about while it swims in a round, dry and inside (%v)" % me().deck.at)
	# Furniture, and tricks with it.
	Save.pack = {"plank": 40, "copper": 6, "fibre": 20, "wood": 6}
	await _feet(Vector3(0.0, FLOOR, 0.0))
	var why := await _build_at("chest", Vector3(-1.2, FLOOR, 0.0), Vector3(0.2, FLOOR, 0.3))
	await until(func() -> bool: return _count("chest") == 1, 2.0)
	check(_count("chest") == 1, "the guest puts a chest in (%s)" % why)
	var pack := Save.pack.duplicate()
	for trick: Array in [
			[{"kind": "stool", "pos": Vector3(2.6, FLOOR, 0.0), "yaw": 0.0}, "outside the wall"],
			[{"kind": "stool", "pos": Vector3(0.0, FLOOR, 2.35), "yaw": 0.0}, "in the pool"],
			[{"kind": "stool", "pos": Vector3(0.0, DECK, 0.0), "yaw": 0.0}, "up on the sand"],
			[{"kind": "stool", "pos": Vector3(NAN, FLOOR, 0.0), "yaw": 0.0}, "nowhere"],
			[{"kind": "wall", "slot": Vector3i(1, 1, 3), "pos": Vector3.ZERO, "yaw": 0.0}, "a wall"],
			[{"kind": "campfire", "pos": Vector3(0.6, FLOOR, 0.0), "yaw": 0.0}, "a fire"]]:
		yard.buy(ship.id, "room", Base.price(trick[0].kind, 0), trick[0])
		await wait(0.35)
	yard._request.rpc_id(1, ship.id, "room", {"kind": "stool", "pos": Vector3(0.8, FLOOR, 0.0), "yaw": 0.0, "paid": {}, "from": {}}, 99)
	await wait(0.4)
	check(ship.cabin.rooms.size() == 1 and Save.pack == pack, "outside the wall, in the pool, on the sand, for nothing: all refused and paid back (%d, %s)" % [ship.cabin.rooms.size(), Save.pack])
	yard.buy(ship.id, "room", Base.price("bed", 0), {"kind": "bed", "slot": Vector3i(-1, -1, 0), "pos": Vector3(1.46, FLOOR, -0.52), "yaw": 0.0})
	check(await until(func() -> bool: return _count("bed") == 1, 2.0), "a bed goes in (%s)" % (said[-1] if said else ""))
	_mark("guest_built")
	await wait(0.3)
	# Out by the pool, and a try to leave the hull another way.
	me().hold("rod")
	await _feet(Vector3(0.0, FLOOR, 1.0))
	check(await _look(Vector3(0, FLOOR - 0.1, 2.35)) == "E  Dive out", "the guest looks into the pool (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return ship.rider(me().id) < 0 and me().swimming, 3.0), "and dives out")
	await wait(0.5)
	var at := ship.global_transform.affine_inverse() * me().global_position
	check(CocoHull.out(at + Vector3.UP * 0.75) > 1.0, "outside the husk (%v)" % at)
	_mark("guest_out")
	await until(func() -> bool: return _seen("host_leaves"), 20.0)
	await wait(1.2)
	me().oxygen = Save.tank_seconds()
	me().teleport(ship.global_transform * Vector3(0, -4.0, 2.35))
	await wait(0.4)
	press("up")
	var back := await until(func() -> bool: return ship.rider(me().id) >= 0, 5.0)
	press("up", false)
	await wait(0.4)
	check(back and me().deck.up and not me().under, "up through the pool, and dry")
	_mark("guest_back")
	await More.new(self).guest()
	await _feet(Vector3(0.35, FLOOR, -1.6))
	check(await _look(CocoModel.SEATS[0] + Vector3.UP * 0.4) == "E  Steer", "the wheel is free (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return ship.crew[0] == me().id and not me().deck.up, 3.0), "the guest steers")
	press("forward")
	await wait(2.5)
	press("forward", false)
	check(ship.motion.length() > 0.8, "and it goes (%.1f m/s)" % ship.motion.length())
	_mark("guest_helm")
	await until(func() -> bool: return _seen("host_done"), 20.0)
	_mark("guest_done")
	Net.leave()
