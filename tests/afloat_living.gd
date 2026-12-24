extends RefCounted
## The parts of tools/test.sh afloat about what moves and hangs aboard, on the Willow and in the
## Coconut, and about guests who find their way built over. `t` is tests/afloat.gd.

const Fixture := preload("res://tests/afloat_fixture.gd")
const CafeFixture := preload("res://tests/cafe_fixture.gd")
const PARTS := ["moving", "strings", "nut", "walls_", "detour", "sea_door"]
const NUT := Vector3(16, -7.0, -84)

var t: Bot


func _init(on: Bot) -> void:
	t = on


func run(part: String) -> void:
	await call("_" + part)


## The ways the corners of a ship's moving mesh move: mode -> how many corners.
func _modes(ship: Ship) -> Dictionary:
	var out := {}
	var mesh: Mesh = ship.cabin._moving.mesh
	if mesh == null:
		return out
	var four: PackedFloat32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	for i in range(3, four.size(), 4):
		var mode := int(four[i])
		out[mode] = int(out.get(mode, 0)) + 1
	return out


func _coconut() -> Ship:
	t.cafe.reset()
	t.yard.reset()
	t.base.reset()
	var ship: Ship = t.yard._new_ship(t.yard._next_id, NUT, 0.5, Ship.COCONUT)
	ship.berth = Ship.Berth.FREE
	ship.diving = true
	t.yard._snap(ship, NUT, 0.5)
	ship.look_finished()
	t.ship = ship
	t.me().teleport(NUT)
	t.yard.riders[t.me().id] = ship
	ship.crew[1] = t.me().id
	t.me().deck.stand(Vector3(0.0, CocoHull.FLOOR, -0.4), ship)
	await t.wait(0.6)
	return ship


func _keep() -> void:
	t.let_go()
	t.me().hold("rod")
	Save.pack.clear()
	Save.tools = ["rod", "hammer"]


func _hammer(kind: String) -> void:
	Save.give({"hammer": 1})
	t.me().hands.builder.choose(kind)
	await t.wait(0.2)


func _at(ship: Ship, local: Vector3) -> Vector3:
	return ship._body.global_transform * local


# ------------------------------------------------------------------ what moves

