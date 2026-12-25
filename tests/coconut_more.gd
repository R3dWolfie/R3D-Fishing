extends RefCounted
## What came to the Coconut later: fishing through its pool, the Hazelnut under its stern,
## its sparks, the garden, the night places seen from inside, and ships going round it.
## Played by tests/coconut.gd. COCO_PART=pool,sparks plays only those.

const FLOOR := CocoHull.FLOOR
const SEA := Vector3(16, 0, -100)

var t: Bot
var said: Array[String] = []


func _init(test: Bot) -> void:
	t = test
	t.yard.said.connect(func(words: String) -> void: said.append(words))
	t.me().angler.message.connect(func(words: String) -> void: said.append(words))


static func parts() -> PackedStringArray:
	return OS.get_environment("COCO_PART").split(",", false)


## Stands us in a Coconut at this depth, parked or not, with nobody at the wheel.
func ship_at(at: Vector3, yaw := 0.4) -> Ship:
	var yard: Shipyard = t.yard
	if t.ship == null:
		t.ship = yard._new_ship(yard._next_id, at, yaw, Ship.COCONUT)
	var ship: Ship = t.ship
	var me := t.me()
	yard._empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	yard._snap(ship, at, yaw)
	yard._new_helm(ship)
	if ship.rider(me.id) != 1:
		var old := yard.aboard(me.id)
		if old != null:
			yard._clear_seat(old, me.id)
		ship.crew.fill(0)
		ship.crew[1] = me.id
		yard.riders[me.id] = ship
		yard._publish(ship)
		await t.wait(0.3)
	me.sitting = false
	me.asleep = false
	me.deck.stand(CocoWalk.AT_POOL, ship)
	await t._feet(Vector3(0.0, FLOOR, 0.95))
	return ship


func solo() -> void:
	var only := parts()
	for part: String in ["pool", "sparks", "garden", "nights", "cradle", "aside"]:
		if only.is_empty() or part in only:
			print("NOTE  part ", part)
			await call("_" + part)
			t.let_go()


# ------------------------------------------------------------------ fishing through the pool

func _pool() -> void:
	var me := t.me()
	var world := t.world
	var ship := await ship_at(Vector3(SEA.x, -22.0, SEA.z))
	me.hold("rod")
	await t._look(Vector3(0, FLOOR - 0.1, 2.35))
	t.check(me.can_fish_aboard() and "LMB  Cast into the pool" in me.hands.keys, "at the pool a rod can be used (%s)" % me.hands.keys)
	t.check(world.base.pool_at(CocoPool.middle(ship) + Vector3.DOWN * 0.3) != null and world.base.pool_at(ship.global_position) == null, "its water counts as a pool, and nothing else in there")
	# Wherever we look, the float goes in.
	for look: Vector2 in [Vector2(PI, -0.9), Vector2(0.0, 0.2), Vector2(-1.3, -0.4)]:
		me.yaw = ship.rotation.y + look.x
		me.pitch = look.y
		t.check(await t.cast_to(0.6, 4.0) and me.angler.pool != null and me.bobber.distance_to(CocoPool.middle(ship)) < 0.4, "the float lies in the pool (%v)" % (ship.global_transform.affine_inverse() * me.bobber))
		me.angler.cancel()
		await t.wait(0.1)
	await t.cast_to(0.6, 5.0)
	t.check(await t.until(func() -> bool: return me.hook.y < ship.global_position.y - 5.9, 6.0), "the hook hangs below the ship, %.1f m down" % -me.hook.y)
	t.check(world.shoal._valid_hook(me) and not world.shoal._can_net(me, me.hook, 4.8), "fish may take it")
	# The ship drifts a little, and the line with it. Under way it comes in.
	var before := me.bobber - ship.global_position
	for i in 60:
		ship.motion = Vector3(0.3, 0, 0)
		await t.get_tree().physics_frame
	t.check(me.angler.state == Angler.State.WAIT and (me.bobber - ship.global_position).distance_to(before) < 0.15, "it goes along when the ship drifts")
	await _bring_fish(ship)
	var got := await t.fish_once(30.0)
	t.check(got == "caught", "a fish from %.0f m comes up through the pool (%s, %s)" % [-ship.global_position.y, got, said[-1] if said else ""])
	await t.cast_to(0.6, 5.0)
	for i in 12:
		ship.motion = ship.basis * Vector3(0, 0, -2.0)
		await t.get_tree().physics_frame
	t.check(me.angler.state == Angler.State.IDLE and not me.can_fish_aboard(), "sailing off, the line comes in")
	ship.motion = Vector3.ZERO
	# Too far from the pool there's nothing to cast into.
	await t._feet(Vector3(0.6, FLOOR, -1.4))
	t.check(not me.can_fish_aboard() and not "Cast" in me.hands.keys, "not from the bow (%s)" % me.hands.keys)
	# Parked on the sand there's still a little water under it.
	ship = await ship_at(Vector3(-14, -3.0, -55))
	t.press("down")
	for i in 90:
		CocoDrive.rest(ship, Vector3.ZERO, Vector3.ZERO)
		ship.motion = Vector3.ZERO
		await t.get_tree().physics_frame
	t.press("down", false)
	t.check(await t.cast_to(0.6, 4.0) and me.hook.y > world.ground_at(me.hook + Vector3.UP), "in shallow water it works too (%s)" % (said[-1] if said else ""))
	me.angler.cancel()


## A fish of these waters, close by, so nobody waits for one.
func _bring_fish(ship: Ship) -> void:
	var shoal := t.world.shoal
	for f: Shoal.Fish in shoal.fish.values():
		if f.mode == Shoal.Mode.SWIM and shoal.wants(f.species, -t.me().hook.y, false):
			f.pos = t.me().hook + Vector3(2.5, -0.6, 0.5)
			f.home = f.pos
			return
	print("NOTE  no fish lives %.0f m down" % -ship.global_position.y)


# ------------------------------------------------------------------ sparks