func _moving() -> void:
	var y := Fixture.Y
	await t._willow(t.BAY, 2.5, [])
	var ship: Ship = t.ship
	var nodes := ship.cabin._root.get_child_count()
	t.check(ship.cabin._moving.mesh == null and ship.cabin._steam.mesh == null and ship.cabin._bulbs.mesh == null, "an empty deck draws nothing extra")
	Fixture.furnish(ship, [["tall_clock", Vector3(-1.40, y, 2.10), PI / 2], ["porch_swing", Vector3(0.60, y, 2.05), PI], ["lamp", Vector3(1.45, y, -2.20), 0.0], ["record_player", Vector3(1.30, y, 0.95), -PI / 2],
		["tea_corner", Vector3(-1.25, y, 0.95), PI / 2], ["bird_house", Vector3(1.40, y, -0.10), -PI / 2], ["wind_chime", Vector3(-1.35, y, -0.15), PI / 2], ["deck_lanterns", Vector3(1.35, y, -1.20), -PI / 2], ["winter_tree", Vector3(-1.2, y, -1.9), 0.0]])
	var record: Cabin.Room = null
	var tea: Cabin.Room = null
	for room: Cabin.Room in ship.cabin.rooms.values():
		record = room if room.kind == "record_player" else record
		tea = room if room.kind == "tea_corner" else tea
	var modes := _modes(ship)
	var M := CabinMoves.Mode
	t.check(modes.has(M.HOUR) and modes.has(M.MINUTE) and modes.has(M.PENDULUM), "the tall clock goes")
	t.check(modes.has(M.SWING) and modes.has(M.HANG) and modes.has(M.BIRD) and modes.has(M.LANTERN) and modes.has(M.FIRE), "the swing, the lamps, the chime, the bird and the flame under the kettle move (%s)" % [modes.keys()])
	t.check(not modes.has(M.DISC) and ship.cabin._steam.mesh == null, "the record rests and the kettle is cold")
	t.check(ship.cabin._bulbs.mesh != null, "the bulbs on the tree have a mesh of their own")
	record.data = {"tune": 1, "since": Clock.now}
	tea.data = {"cups": 3, "leaf": "daisy"}
	ship.cabin.refresh()
	t.check(_modes(ship).has(M.DISC) and ship.cabin._steam.mesh != null, "with a record on it turns, with tea in it steams")
	await t.wait(0.1)
	t.check(ship.cabin._root.get_child_count() - nodes <= Cabin.MOST_LIGHTS, "and all that without a node for any of them (%d more, for light)" % (ship.cabin._root.get_child_count() - nodes))
	# Everything that has a hinge ashore has one here: nothing is left out and nothing is drawn twice.
	for kind: String in CabinMoves.SWAYS:
		var room := Cabin.Room.new()
		room.kind = kind
		var parts := CabinMoves.Parts.new()
		var still := CabinMoves.draw(room, Transform3D.IDENTITY, 1.0, parts, Cabin.Merge.new(), CabinMoves.Parts.new())
		t.check(still != null and not parts.verts.is_empty(), "%s: a frame that stands and a seat that sways" % kind)
	# Somebody in a seat that sways goes along with it.
	var seat: Cabin.Room = ship.cabin.rooms.values().filter(func(r: Cabin.Room) -> bool: return r.kind == "porch_swing")[0]
	WillowHands.sit(t.me(), ship, seat)
	var low := INF
	var high := -INF
	for i in 200:
		await t.get_tree().physics_frame
		var at := CabinMoves.sway(ship, t.me().deck.at)
		low = minf(low, at.z)
		high = maxf(high, at.z)
	t.check(high - low > 0.03 and high - low < 0.7, "whoever sits in the swing swings (%.2f m)" % (high - low))
	WillowHands.stand(t.me(), ship)
	t.check(CabinMoves.sway(ship, Vector3(0, y, 0)) == Vector3.ZERO, "and stands still beside it")
	# Two that need glass and light of their own.
	var nut := await _coconut()
	var globe := nut.cabin.add(NightGlobe.KIND, t.OPEN, Vector3(1.3, CocoHull.FLOOR, 0.0), 0.0)
	var wish := nut.cabin.add(DeepData.LAMP, t.OPEN, Vector3(-1.3, CocoHull.FLOOR, 0.0), 0.0)
	for room: Cabin.Room in [globe, wish]:
		var p: Base.Piece = t.yard.things.piece(CocoThings.number(nut.id, room.id))
		t.check(p != null and p.node.get_child_count() >= 3, "the %s is alive on board" % Pieces.LIST[room.kind].name.to_lower())


# ------------------------------------------------------------------ fairy lights on the Willow

func _strings_on(ship: Ship) -> Array:
	return ship.cabin.rooms.values().filter(func(r: Cabin.Room) -> bool: return r.kind == FairyLights.KIND)


func _strings() -> void:
	_keep()
	await t._willow(t.BAY)
	var ship: Ship = t.ship
	Ideas.grant(Ideas.for_piece(FairyLights.KIND))
	Save.give({"rope": 3, "glass": 3, "copper": 3})
	await _hammer(FairyLights.KIND)
	await t._feet(Vector3(0.2, Fixture.Y, 0.6))
	t.me().pitch = -0.2
	await t._look(_at(ship, Vector3(6.0, 3.6, 0.5)))
	t.check(t.me().hands.prompt == ShipLights.NOWHERE, "the sky holds nothing (%s)" % t.me().hands.prompt)
	var hem := AfloatLooks.EDGE
	await t._look(_at(ship, Vector3(1.93, hem, 0.6)))
	t.check(t.me().hands.prompt == "LMB  Hang one end here", "the edge of the awning does (%s)" % t.me().hands.prompt)
	await t.tap("reel")
	t.check(not FairyLights.from.is_empty(), "one end hangs")
	await t.tap("turn")
	await t._look(_at(ship, Vector3(-1.93, hem, -0.4)))
	t.check(t.me().hands.prompt == "LMB  Hang the other end here" and t.world.together.gifts._string.visible, "the other end, and the string to see (%s)" % t.me().hands.prompt)
	await t.tap("reel")
	await t.wait(0.4)
	var list := _strings_on(ship)
	t.check(list.size() == 1 and Save.count("rope") == 2 and list[0].data.shape == FairyLights.shape and FairyLights.from.is_empty(), "it hangs and is paid for (%s)" % [t.said])
	if list.is_empty():
		return
	var room: Cabin.Room = list[0]
	t.check(ship.cabin._bulbs.mesh != null and not ship.cabin._things.any(func(thing: Array) -> bool: return thing[0] == Vector2(room.pos.x, room.pos.z)), "its bulbs glow and nobody bumps into it")
	t.check(t.cafe.site(t.sign_).places.size() == 5, "the restaurant doesn't mind")
	t.me().hold("rod")
	await t.wait(0.2)
	var way := ShipLights.path(false, room.pos, FairyLights.reach(room.data))
	await t._look(_at(ship, way[way.size() / 2] + Vector3.DOWN * 0.04))
	t.check(t.me().hands.prompt == "E  Put them out", "looking at it (%s)" % t.me().hands.prompt)
	await t.tap("interact")
	await t.wait(0.3)
	t.check(room.data.on == false and ship.cabin._bulbs.mesh == null, "E puts them out")
	# Kept with the ship, by a copy of the game that knows them and one that doesn't.
	var rows := ship.cabin.save()
	ship.cabin.load_rows([])
	ship.cabin.load_rows(rows)
	t.check(_strings_on(ship).size() == 1 and _strings_on(ship)[0].data == room.data and ship.cabin.strangers.is_empty(), "it's saved with the ship")
	# X takes it away.
	await _hammer(FairyLights.KIND)
	await t._look(_at(ship, way[way.size() / 2] + Vector3.DOWN * 0.04))
	await t.tap("take_down")
	await t.wait(0.4)
	t.check(_strings_on(ship).is_empty() and Save.count("rope") == 3, "X takes it away and gives everything back")
	# From the bow lantern to a pole. Then the sign goes, and the awning with it.
	await t._feet(Vector3(0.0, Fixture.Y, -1.7))
	await t._look(_at(ship, Vector3(0, 1.75, -3.64)))
	await t.tap("reel")
	t.check(not FairyLights.from.is_empty(), "the bow lantern holds one end (%s)" % t.me().hands.prompt)
	await t._look(_at(ship, Vector3(1.87, hem - 0.25, Cabin.FRONT + 0.02)))
	await t.tap("reel")
	await t.wait(0.4)
	t.check(_strings_on(ship).size() == 1, "and a pole the other (%s)" % [t.me().hands.prompt])
	t.said.clear()
	t.yard.order(ship.id, "unroom", {"piece": ship.cabin.sign_id})
	await t.wait(0.5)
	t.check(_strings_on(ship).is_empty() and Save.count("rope") == 3 and Save.count("glass") == 3, "without the awning it comes down into the same pack (%s)" % [t.said])
	# What the host turns down. Whoever paid gets it back.
	var lamp := WillowModel.LAMP
	for odd: Array in [[Vector3(0, 9, 0), Vector3(2, 0, 0), "in the air"], [lamp, Vector3(NAN, 0, 0), "nowhere"], [lamp, Vector3(0.1, 0, 0), "far too short"], [lamp, Vector3(0, 0, 60), "far too long"], [Vector3.INF, Vector3.ONE, "from nowhere"]]:
		t.yard.buy(ship.id, "room", Base.price(FairyLights.KIND, 0), {"kind": FairyLights.KIND, "pos": odd[0], "to": odd[1], "shape": 0})
		await t.wait(0.3)
		t.check(_strings_on(ship).is_empty() and Save.count("rope") == 3, "a string %s doesn't hang, and nothing is lost" % odd[2])
	t.yard.buy(ship.id, "room", {}, {"kind": FairyLights.KIND, "pos": lamp, "to": WillowModel.FLAG + Vector3.UP - lamp, "shape": 0})
	await t.wait(0.3)
	t.check(_strings_on(ship).is_empty(), "nor does one that isn't paid for")
	_keep()


# ------------------------------------------------------------------ and in the Coconut