func _run_for(seconds: float) -> void:
	for i in ceili(seconds / CocoThings.TICK):
		CocoSparks.run(t.ship, CocoThings.TICK, t.yard.things._made.get(t.ship.id, {}).values())


func _put(kind: String, at: Vector3, yaw := 0.0, data := {}) -> Cabin.Room:
	return t.ship.cabin.add(kind, Vector3i(-1, -1, 0), at, yaw, data)


## Looks at a thing aboard, from this place, and says what the hands say.
func _at(local: Vector3, feet: Vector3) -> String:
	await t._feet(feet)
	return await t._look(local)


func _sparks() -> void:
	var me := t.me()
	var yard: Shipyard = t.yard
	var spring := t.world.springs.spots[6]                  # Sleepy Kettle
	var ship := await ship_at(spring + Vector3.UP * 3.4)
	yard.set_physics_process(false)
	yard.things.set_physics_process(false)
	t.check(CocoSparks.spring(ship) > 6.0, "parked on a warm spring it takes in %.1f sparks a second" % CocoSparks.spring(ship))
	ship.jar = 0.2
	_run_for(1.0)
	t.check("Warm water under us. It fills the sparks" in said, "and says so once")
	var minutes := 0.0
	while ship.jar < 1.0 and minutes < 9.0:
		_run_for(6.0)
		minutes += 0.1
	t.check(ship.jar >= 1.0 and minutes > 0.4 and minutes < 2.6, "full after %.1f minutes" % minutes)
	t.check(await _at(CocoSparks.GLASS, Vector3(0.0, FLOOR, -0.9)) == "Sparks, 100 of 100", "the glass says how full it is (%s)" % me.hands.prompt)
	ship.global_position += Vector3(12, 4, 0)
	ship.jar = 0.4
	await t.wait(0.2)
	t.check(CocoSparks.spring(ship) == 0.0 and (await _at(CocoSparks.GLASS, Vector3(0.0, FLOOR, -0.9))) == "Sparks, 40 of 100. Park on a warm spring to fill it", "away from it, it says what helps (%s)" % me.hands.prompt)
	_run_for(20.0)
	t.check(is_equal_approx(ship.jar, 0.4), "with everything off nothing is used")
	# What runs on it.
	ship.cabin.rooms.clear()
	var places := {"shell_lamp": Vector3(-1.5, FLOOR, 0.0), "petal_lamp": Vector3(1.3, FLOOR, -0.4), "jelly_lamp": Vector3(-1.3, FLOOR, -1.0), "warm_basket": Vector3(-1.5, FLOOR, 1.0), "music_box": Vector3(1.6, FLOOR, 0.3)}
	for kind: String in CocoSparks.WORKS + ["planter", "pot", "vase"]:
		t.check(ship.cabin.fits_here(kind).is_empty(), "%s may stand aboard" % Pieces.LIST[kind].name)
	for kind: String in ["spark_jar", "scrap_pot", "sunflower_panel", "hand_crank", "compost_bin", "greenhouse", "scarecrow", "sprinkler", "flower_bed", "sea_bed", "tree_palm", "campfire"]:
		if Pieces.LIST.has(kind):
			t.check(not ship.cabin.fits_here(kind).is_empty(), "no %s: %s" % [Pieces.LIST[kind].name.to_lower(), ship.cabin.fits_here(kind)])
	t.check(not Cabin.allowed("planter").is_empty() and not Cabin.allowed("shell_lamp").is_empty(), "a houseboat keeps its own list")
	for kind: String in places:
		_put(kind, places[kind])
	yard.things._light(ship)
	var things: Dictionary = yard.things._made[ship.id]
	var lamps := things.values().filter(func(p: Base.Piece) -> bool: return p.kind in ["shell_lamp", "petal_lamp"] and p.parts.spark_light.visible and p.parts.spark_light.light_energy > 0.3)
	t.check(things.size() == 5 and lamps.size() == 2, "the lamps are lit (%d)" % lamps.size())
	var before := ship.jar
	_run_for(60.0)
	var used := (before - ship.jar) * CocoSparks.FULL
	t.check(used > 15.0 and used < 35.0, "a minute of three lamps and a warm basket takes %.0f sparks of %d" % [used, CocoSparks.FULL])
	t.check(await _at(places.music_box + Vector3.UP * 0.5, Vector3(0.7, FLOOR, 0.3)) == "E  Play music", "the music box waits (%s)" % me.hands.prompt)
	await t.tap("interact")
	await t.wait(0.4)
	t.check(me.hands.prompt == "E  Stop music" and yard.things.served(_thing("music_box")), "E, and it plays (%s)" % me.hands.prompt)
	ship.jar = 0.0005
	_run_for(2.0)
	yard.things._light(ship)
	t.check(ship.jar == 0.0 and not things.values().any(func(p: Base.Piece) -> bool: return p.parts.runs) and "The sparks are used up. A warm spring fills them" in said, "empty: the lamps go out, and it says why")
	await t.wait(0.1)
	t.check("No sparks" in me.hands.prompt, "so does the music box (%s)" % me.hands.prompt)
	t.check(ship.top_speed(false) == Ship.KINDS[Ship.COCONUT].speed and ship._lamp_power() > 6.0, "it sails and shines without")
	ship.jar = 0.5
	yard.things._light(ship)
	t.check(things.values().all(func(p: Base.Piece) -> bool: return p.parts.runs), "sparks again, and all of it goes on")
	# Taken away again, it leaves nothing behind.
	for room: Cabin.Room in ship.cabin.rooms.values():
		ship.cabin.remove(room.id)
	t.check(yard.things._made[ship.id].is_empty(), "taken away, nothing is left of it")
	yard.set_physics_process(true)
	yard.things.set_physics_process(true)


func _thing(kind: String) -> Base.Piece:
	for p: Base.Piece in t.yard.things._made[t.ship.id].values():
		if p.kind == kind:
			return t.yard.things.piece(p.id)
	return null