func _nut() -> void:
	_keep()
	var ship := await _coconut()
	Ideas.grant(Ideas.for_piece(FairyLights.KIND))
	Save.give({"rope": 4, "glass": 4, "copper": 4})
	await _hammer(FairyLights.KIND)
	var from := t.me().deck.at + Vector3.UP * Player.EYE
	var a := ShipWalls.on_hull(from, Vector3(-1.0, 0.24, -0.35).normalized())
	var b := ShipWalls.on_hull(from, Vector3(-0.85, 0.24, 0.80).normalized())
	await t._look(_at(ship, a))
	t.check(t.me().hands.prompt == "LMB  Hang one end here", "the round wall holds one end (%s)" % t.me().hands.prompt)
	await t.tap("reel")
	await t._look(_at(ship, b))
	await t.tap("reel")
	await t.wait(0.4)
	t.check(_strings_on(ship).size() == 1 and Save.count("rope") == 3, "and the other (%s)" % t.me().hands.prompt)
	if _strings_on(ship).is_empty():
		return
	var one: Cabin.Room = _strings_on(ship)[0]
	var way := ShipLights.path(true, one.pos, FairyLights.reach(one.data))
	var off := 0.0
	for p: Vector3 in way:
		off = maxf(off, absf(CocoHull.out_in(p) - 1.0))
	t.check(off < 0.06, "it follows the wall all the way (%.3f)" % off)
	# Straight across to the other side.
	a = ShipWalls.on_hull(from, Vector3(-1.0, 0.28, 0.15).normalized())
	b = ShipWalls.on_hull(from, Vector3(1.0, 0.28, 0.15).normalized())
	await t._look(_at(ship, a))
	await t.tap("reel")
	await t._look(_at(ship, b))
	await t.tap("reel")
	await t.wait(0.4)
	t.check(_strings_on(ship).size() == 2, "a second one (%s)" % t.me().hands.prompt)
	var over: Cabin.Room = _strings_on(ship)[-1]
	way = ShipLights.path(true, over.pos, FairyLights.reach(over.data))
	t.check(absf(way[way.size() / 2].x) < 0.4 and way[way.size() / 2].y < over.pos.y, "goes straight across the room and sags (%v)" % way[way.size() / 2])
	await t._look(_at(ship, Vector3(2.98, 0.27, 0.05)))
	t.check(t.me().hands.prompt == ShipLights.NOWHERE, "a window holds nothing (%s)" % t.me().hands.prompt)
	await t._look(_at(ship, Vector3(-0.8, CocoHull.FLOOR, 0.6)))
	t.check(t.me().hands.prompt == ShipLights.NOWHERE, "nor does the floor (%s)" % t.me().hands.prompt)
	t.check(ship.cabin._lights.size() == 2, "both give a little light")
	# On top it's sand, and no place for furniture.
	ship.diving = false
	t.yard._snap(ship, Vector3(NUT.x, 0.0, NUT.z), 0.5)
	await t.wait(0.2)
	t.me().deck.stand(Vector3(0.5, CocoHull.DECK, 0.8), ship)
	await t.wait(0.3)
	t.check(t.me().hands.prompt == "Furniture goes inside, down the hatch", "up on the sand nothing hangs")
	_keep()


# ------------------------------------------------------------------ on the walls

func _walls_() -> void:
	_keep()
	var ship := await _coconut()
	for kind: String in ShipWalls.KINDS:
		Ideas.grant(Ideas.for_piece(kind))
	Save.give({"plank": 9, "gear": 3, "glass": 3, "fibre": 12, "wood": 3})
	await _hammer(CosyCorner.CLOCK)
	var from := t.me().deck.at + Vector3.UP * Player.EYE
	await t._look(_at(ship, Vector3(-2.98, 0.27, 0.05)))
	t.check(t.me().hands.prompt.contains("window"), "not over a window (%s)" % t.me().hands.prompt)
	await t._look(_at(ship, Vector3(0, CocoHull.FLOOR, 1.0)))
	t.check(t.me().hands.prompt == "A little higher up" or t.me().hands.prompt == ShipWalls.WORDS, "not on the floor (%s)" % t.me().hands.prompt)
	var spot := ShipWalls.on_hull(from, Vector3(-1.0, 0.17, 0.42).normalized())
	await t._look(_at(ship, spot))
	await t.tap("reel")
	await t.wait(0.4)
	var clock: Array = ship.cabin.rooms.values().filter(func(r: Cabin.Room) -> bool: return r.kind == CosyCorner.CLOCK)
	t.check(clock.size() == 1 and Save.count("gear") == 2, "a fish clock hangs on the round wall (%s)" % t.me().hands.prompt)
	if clock.is_empty():
		return
	var modes := _modes(ship)
	t.check(modes.has(CabinMoves.Mode.FISH_HOUR) and modes.has(CabinMoves.Mode.MINUTE), "its fish and its bubble go round")
	var stands := ship.cabin.pose(clock[0])
	t.check(absf(CocoHull.out_in(stands * Vector3(0, 0.4, 0)) - 1.0) < 0.06 and stands.basis.z.dot(ShipWalls.inward(clock[0].pos)) > 0.99, "flat against the wall as it leans")
	t.me().hold("rod")
	await t.wait(0.2)
	await t._look(_at(ship, stands * Vector3(0, 0.4, 0.05)))
	t.check(t.me().hands.prompt == Cosy.clock_words(Clock.part()), "it tells the time (%s)" % t.me().hands.prompt)
	t.check(ship.cabin.why_not(CosyCorner.CLOCK, t.OPEN, clock[0].pos + Vector3(0, 0, 0.1), 0.0) != "", "two don't fit in one place")
	# On the Willow it needs a wall, and the wall then has to stay.
	await t._willow(t.BAY, 2.5, [], true)
	ship = t.ship
	await _hammer(CosyCorner.WREATH)
	var wall: Cabin.Room = ship.cabin.rooms.values().filter(func(r: Cabin.Room) -> bool: return r.kind in Cabin.EDGES and r.kind != "wall")[0]
	await t._feet(Vector3(0.0, Fixture.Y, 0.6))
	await t._look(_at(ship, Cabin.edge_mid(wall.slot) + Vector3.UP * 1.2))
	t.check(t.me().hands.prompt == ShipWalls.WORDS or t.me().hands.prompt.begins_with("E "), "a window is no place for a wreath (%s)" % t.me().hands.prompt)
	var free: Vector3i = Cabin.all_slots(false).filter(func(s: Vector3i) -> bool: return s.z == 2 and s.x == 0 and not ship.cabin.slots.has(s))[0] if not Cabin.all_slots(false).filter(func(s: Vector3i) -> bool: return s.z == 2 and s.x == 0 and not ship.cabin.slots.has(s)).is_empty() else Vector3i(0, 0, 2)
	wall = ship.cabin.add("wall", free, Vector3.ZERO, 0.0)
	await t._feet(Cabin.edge_mid(free) + Vector3(1.3, 0, 0))
	await t._look(_at(ship, Cabin.edge_mid(free) + Vector3(0.12, 1.3, 0)))
	t.check(t.me().hands.prompt.is_empty(), "a wall is (%s)" % t.me().hands.prompt)
	await t.tap("reel")
	await t.wait(0.4)
	var wreath: Array = ship.cabin.rooms.values().filter(func(r: Cabin.Room) -> bool: return r.kind == CosyCorner.WREATH)
	t.check(wreath.size() == 1, "the wreath hangs (%s)" % [t.said])
	if wreath.is_empty():
		return
	t.check(ship.cabin.why_keep(wall.id) == "Take the season wreath down first", "and the wall stays while it does (%s)" % ship.cabin.why_keep(wall.id))
	t.yard.order(ship.id, "unroom", {"piece": wreath[0].id})
	await t.wait(0.4)
	t.check(ship.cabin.why_keep(wall.id).is_empty() and Save.count("fibre") == 12, "taken down, the wall can go too")
	var rows := [[90, CosyCorner.CLOCK, t.OPEN, Vector3(NAN, 0, 0), 0.0, {}], [91, CosyCorner.CLOCK, t.OPEN, Vector3(0, 1.4, 0), 0.0, {}]]
	t.yard.buy(ship.id, "room", Base.price(CosyCorner.CLOCK, 0), {"kind": CosyCorner.CLOCK, "slot": t.OPEN, "pos": rows[1][3], "yaw": 0.0})
	await t.wait(0.4)
	t.check(not ship.cabin.rooms.values().any(func(r: Cabin.Room) -> bool: return r.kind == CosyCorner.CLOCK) and Save.count("gear") == 2, "the host hangs nothing in the air")
	_keep()