# ------------------------------------------------------------------ a garden aboard

func _garden() -> void:
	var me := t.me()
	var base := t.world.base
	var yard: Shipyard = t.yard
	var ship := await ship_at(Vector3(SEA.x, -18.0, SEA.z))
	ship.cabin.rooms.clear()
	ship.jar = 1.0
	Net.set_rule("free_ideas", true)
	var room := _put("planter", Vector3(-1.52, FLOOR, 0.2), PI / 2)
	var shelf := _put(GrowShelf.KIND, Vector3(1.86, FLOOR, 0.3), -PI / 2)
	var bed := _thing("planter")
	t.check(bed != null and bed.data.plots.size() == 6 and base.pieces.values().all(func(p: Base.Piece) -> bool: return p.id > 0) and not base.is_wet(bed.pos + Garden.WET_OFFSET), "a planter stands aboard, dry, and not in the list of the base")
	# A seed in the hand, the can and the tap, and a hand to pick.
	Save.give({"seed_tomato": 3, "compost": 1})
	Save.tools = ["rod", "hammer", "can", "hoe"]
	var spot := room.pos + Vector3(0, 0.42, 0)
	var feet := Vector3(-0.45, FLOOR, 0.2)
	me.hold_item("seed_tomato")
	await t.wait(0.1)
	t.check("LMB  Plant" in await _at(spot, feet), "a seed in hand, and it offers to plant (%s)" % me.hands.prompt)
	await t.tap("reel")
	await t.wait(0.4)
	t.check(bed.data.plots.any(func(p: Dictionary) -> bool: return p.get("crop", "") == "tomato") and Save.count("seed_tomato") == 2, "planted, and one seed less")
	me.hold("can")
	me.can_water = 0
	var before: float = bed.data.moisture
	t.check("E  Fill can" in await _at(CocoThings.TAP, Vector3(-1.2, FLOOR, 1.75)), "the tap fills the can (%s)" % me.hands.prompt)
	await t.tap("reel")
	await t.wait(0.4)
	t.check(me.can_water > 0 and not me.can_salt, "with coconut water, fresh (%d)" % me.can_water)
	var full := me.can_water
	t.check("LMB  Water" in await _at(spot, feet), "and the planter takes it (%s)" % me.hands.prompt)
	await t.tap("reel")
	await t.wait(0.4)
	t.check(bed.data.moisture > before + 0.2 and me.can_water == full - 1, "watered (%.2f)" % bed.data.moisture)
	# It grows, by the windows' light.
	var plot: Dictionary = bed.data.plots.filter(func(p: Dictionary) -> bool: return p.has("crop"))[0]
	var grown: float = plot.grown
	yard.things.grow(4.0, false)
	yard.things.grow(4.0, false)
	t.check(plot.grown > grown, "it grows (%.4f)" % plot.grown)
	plot.grown = 1.0
	yard.things.tell(bed)
	me.hold("")
	t.check("ripe" in await _at(_in_ship(Garden.at(bed, bed.data.plots.find(plot))), feet), "ripe (%s)" % me.hands.prompt)
	var had := Save.count("tomato")
	await t.tap("interact")
	await t.wait(0.5)
	t.check(Save.count("tomato") > had, "E picks it (%d tomatoes)" % (Save.count("tomato") - had))
	# The windows open by its number as well.
	var panels: Panels = t.main.hud.panels
	var loose: int = bed.data.plots.find_custom(func(p: Dictionary) -> bool: return not p.has("crop") and not p.get("firm", false) and not p.get("weed", false))
	await _at(_in_ship(Garden.at(bed, loose)), feet)
	await t.tap("interact")
	await t.wait(0.2)
	t.check(panels.kind == "planter" and panels.id == bed.id, "E on loose earth shows the seeds (%s, %s)" % [panels.kind, me.hands.prompt.replace("\n", ", ")])
	panels.close()
	await t.wait(0.2)
	# The shelf has lamps of its own.
	var rack := _thing(GrowShelf.KIND)
	t.check(rack != null and GrowShelf.light(base, rack).x == 0.0, "the shelf's lamps rest over nothing")
	rack.data.plots[0] = Garden.plant("tomato", 1)
	t.check(GrowShelf.light(base, rack).x == 1.0, "and light up for a seedling")
	ship.jar = 0.0
	t.check(GrowShelf.light(base, rack).x == 0.0, "not without sparks")
	ship.jar = 1.0
	# Flowers in a pot.
	var pot := _put("pot", Vector3(-1.2, FLOOR, 1.35))
	t.check(await _at(pot.pos + Vector3.UP * 0.2, Vector3(-0.4, FLOOR, 1.0)) == "E  Flowers", "a pot takes flowers (%s)" % me.hands.prompt)
	await t.tap("interact")
	await t.wait(0.2)
	t.check(panels.kind == "vase", "and shows them")
	panels.close()
	await t.wait(0.2)
	Save.give({"daisy": 2})
	Save.take({"daisy": 1})
	base.ask(CocoThings.number(ship.id, pot.id), "flower", {"flower": "daisy", "paid": {"daisy": 1}})
	await t.wait(0.3)
	t.check(pot.data.get("flower") == "daisy" and _thing("pot").parts.has("plants"), "a daisy in a pot")
	base.ask(CocoThings.number(ship.id, pot.id), "flower", {"flower": ""})
	await t.wait(0.3)
	t.check(not pot.data.has("flower") and Save.count("daisy") == 2, "and back in the pack")
	pot.data["flower"] = "daisy"
	yard.order(ship.id, "unroom", {"piece": pot.id})
	await t.wait(0.3)
	t.check(not ship.cabin.rooms.has(pot.id) and Save.count("daisy") == 3, "a pot taken away gives its flower back (%d)" % Save.count("daisy"))
	# Saved and loaded with the ship.
	var rows: Array = bytes_to_var(var_to_bytes(ship.cabin.save()))
	ship.cabin.load_rows(rows)
	bed = _thing("planter")
	t.check(ship.cabin.rooms.size() == 2 and bed.data == ship.cabin.rooms[room.id].data and _thing(GrowShelf.KIND).data.plots[0].crop == "tomato", "saved and loaded, it still grows")
	t.check(shelf.id != room.id, "each has its own number")
	for id: int in ship.cabin.rooms.keys():
		ship.cabin.remove(id)