# ------------------------------------------------------------------ guests on their way

func _opens(id: int) -> void:
	var rec: Dictionary = t.cafe.places[id]
	rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}]
	rec.open = true
	rec.wait = 0.0


func _guest_on(phase: String, seconds: float) -> Dictionary:
	return await t._one(phase, seconds)


## Something is put right in front of somebody on their way.
func _detour() -> void:
	# Aboard, in front of whoever has just climbed on.
	await t._willow(t.BAY)
	var ship: Ship = t.ship
	await t._open(["crab_cakes"])
	var v := await _guest_on("walking", 40.0)
	if v.is_empty():
		t.check(false, "somebody climbs aboard")
		return
	t._rec().wait = 999.0
	await t.until(func() -> bool: return NeighbourPose.elapsed(v.plan) > float(v.plan.climbs[1]) + 0.05, 12.0)
	var ahead := CafeDetour._ahead(v.plan)
	var put := Vector3.INF
	for i in range(3, ahead.size()):
		if ship.cabin.why_not("stool", t.OPEN, Vector3(ahead[i].x, Fixture.Y, ahead[i].z), 0.0).is_empty() and ahead[i].distance_to(ahead[0]) > 0.75:
			put = Vector3(ahead[i].x, Fixture.Y, ahead[i].z)
			break
	if put.is_finite():
		var before: Dictionary = v.plan
		ship.cabin.add("stool", t.OPEN, put, 0.0)
		await t.until(func() -> bool: return not is_same(v.plan, before), 1.0)
		t.check(not is_same(v.plan, before) or not v.phase in ["walking", "seating"], "a stool put in front of a guest aboard: they plan again (%s)" % v.phase)
		var near := INF
		for i in 200:
			await t.wait(0.05)
			if NeighbourPose.read(v.plan).moving:
				near = minf(near, Vector2(put.x, put.z).distance_to(Vector2(t._deck_at(v).x, t._deck_at(v).z)))
		t.check(near > 0.2 and v.phase in ["choosing", "waiting", "seating", "reading"], "and walk round it to their table (%.2f m, %s)" % [near, v.phase])
	else:
		print("  no room on deck for the trick")
	# Ashore, in the restaurant beside the pier.
	t.cafe.reset()
	t.yard.reset()
	t.yard.riders.clear()
	t.world.neighbours.reset()
	Clock.now = Clock.DAY * 7.12
	var f := CafeFixture.new()
	var at := f.hut(false)
	t.base.load_state(f.rows)
	t.base.kitchen.send_to(1)
	t.me().teleport(Vector3(7.6, 1.35, -43.6))
	t.sign_ = at.sign
	await t.wait(0.4)
	_opens(at.sign)
	v = await _guest_on("walking", 60.0)
	t.check(not v.is_empty(), "a guest walks in ashore")
	if v.is_empty():
		return
	t._rec().wait = 999.0
	await t.wait(0.6)
	var plan: Dictionary = v.plan
	ahead = CafeDetour._ahead(plan)
	put = ahead[mini(ahead.size() - 1, 7)]
	var id: int = t.base._next_id
	t.base._add.rpc(id, "tall_clock", Vector3i.ZERO, 0, put, 0.0, {}, true)
	await t.until(func() -> bool: return not is_same(v.plan, plan), 1.0)
	t.check(not is_same(v.plan, plan), "a tall clock set down in front of them: they plan again")
	t.check(CafeDetour._free(t.world, v), "and the new way is free")
	var turn: PackedVector3Array = v.plan.points
	t.check(turn.size() > 2 and (turn[1] - turn[0]).dot(put - turn[0]) > -0.01, "without a step back first")
	t.check(await t.until(func() -> bool: return v.phase in ["reading", "choosing", "waiting"], 40.0), "they get there all the same (%s)" % v.phase)
	# Something built far from their way changes nothing.
	v = await _guest_on("seating", 30.0) if v.phase == "reading" else v
	if not v.is_empty() and v.phase == "seating":
		plan = v.plan
		t.base._add.rpc(t.base._next_id, "stool", Vector3i.ZERO, 0, Vector3(3.0, 1.3, -37.4), 0.0, {}, true)
		await t.wait(0.6)
		t.check(is_same(v.plan, plan) or v.phase != "seating", "a stool somewhere else doesn't bother them")
	t.cafe.reset()