func _in_ship(at: Vector3) -> Vector3:
	return t.ship._body.global_transform.affine_inverse() * at


# ------------------------------------------------------------------ the night places from inside

func _nights() -> void:
	var nights := t.world.nights
	var me := t.me()
	var spot := nights.spot(NightPlaces.TREE)
	var ship := await ship_at(spot + Vector3(14, 6.5, 6))
	ship.lamp = true
	ship.look_finished()
	ship.look_at_from_position(ship.global_position, Vector3(spot.x, ship.global_position.y, spot.z))
	t.yard._snap(ship, ship.global_position, ship.rotation.y)
	Save.nights = Nights.tidy({})
	Save.pack.clear()
	Clock.now = NightPlaces.high_at(4, 1, 0.50)
	t.check(await t.until(func() -> bool: return nights.shy[NightPlaces.TREE] > 0.9, 6.0), "our lantern makes the snails shy")
	t.check(float(ship._model.spark_fill.get_instance_shader_parameter("asleep")) < 0.05, "the spark glass is bright with the lantern on")
	ship.lamp = false
	ship.look_finished()
	t.check(await t.until(func() -> bool: return nights.shy[NightPlaces.TREE] < 0.1, 9.0) and nights.watching() == NightPlaces.TREE, "with it off they wake, and we watch from inside")
	t.check(await t.until(func() -> bool: return float(ship._model.spark_fill.get_instance_shader_parameter("asleep")) > 0.9, 6.0), "and the spark glass dims with the room")
	Clock.now = NightPlaces.high_at(4, 1, NightPlaces.HIGH.x)
	var card: String = NightCards.KIND + "tree"
	t.check(await t.until(func() -> bool: return Save.count(card) == 1, 20.0) and me.deck.up, "whoever watches the high point from inside gets the card")
	Clock.now = Clock.DAY * 5.3


# ------------------------------------------------------------------ the Hazelnut comes along

## A Hazelnut of our own beside the Coconut, with us at its wheel or empty.
func _nut_at(local: Vector3, sit := true) -> Ship:
	var yard: Shipyard = t.yard
	var nut: Ship
	for s: Ship in yard.ships.values():
		if s.kind == Ship.HAZELNUT:
			nut = s
	if nut == null:
		nut = yard._new_ship(yard._next_id, Vector3(0, -5, -90), 0.0, Ship.HAZELNUT)
		nut.title = "Pip"
		nut.paint = 2
		nut.look_finished()
	nut.berth = Ship.Berth.FREE
	nut.slung = {}
	yard._snap(nut, t.ship.global_transform * local, t.ship.rotation.y + 0.7)
	nut.diving = true
	if sit:
		var me := t.me()
		var old := yard.aboard(me.id)
		if old != null:
			yard._clear_seat(old, me.id)
		nut.crew[0] = me.id
		yard.riders[me.id] = nut
		yard._new_helm(nut)
	yard._publish(nut)
	await t.wait(0.2)
	return nut


func _hangs_well(nut: Ship) -> bool:
	var ship: Ship = t.ship
	return nut.berth == Ship.Berth.HUNG and ship.tows == nut and nut.global_position.distance_to(ship.global_transform * CocoCradle.PLACE) < 0.02 and absf(angle_difference(nut.rotation.y, ship.rotation.y)) < 0.01


func _cradle() -> void:
	var me := t.me()
	var yard: Shipyard = t.yard
	var ship := await ship_at(Vector3(SEA.x, -12.0, SEA.z))
	t.check(ship.tows == null and (await _at(Vector3(0, FLOOR - 0.1, 2.35), Vector3(0.0, FLOOR, 0.95))) == "E  Dive out", "with nothing in the ropes the pool only lets us out (%s)" % me.hands.prompt)
	var nut := await _nut_at(Vector3(1.6, -4.2, 6.0))
	nut.items = {"stone": 7}
	t.check(me.hands.prompt == "E  Hang it under %s" % ship.title and me.boat() == nut, "a Hazelnut close under the stern can be hung up (%s)" % me.hands.prompt)
	await t.tap("interact")
	await t.wait(0.2)
	t.check(nut.berth == Ship.Berth.HUNG and nut.crew[0] == me.id, "E, and in it goes with us still in our seat")
	await t.wait(1.6)
	t.check(_hangs_well(nut), "there it hangs (%v)" % (ship.global_transform.affine_inverse() * nut.global_position))
	t.check(me.hands.prompt == "E  Up into %s" % ship.title and "W  Let go" in me.hands.keys, "from here it's up, or away (%s, %s)" % [me.hands.prompt, me.hands.keys])
	# It goes everywhere the Coconut goes.
	var off := 0.0
	for i in 120:
		ship.global_position += Vector3(0.05, -0.02, 0.03)
		ship.rotation.y += 0.006
		await t.get_tree().physics_frame
		off = maxf(off, nut.global_position.distance_to(ship.global_transform * CocoCradle.PLACE))
	t.check(off < 0.2 and me.global_position.distance_to(nut.global_position) < 2.0, "it swims, turns and dives along, and so do we (%.2f m off)" % off)
	ship.rotation.y = wrapf(ship.rotation.y, -PI, PI)
	# Up through the pool, and down again.
	await t.tap("interact")
	await t.wait(0.5)
	t.check(ship.rider(me.id) > 0 and nut.rider(me.id) < 0 and me.deck.up and me.deck.at.distance_to(CocoWalk.AT_POOL) < 0.3 and not me.under, "E, and we stand by the pool (%v)" % me.deck.at)
	var words := await _at(Vector3(0, FLOOR - 0.1, 2.35), Vector3(0.0, FLOOR, 0.95))
	t.check(words == "E  Dive out    Ctrl  Into Pip", "the pool leads to both (%s)" % words.replace("\n", ", "))
	await t.tap("down")
	await t.wait(0.5)
	t.check(nut.crew[0] == me.id and ship.rider(me.id) < 0 and not me.deck.up and not me.under and not me.swimming and nut.berth == Ship.Berth.HUNG, "straight into its seat, dry")
	# Away.
	await t.tap("forward")
	await t.wait(0.3)
	t.check(nut.slung.get("out", false) and ship.tows == null, "W lets go")
	t.check(await t.until(func() -> bool: return nut.berth == Ship.Berth.FREE, 3.0), "and a moment later it's free")
	var at := ship.global_transform.affine_inverse() * nut.global_position
	t.check(CocoHull.out(at + Vector3.UP * 0.33, 0.7) > 1.0, "clear of the hull (%v)" % at)
	t.check(nut.title == "Pip" and nut.paint == 2 and nut.items == {"stone": 7} and nut.home == 0, "with its name, its colour and its basket")
	# Somebody swims by and gets in while it hangs.
	nut = await _nut_at(Vector3(0.0, -3.6, 6.0))
	await t.tap("interact")
	await t.wait(1.8)
	yard.order(nut.id, "leave")
	await t.wait(0.4)
	t.check(yard.aboard(me.id) == null and nut.berth == Ship.Berth.HUNG, "getting out leaves it where it hangs")
	me.teleport(nut.global_transform * Vector3(-2.2, -0.6, 0.4))
	await t.wait(0.3)
	t.face(nut.global_position + Vector3.UP * 0.5)
	await t.wait(0.2)
	t.check(me.hands.prompt == "E  Board Pip", "and a swimmer can board it there (%s)" % me.hands.prompt)
	# A second one finds the place taken, and a parked ship has no room on a slope.
	t.check(CocoCradle.why_not(nut, ship) == "One hangs there already", "one only")
	t.check(yard.company._callable_ship(me) == null, "a whistle doesn't pull it out of its ropes")
	# Tricks: from too far, with a ship that isn't ours, into a thing that doesn't hang there.
	yard._request.rpc_id(1, nut.id, "hop", {"to": ship.id}, 0)
	yard._request.rpc_id(1, nut.id, "hang", {"on": ship.id}, 0)
	await t.wait(0.3)
	t.check(yard.aboard(me.id) == null and _hangs_well(nut), "nobody hops who isn't in one of them")
	ship = await ship_at(Vector3(SEA.x, -12.0, SEA.z))
	await t._feet(Vector3(0.0, FLOOR, -1.5))
	yard._request.rpc_id(1, ship.id, "hop", {"to": nut.id}, 0)
	await t.wait(0.3)
	t.check(ship.rider(me.id) > 0 and "Come to the pool" in said, "not from the bow")
	yard._request.rpc_id(1, ship.id, "hop", {"to": ship.id}, 0)
	yard._request.rpc_id(1, ship.id, "hop", {"to": "nut"}, 0)
	await t.wait(0.3)
	t.check(ship.rider(me.id) > 0, "nor into nowhere")
	# Too deep for its thin shell.
	yard._snap(ship, Vector3(16, -60, -130), 0.0)
	nut.crew[0] = me.id
	await t.wait(0.1)
	t.check(CocoCradle.let_go(nut) == "Too deep for Pip. Rise to 40 m first", "deep down it stays where it is (%s)" % CocoCradle.let_go(nut))
	nut.crew[0] = 0
	# Saved with the world, and an old world without it.
	var list: Array = bytes_to_var(var_to_bytes(yard.save_state()))
	yard.load_state(list)
	await t.wait(0.3)
	t.ship = yard.ships.values().filter(func(s: Ship) -> bool: return s.has_room())[0]
	ship = t.ship
	nut = yard.ships.values().filter(func(s: Ship) -> bool: return s.kind == Ship.HAZELNUT)[0]
	t.check(_hangs_well(nut) and nut.title == "Pip" and nut.items == {"stone": 7}, "after loading it hangs there again")
	# Somebody who joins later hears of the small one first.
	var cards := [[yard._card(nut), nut.crew, nut.lease], [yard._card(ship), ship.crew, ship.lease]]
	cards = bytes_to_var(var_to_bytes(cards))
	yard.reset()
	for card: Array in cards:
		yard._ship_card(card[0], card[1], card[2])
		await t.wait(0.1)
	t.ship = yard.ships.values().filter(func(s: Ship) -> bool: return s.has_room())[0]
	nut = yard.ships.values().filter(func(s: Ship) -> bool: return s.kind == Ship.HAZELNUT)[0]
	await t.wait(0.2)
	t.check(_hangs_well(nut), "for somebody who joins later it hangs there too")
	for row: Dictionary in list:
		row.erase("slung")
	yard.load_state(list)
	await t.wait(0.3)
	t.check(yard.ships.values().all(func(s: Ship) -> bool: return s.berth == Ship.Berth.FREE), "without a word about it in the save, it floats")
	yard.reset()
	t.ship = null
	yard.riders.clear()
	me.teleport(Vector3(0, 2.0, -40))
	await t.wait(0.3)