## Under the sea: the door they were swimming to is gone.
func _sea_door() -> void:
	t.yard.reset()
	t.yard.riders.clear()
	t.cafe.reset()
	t.world.neighbours.reset()
	Clock.now = Clock.DAY * 8.2
	var f := CafeFixture.new()
	var at := f.reef()
	f.rows = f.rows.filter(func(row: Array) -> bool: return row[1] != "hatch")
	var y := -3
	var doors: Array = [f.put("sea_door", Vector3i(5, y, -20), 2), f.put("sea_door", Vector3i(7, y, -21), 3)]
	t.base.load_state(f.rows)
	t.base.kitchen.send_to(1)
	t.sign_ = at.sign
	t.me().teleport(Vector3(18.0, Pieces.level_y(-3) + 0.1, -60.0))
	await t.wait(0.6)
	_opens(at.sign)
	var s: CafeSite = t.cafe.site(at.sign)
	var ways: Array = t.cafe.ways.of(s, t.base.pieces[s.places[0].seat], s.layout)
	t.check(ways.size() == 2 and ways.all(func(w: Dictionary) -> bool: return CafeDetour.passes(t.base, w.swim)), "two sea doors to swim in by (%d)" % ways.size())
	if ways.size() < 2:
		print("  shut: ", t.cafe.guests.shut(s))
		return
	var v := await _guest_on("walking", 60.0)
	if v.is_empty():
		t.check(false, "a guest swims down")
		return
	t._rec().wait = 999.0
	await t.wait(0.5)
	var mine: Dictionary = v.way
	var door := _door_of(mine, doors)
	t.base._remove.rpc(door)
	await t.wait(0.6)
	t.check(not is_same(v.way, mine) and v.phase == "walking" and v.way.dock == mine.dock, "their door is taken away: they swim to the other one, the boat stays (%s)" % v.phase)
	var through := [""]
	t.check(await t.until(func() -> bool:
		_glass(v, through)
		return v.phase in ["reading", "seating", "choosing", "waiting"], 60.0) and through[0].is_empty(), "and get in without going through the glass %s" % through[0])
	await t.until(func() -> bool: return v.phase == "waiting", 40.0)
	# Now the last door goes while they sit there.
	var last := _door_of(v.way, doors)
	t.base._remove.rpc(last)
	await t.wait(0.3)
	t.cafe.guests.serve(v, CafeMenu.sample(v.dish), "", "", "")
	t.check(await t.until(func() -> bool: return v.phase == "riding", 40.0), "without a way out they stay where they are (%s)" % v.phase)
	await t.wait(3.0)
	t.check(v.phase == "riding" and t.cafe.visits.has(v.id), "and wait")
	t.check(t.cafe.guests.shut(t.cafe.site(at.sign)) != "", "nobody else comes either")
	var again: int = t.base._next_id
	t.base._add.rpc(again, "sea_door", Vector3i(7, y, -21), 3, Vector3.ZERO, 0.0, {}, true)
	t.check(await t.until(func() -> bool:
		_glass(v, through)
		return v.phase == "out", 60.0) and through[0].is_empty(), "with a door there again they swim up and row home %s" % through[0])
	t.cafe.reset()


func _door_of(way: Dictionary, doors: Array) -> int:
	var best := 0
	var near := INF
	for id: int in doors:
		var p: Base.Piece = t.base.pieces.get(id)
		if p != null and p.at().distance_to(way.swim[-2]) < near:
			near = p.at().distance_to(way.swim[-2])
			best = id
	return best


## Writes down where somebody goes from the water into a room, or back, without a door there.
func _glass(v: Dictionary, found: Array) -> void:
	var here: Vector3 = NeighbourPose.read(v.plan).at
	var was: Vector3 = v.get("was_at", here)
	v["was_at"] = here
	if was.distance_to(here) < 1.6 and v.phase in ["walking", "going", "seating"] and not CafeDetour.passes(t.base, PackedVector3Array([was, here])):
		found[0] = "through the glass at %v" % here