## Its dock, with a Hazelnut in the ropes. Called by the big test, while there's a dock.
func called_home() -> void:
	var yard: Shipyard = t.yard
	var ship: Ship = t.ship
	var dock: Base.Piece = t.dock
	var me := t.me()
	yard._release(ship)
	yard._snap(ship, Vector3(16, -9, -100), 0.4)
	var nut := await _nut_at(Vector3(0.5, -3.6, 5.6), false)
	nut.crew.fill(0)
	CocoCradle._hook(nut, ship, CocoCradle.PLACE, 0.0, 1.0)
	nut.crew[1] = 77
	await t.wait(0.2)
	said.clear()
	yard.order(dock.id, "bell")
	await t.wait(0.4)
	t.check(ship.berth == Ship.Berth.FREE and said.has("%s is out with its crew" % ship.title), "with somebody in the Hazelnut below, the bell doesn't call them away (%s)" % (said[-1] if said else ""))
	nut.crew[1] = 0
	yard.order(dock.id, "bell")
	await t.wait(0.4)
	t.check(ship.berth == Ship.Berth.HELD and _hangs_well(nut) and nut.fits(nut.global_position), "the bell calls both home, and there's room under the sling (%v)" % ShipDock.seen_from(dock, nut.global_position))
	yard._release(ship)
	yard._snap(ship, ShipDock.released_at(dock) + ShipDock.turn(dock) * Vector3(0.5, 0, 7.5), yard._yaw_of(dock) + 0.2)
	ship.crew[1] = me.id
	yard.riders[me.id] = ship
	await t.wait(0.3)
	t.check(yard._start_lift(ship, dock) and await t.until(func() -> bool: return ship.berth == Ship.Berth.HELD, 40.0) and _hangs_well(nut), "and it backs in with one in the ropes")
	yard._clear_seat(ship, me.id)
	me.teleport(ShipDock.control_at(dock) + ShipDock.turn(dock) * Vector3(0, -0.6, -1.0))
	await t.wait(0.3)
	# A branch of its own calls only the small one.
	var branch: Base.Piece
	for z in range(-20, -8):
		for side: Array in [[Vector3i(-1, 0, z), 0], [Vector3i(1, 0, z), 2]]:
			if branch == null and t.world.base.why_not(HazelDock.KIND, side[0], side[1]).is_empty():
				t.world.base.put_dock(HazelDock.KIND, side[0], side[1], [])
				branch = t.world.base.piece_in(Base.key(side[0], 1))
	t.check(branch != null, "a hazel branch beside the pier")
	if branch != null:
		nut.home = branch.id
		yard.homes[branch.id] = nut
		me.teleport(ShipDock.control_at(branch) + Vector3(0, -0.6, 0))
		await t.wait(0.3)
		yard.order(branch.id, "bell")
		await t.wait(0.4)
		t.check(nut.berth == Ship.Berth.HELD and nut.dock == branch.id and nut.slung.is_empty() and ship.tows == null and ship.berth == Ship.Berth.HELD, "its own bell takes it out of the ropes, and the Coconut stays")
		yard._empty_cradle(nut)
		yard.homes.erase(branch.id)
		t.world.base.remove_dock(branch, 1, [])
	yard.ships.erase(nut.id)
	nut.queue_free()
	ship.tows = null
	me.teleport(ShipDock.control_at(dock) + ShipDock.turn(dock) * Vector3(0, -0.6, -1.0))
	await t.wait(0.3)


# ------------------------------------------------------------------ everybody else goes round it

func _aside() -> void:
	var yard: Shipyard = t.yard
	var world := t.world
	var ship := await ship_at(Vector3(SEA.x, -9.0, SEA.z), 0.0)
	var nut := await _nut_at(Vector3(0.0, 0.6, 9.0))
	# Full speed at it, from behind, from the side and from above.
	for from: Vector3 in [Vector3(0.3, 0.4, 10.0), Vector3(-9.0, -0.4, 0.5), Vector3(0.4, 7.0, 0.2)]:
		nut.berth = Ship.Berth.FREE
		var at := ship.global_transform * from
		var to := ship.global_position - at
		yard._snap(nut, at, atan2(-to.x, -to.z))
		nut.diving = true
		var least := 9.0
		t.press("forward")
		t.press("sprint")
		if from.y > 5.0:
			t.press("forward", false)
			t.press("down")
		for i in 260:
			await t.get_tree().physics_frame
			least = minf(least, CocoHull.out(ship.global_transform.affine_inverse() * (nut.global_position + Vector3.UP * 0.33), 0.55))
		t.let_go()
		t.check(least > 0.96, "a Hazelnut driven at it from %v slides off (%.2f)" % [from, least])
		var went := 0.0
		for key: String in ["back", "forward", "up"]:
			var where := nut.global_position
			t.press(key)
			await t.wait(1.0)
			t.let_go()
			went = maxf(went, nut.global_position.distance_to(where))
		t.check(went > 1.5, "and isn't stuck there (%.1f m)" % went)
	# An empty one right inside of it gets out by itself.
	yard._clear_seat(nut, t.me().id)
	yard._snap(nut, ship.global_position + Vector3(0.4, 0.2, 0.3), 0.0)
	t.check(await t.until(func() -> bool: return CocoHull.out(ship.global_transform.affine_inverse() * (nut.global_position + Vector3.UP * 0.33), 0.6) > 1.0, 12.0), "one that got inside comes out by itself (%v)" % (ship.global_transform.affine_inverse() * nut.global_position))
	# A sailing boat at the surface.
	yard._snap(ship, Vector3(SEA.x, 0.0, SEA.z), 0.0)
	ship.diving = false
	var boat := yard._new_ship(yard._next_id, Vector3(SEA.x + 2.0, 0.0, SEA.z), 0.0, Ship.ACORN)
	t.check(await t.until(func() -> bool: return CocoHull.out(ship.global_transform.affine_inverse() * boat.global_position, 1.2) > 1.0, 8.0) and absf(boat.global_position.y - Ocean.height(boat.global_position.x, boat.global_position.z)) < 0.2, "a boat is pushed off along the water")
	yard.ships.erase(boat.id)
	boat.queue_free()
	# Between it and a rock there's nowhere to go: it's the Coconut that stops.
	var rock := StaticBody3D.new()
	rock.collision_layer = World.SOLID
	var lump := CollisionShape3D.new()
	lump.shape = BoxShape3D.new()
	lump.shape.size = Vector3(26, 14, 4)
	rock.add_child(lump)
	world.add_child(rock)
	rock.global_position = Vector3(SEA.x, -2.0, SEA.z - 14.0)
	boat = yard._new_ship(yard._next_id, Vector3(SEA.x, 0.0, SEA.z - 10.4), PI / 2, Ship.ACORN)
	yard._snap(ship, Vector3(SEA.x, 0.0, SEA.z), 0.0)
	yard._clear_seat(nut, t.me().id)
	ship.crew[0] = t.me().id
	yard.riders[t.me().id] = ship
	t.me().deck.sit()
	yard._new_helm(ship)
	await t.wait(0.4)
	t.press("forward")
	var close := 9.0
	for i in 420:
		await t.get_tree().physics_frame
		if i > 200:
			close = minf(close, CocoHull.out(ship.global_transform.affine_inverse() * boat.global_position, CocoAside.HALF[Ship.ACORN]))
	t.let_go()
	t.check(ship.global_position.z < SEA.z - 1.5 and close > 0.86, "driven at a small ship with a rock behind it, it stops against it (%.2f, %.1f m on)" % [close, SEA.z - ship.global_position.z])
	yard._snap(ship, boat.global_position + Vector3(0.6, 0, 3.2), 0.0)
	t.check(await t.until(func() -> bool: return CocoHull.out(ship.global_transform.affine_inverse() * boat.global_position, CocoAside.HALF[Ship.ACORN]) > 0.95, 14.0), "and one it was wedged on is free again after a while (%.2f)" % CocoHull.out(ship.global_transform.affine_inverse() * boat.global_position, CocoAside.HALF[Ship.ACORN]))
	rock.queue_free()
	yard.ships.erase(boat.id)
	boat.queue_free()
	yard._clear_seat(ship, t.me().id)
	# Animals: put the ship right on the way of each, and follow them by.
	for kind: String in ["manta", "turtle", "whale"]:
		var beast: Sealife.Beast = world.sealife.beasts.filter(func(b: Sealife.Beast) -> bool: return b.kind == kind and b.installed())[0]
		var own := world.sealife._own_pose(beast, 400.0)
		yard._snap(ship, own.origin + Vector3(0.3, 0.2, -0.2), 0.7)
		var least := 9.0
		var jump := 0.0
		var last := world.sealife.pose(beast, 370.0).origin
		var away := world.sealife.pose(beast, 340.0).origin.distance_to(world.sealife._own_pose(beast, 340.0).origin)
		for i in 600:
			var now := 370.0 + i * 0.1
			var here := world.sealife.pose(beast, now).origin
			least = minf(least, CocoHull.out(ship.global_transform.affine_inverse() * here, 0.8))
			jump = maxf(jump, here.distance_to(last))
			last = here
		t.check(least > 1.0 and jump < 0.75 and away < 0.01, "a %s swims round it (%.2f, %.2f m at a time)" % [kind, least, jump])
	yard.reset()
	t.ship = null
	yard.riders.clear()
	t.me().teleport(Vector3(0, 2.0, -40))
	await t.wait(0.2)


# ------------------------------------------------------------------ with a guest who lives in it

## The host gives them a Hazelnut, a ripe bed and a fish, moves the ship about, and looks at
## what comes of it.
func host(guest: Player) -> void:
	var yard: Shipyard = t.yard
	var ship: Ship = t.ship
	yard._snap(ship, Vector3(16, -14, -84), 0.4)
	ship.jar = 0.6
	var nut := yard._new_ship(yard._next_id, ship.global_transform * Vector3(2.0, -3.9, 6.0), 0.9, Ship.HAZELNUT)
	nut.title = "Pip"
	nut.diving = true
	for room: Cabin.Room in ship.cabin.rooms.values():
		if room.kind == "chest":
			ship.cabin.remove(room.id)       # it stood where the planter goes
	var bed := ship.cabin.add("planter", Vector3i(-1, -1, 0), Vector3(-1.52, FLOOR, -0.4), PI / 2)
	bed.data.plots[4] = Garden.plant("tomato", 3, 1.0, 1.0)
	bed.data.plots[1] = Garden.plant("carrot", 2, 1.0, 1.0)
	yard._publish(ship)
	yard._publish(nut)
	t._mark("more_ready")
	t.check(await t.until(func() -> bool: return t._seen("nut_hung"), 40.0) and nut.berth == Ship.Berth.HUNG and nut.crew[0] == guest.id and _hangs_well(nut), "the guest hung up the Hazelnut and sits in it")
	var from := ship.global_position
	for i in 240:
		ship.global_position += Vector3(0.03, 0.0, 0.02)
		ship.rotation.y = wrapf(ship.rotation.y + 0.004, -PI, PI)
		await t.get_tree().physics_frame
	t.check(ship.global_position.distance_to(from) > 6.0 and _hangs_well(nut), "it came along (%.0f m)" % ship.global_position.distance_to(from))
	t._mark("ship_moved")
	t.check(await t.until(func() -> bool: return t._seen("guest_up"), 20.0) and ship.rider(guest.id) > 0 and nut.crew[0] == 0 and guest.deck.up, "they went up through the pool")
	t.check(await t.until(func() -> bool: return t._seen("guest_cast"), 30.0) and guest.line == Player.Line.OUT and guest.hook.y < ship.global_position.y - 4.0, "their line hangs below the ship (%.1f m)" % guest.hook.y)
	for f: Shoal.Fish in t.world.shoal.fish.values():
		if f.mode == Shoal.Mode.SWIM and t.world.shoal.wants(f.species, -guest.hook.y, false) and f.weight < 3.0:
			f.pos = guest.hook + Vector3(2.0, -0.5, 0.4)
			f.home = f.pos
			break
	t.check(await t.until(func() -> bool: return t._seen("guest_fished"), 90.0), "the guest is done fishing")
	t.check(await t.until(func() -> bool: return t._seen("guest_picked"), 40.0), "the guest is done in the garden")
	t.check(bed.data.plots[4].grown < 1.0 and bed.data.plots[1].get("crop") == "carrot", "one crop is picked, and what was asked for from too far still stands")
	t.check(ship.cabin.rooms.has(bed.id) and nut.berth == Ship.Berth.HUNG and nut.title == "Pip", "everything is where it was")


func guest() -> void:
	var me := t.me()
	var yard: Shipyard = t.yard
	var ship: Ship = t.ship
	var base := t.world.base
	t.check(await t.until(func() -> bool: return t._seen("more_ready") and yard.ships.size() == 2, 20.0), "a Hazelnut is there")
	var nut: Ship = yard.ships.values().filter(func(s: Ship) -> bool: return s.kind == Ship.HAZELNUT)[0]
	await t.wait(0.5)
	# Asking for things that aren't so.
	yard.order(nut.id, "hang", {"on": ship.id})
	await t.wait(0.3)
	yard.order(ship.id, "hop", {"to": nut.id})
	await t.wait(0.3)
	t.check(nut.berth == Ship.Berth.FREE and ship.rider(me.id) >= 0, "nobody hangs it up from afar, or hops into one that swims free")
	yard.order(ship.id, "leave", {"by": "pool"})
	t.check(await t.until(func() -> bool: return ship.rider(me.id) < 0, 3.0), "out by the pool")
	me.teleport(nut.global_position + Vector3(1.6, -0.5, 1.2))
	me.oxygen = Save.tank_seconds()
	await t.wait(0.5)
	yard.order(nut.id, "board")
	t.check(await t.until(func() -> bool: return nut.crew[0] == me.id, 3.0), "into the Hazelnut")
	await t.wait(0.4)
	t.check(me.hands.prompt == "E  Hang it under Coconut", "close under the stern it can be hung up (%s)" % me.hands.prompt)
	await t.tap("interact")
	t.check(await t.until(func() -> bool: return nut.berth == Ship.Berth.HUNG and float(nut.slung.t) >= 1.0, 5.0), "and there it hangs")
	await t.wait(0.3)
	t._mark("nut_hung")
	var off := 0.0
	while not t._seen("ship_moved"):
		await t.get_tree().physics_frame
		off = maxf(off, nut.global_position.distance_to(ship.global_transform * CocoCradle.PLACE))
	t.check(off < 0.25 and not me.under and me.global_position.distance_to(nut.global_position) < 2.0, "on the guest's computer it never leaves its ropes (%.2f m)" % off)
	await t.tap("interact")
	t.check(await t.until(func() -> bool: return ship.rider(me.id) > 0 and me.deck.up, 3.0) and nut.rider(me.id) < 0, "up through the pool")
	await t.wait(0.4)
	t.check(not me.under and not me.swimming and me.deck.at.distance_to(CocoWalk.AT_POOL) < 0.4, "standing by it, dry (%v)" % me.deck.at)
	t._mark("guest_up")
	await t.wait(0.3)
	await t._feet(Vector3(0.0, FLOOR, -1.4))
	await t.wait(0.5)
	yard.order(ship.id, "hop", {"to": nut.id})
	await t.wait(0.5)
	t.check(ship.rider(me.id) > 0 and nut.crew[0] == 0, "not from the bow")
	# Fishing through the pool.
	me.hold("rod")
	await t._feet(Vector3(0.0, FLOOR, 0.95))
	await t.wait(0.4)
	t.check(await t.cast_to(0.6, 5.0) and me.angler.pool != null, "the guest casts into the pool")
	await t.until(func() -> bool: return me.hook.y < me.bobber.y - 4.9, 6.0)
	await t.wait(0.4)
	t._mark("guest_cast")
	var got := await t.fish_once(45.0)
	t.check(got == "caught", "and brings one up through it (%s)" % got)
	me.angler.cancel()
	t._mark("guest_fished")
	# The garden: from too far, for nothing, and then as it should be.
	var bed: Cabin.Room = ship.cabin.rooms.values().filter(func(r: Cabin.Room) -> bool: return r.kind == "planter")[0]
	var number := CocoThings.number(ship.id, bed.id)
	var before := Save.pack.duplicate()
	t.check(bed.data.plots[4].get("crop") == "tomato" and base.piece_of(number) != null, "the guest sees the ripe tomato")
	yard.order(ship.id, "leave", {"by": "pool"})
	await t.until(func() -> bool: return ship.rider(me.id) < 0, 3.0)
	for ask: Dictionary in [{"serial": 900, "action": "pick", "item": "", "slot": 1, "rev": 2}, {"serial": 901, "action": "pick", "item": "", "slot": 99, "rev": 2}, {"serial": 902, "action": 3, "item": "", "slot": 1, "rev": 2}]:
		base._request_use.rpc_id(1, number, "garden", ask)
		await t.wait(0.25)
	base._request_use.rpc_id(1, CocoThings.number(ship.id, 777), "garden", {"serial": 903, "action": "pick", "item": "", "slot": 1, "rev": 2})
	base.ask(number, "flower", {"flower": "daisy"})
	await t.wait(0.4)
	t.check(Save.pack == before and bed.data.plots[1].get("crop") == "carrot", "from outside, or with nonsense, nothing is picked")
	me.oxygen = Save.tank_seconds()
	me.teleport(ship.global_transform * Vector3(0, -4.0, 2.35))
	await t.wait(0.3)
	CocoHands.board(me, ship)
	t.check(await t.until(func() -> bool: return ship.rider(me.id) > 0 and me.deck.up, 3.0), "back in")
	await t.wait(0.4)
	me.hold("")
	var bed_now := base.piece_of(number)
	var words := await _at(_in_ship(Garden.at(bed_now, 4)), Vector3(-0.5, FLOOR, -0.4))
	t.check("ripe" in words, "at the bed (%s)" % words.replace("\n", ", "))
	await t.wait(0.4)
	await t.tap("interact")
	t.check(await t.until(func() -> bool: return Save.count("tomato") > int(before.get("tomato", 0)), 3.0), "E picks the tomatoes (%s)" % (said[-1] if said else ""))
	t._mark("guest_picked")
