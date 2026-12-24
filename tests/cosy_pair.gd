extends "res://tests/all_parts_pair.gd"
## Presents' neighbours, the night places and the Coconut with two players who do the same thing to
## the same thing at the same moment, one who leaves in the middle and comes back late, and a host
## who stops and starts again. Nothing may get lost or doubled, and both see the same.

const PIER := Vector3(0, Scenery.DECK, -40.0)
const SEA := Vector3(6, -9.0, -100)
const FULL := ["poppy", "honey_biscuit", "charm_star", "bluebell", "lemon", "sunflower", "chocolate", "charm_heart", "cherry", "daisy", "marshmallow"]
const THINGS := ["poppy", "tulip", "honey_biscuit", "charm_star", "bluebell", "lemon", "sunflower", "chocolate", "charm_heart", "cherry", "daisy", "marshmallow", "lavender"]
var here := {}                            # name -> piece id


func digest() -> Dictionary:
	var out := super()
	for p: Base.Piece in b.pieces.values():
		var data := {}
		for key: String in ["hung", "tune", "cups", "leaf", "present", "for", "for_name", "with", "ship", "title"]:
			if p.data.has(key):
				data[key] = p.data[key]
		out["cosy %d" % p.id] = "%s %s" % [p.kind, var_to_str(data).replace("\n", "")]
	for ship: Ship in world.shipyard.ships.values():
		var rooms := PackedStringArray()
		if ship.cabin != null:
			for room: Cabin.Room in ship.cabin.rooms.values():
				rooms.append("%d %s %.2f,%.2f %s %s" % [room.id, room.kind, room.pos.x, room.pos.z, room.data.get("hung", []), room.data.get("for_name", "")])
		out["aboard %d" % ship.id] = "%s berth %d on %s rooms %s jar %.1f" % [ship.kind, ship.berth, ship.slung.get("on", 0), rooms, ship.jar]
	return out


func add(name_: String, kind: String, at: Vector3, yaw := 0.0, data := {}) -> void:
	here[name_] = b._next_id
	b._add.rpc(b._next_id, kind, Vector3i.ZERO, 0, at, yaw, data, true)


func it(name_: String) -> Base.Piece:
	return b.pieces.get(here[name_])


func pack(items: Dictionary, hold := "") -> void:
	Save.pack = {}
	Save.give(items)
	if hold:
		me().hold_item(hold)
	else:
		me().rest_paws()


## Side by side in front of a thing, the host on the left.
func before(name_: String, up := 0.7, back := 1.45) -> void:
	var p := it(name_)
	me().stand_up()
	me().teleport(p.pos + Vector3(-0.45 if role == "host" else 0.45, 0.1, back))
	await wait(0.3)
	face(p.pos + Vector3.UP * up)
	await wait(0.2)


func flowers() -> int:
	return THINGS.reduce(func(sum: int, item: String) -> int: return sum + Save.count(item), 0)


## How many small things both have in their packs.
func both_have(name_: String) -> int:
	await wait(1.0)
	mark("%s_n_%s" % [name_, role], flowers())
	await seen_mark("%s_n_guest" % name_)
	await seen_mark("%s_n_host" % name_)
	return int(said("%s_n_guest" % name_)) + int(said("%s_n_host" % name_))


func on_tree(name_: String) -> int:
	return WinterTree.count(it(name_).data) if it(name_) != null else 0


# ------------------------------------------------------------------ what both do

func _both() -> void:
	# The last free branch.
	pack({"poppy" if role == "host" else "tulip": 1}, "poppy" if role == "host" else "tulip")
	await before("tree")
	check(me().hands.prompt.begins_with("LMB  Hang your"), "%s holds a flower by the tree: %s" % [role, me().hands.prompt])
	await together("hang")
	await tap("interact")
	var got := await both_have("hang")
	check(on_tree("tree") == 12 and got == 1, "one of two flowers hangs on the last branch, the other is back in its pack (%d on it, %d in packs)" % [on_tree("tree"), got])
	# The same thing off again.
	pack({})
	await before("tree", 0.55)
	check(me().hands.prompt.begins_with("E  Take the"), "empty paws take one off: %s" % me().hands.prompt)
	var list := WinterTree.hung(it("tree").data)
	await together("take")
	b.room_requests.send(b, it("tree").id, "gift_unhang", {"point": it("tree").pos + Vector3(0, 0.8, 0.4), "side": 3, "item": list[3]}, {})
	got = await both_have("take")
	check(on_tree("tree") == 11 and got == 1, "one of you gets it (%d on it, %d in packs)" % [on_tree("tree"), got])
	# One hangs something while the other takes the tree down.
	pack({"daisy": 1} if role == "guest" else {}, "daisy" if role == "guest" else "")
	await before("bare")
	var bare: int = here.bare
	await together("fell")
	if role == "host":
		b.take_down(bare)
	else:
		await tap("interact")
	got = await both_have("fell")
	check(on_tree("bare") + got == 1, "hung or not, the daisy is still there once (%d on the tree, %d in packs, tree there %s)" % [on_tree("bare"), got, b.pieces.has(bare)])
	# A chair for one, cushions for two.
	pack({})
	await before("chair", 0.8, 1.7)
	check(me().hands.prompt == "E  Sit", "the chair: %s" % me().hands.prompt)
	await together("chair")
	await tap("interact")
	await wait(1.2)
	mark("sat_" + role, [me().sitting, me().global_position])
	await seen_mark("sat_host")
	await seen_mark("sat_guest")
	check(int(said("sat_host")[0]) + int(said("sat_guest")[0]) == 1, "one sits in the hanging chair (%s, %s)" % [said("sat_host"), said("sat_guest")])
	await together("up_again")
	me().stand_up()
	await wait(0.4)
	await before("nest", 0.4, 1.9)
	await together("nest")
	await tap("interact")
	await wait(1.6)
	mark("lies_" + role, [me().sitting, me().global_position])
	await seen_mark("lies_host")
	await seen_mark("lies_guest")
	var one: Array = said("lies_host")
	var two: Array = said("lies_guest")
	check(one[0] and two[0] and (one[1] as Vector3).distance_to(two[1]) > 0.8, "both have a place in the cushions (%s, %s)" % [one, two])
	await together("up_too")
	me().stand_up()
	await wait(0.4)
	# The last cup, and the needle.
	Save.buffs.erase("warm")
	await before("tea")
	check(me().hands.prompt.begins_with("E  Pour a warm cup"), "the kettle: %s" % me().hands.prompt.replace("\n", " / "))
	await together("tea")
	await tap("interact")
	await wait(1.0)
	mark("warm_" + role, float(Save.buffs.get("warm", 0.0)) > 0.0)
	await seen_mark("warm_host")
	await seen_mark("warm_guest")
	check(int(said("warm_host")) + int(said("warm_guest")) == 1 and int(it("tea").data.cups) == 0, "one drinks the last cup (%s, %s, %d left)" % [said("warm_host"), said("warm_guest"), it("tea").data.cups])
	await before("record", 0.5)
	await together("record")
	await tap("interact")
	await wait(1.2)
	check(CosyCorner.playing(it("record").data) in [1, 2], "both start the record at once: one plays (%d)" % CosyCorner.playing(it("record").data))
	check(absf(world.together.gifts._music.get_playback_position() - CosyCorner.needle(it("record").data)) < 0.6, "and the needle is where it should be")
	await compare("cosy")
	await _night()
	await _ships()


## A round at the first night place, side by side on the stone.
func _night() -> void:
	await together("night")
	if role == "host":
		world.clock._set_now.rpc(NightPlaces.high_at(Clock.day(), 1, NightPlaces.HIGH.x - 0.04))
	pack({})
	var stone := world.nights.spot(0) + world.nights.seat(0).origin
	me().oxygen = Save.tank_seconds()
	me().teleport(stone + Vector3.UP * 0.9)
	await wait(0.4)
	world.nights.sit(me(), 0)
	await wait(0.8)
	mark("stone_" + role, [me().sitting, me().global_position])
	await seen_mark("stone_host")
	await seen_mark("stone_guest")
	check(said("stone_host")[0] and said("stone_guest")[0], "both sit on the stone")
	check(await until(func() -> bool: return Save.count("night_card_snow") == 1, 40.0), "each gets a card of it")
	await wait(1.0)
	check(Save.count("night_card_snow") == 1 and me().sitting, "one each, and still sitting there")
	check(Together.where(other()).distance_to(me().global_position) > 0.8, "each on a side of the stone (%.2f m)" % Together.where(other()).distance_to(me().global_position))
	me().stand_up()
	await wait(0.2)


# ------------------------------------------------------------------ the Coconut and the Hazelnut

func coco() -> Ship:
	for ship: Ship in world.shipyard.ships.values():
		if ship.kind == Ship.COCONUT:
			return ship
	return null


func nut() -> Ship:
	for ship: Ship in world.shipyard.ships.values():
		if ship.kind == Ship.HAZELNUT:
			return ship
	return null


func _ships() -> void:
	var yard := world.shipyard
	if role == "host":
		var ship := yard._new_ship(yard._next_id, SEA, 0.0, Ship.COCONUT)
		ship.diving = true
		ship.jar = 0.5
		ship.cabin.add(WinterTree.KIND, GiftsAboard.OPEN, Vector3(1.5, CocoHull.FLOOR, -0.62), 0.3, {"hung": ["poppy", "", "lemon"]})
		var small := yard._new_ship(yard._next_id, SEA + Vector3(0.6, -2.0, 6.6), 0.0, Ship.HAZELNUT)
		small.diving = true
		small.title = "Pip"
		yard._publish(ship)
		yard._publish(small)
		mark("ships")
	await seen_mark("ships")
	check(await until(func() -> bool: return coco() != null and nut() != null, 10.0), "both ships are there")
	me().oxygen = Save.tank_seconds()
	me().teleport(coco().global_transform * Vector3(0, -3.6, 2.35) if role == "host" else nut().global_position + Vector3(1.5, 0.2, 1.0))
	await wait(0.4)
	if role == "host":
		CocoHands.board(me(), coco())
		check(await until(func() -> bool: return coco().rider(me().id) >= 0, 4.0), "Hazel is aboard")
		await wait(0.4)
		me().take_bench(coco(), 0)
		check(await until(func() -> bool: return coco().crew[0] == me().id and not me().deck.up, 4.0), "and steers")
	else:
		yard.order(nut().id, "board")
		check(await until(func() -> bool: return nut().crew[0] == me().id, 4.0), "Moss sits in the Hazelnut")
	await wait(0.5)
	# It sails off in the moment it's hung up.
	await together("hook")
	if role == "host":
		press("forward")
		await wait(5.0)
		press("forward", false)
	else:
		check(CocoCradle.words(nut(), true).begins_with("E  Hang it"), "close enough: %s" % CocoCradle.words(nut(), true))
		await tap("interact")
		await wait(5.0)
	await wait(1.0)
	var gap := nut().global_position.distance_to(coco().global_transform * CocoCradle.PLACE)
	check(nut().berth == Ship.Berth.HUNG and gap < 0.4 and nut().rider(world.players[1].id if role == "guest" and false else (me().id if role == "guest" else other().id)) == 0, "it hangs there with Moss in it, and came along (%.2f m off, %.1f m on)" % [gap, coco().global_position.distance_to(SEA)])
	await compare("hung")
	# Both to the pool, and both into its one seat.
	if role == "guest":
		await tap("interact")
		check(await until(func() -> bool: return coco().rider(me().id) >= 0, 4.0), "Moss comes up through the pool")
	else:
		await tap("interact")
		await wait(0.3)
	check(await until(func() -> bool: return me().deck.up, 3.0), "on their feet")
	me().deck.at = Vector3(CocoHull.POOL.x + (0.9 if role == "host" else -0.9), CocoHull.FLOOR, CocoHull.POOL.y - 0.9)
	await wait(0.6)
	await together("seat_below")
	world.shipyard.order(coco().id, "hop", {"to": nut().id})
	await wait(1.5)
	mark("below_" + role, nut().rider(me().id) == 0)
	await seen_mark("below_host")
	await seen_mark("below_guest")
	check(int(said("below_host")) + int(said("below_guest")) == 1 and (nut().rider(me().id) == 0) != (coco().rider(me().id) >= 0), "one slips into the Hazelnut, the other stays by the pool")
	await together("back_up")
	if nut().rider(me().id) == 0:
		await tap("interact")
		await until(func() -> bool: return coco().rider(me().id) >= 0, 4.0)
	await wait(0.6)
	check(coco().rider(me().id) >= 0, "both are up again")
	# One dives out while the ship sets off.
	if role == "host":
		me().take_bench(coco(), 0)
		await until(func() -> bool: return coco().crew[0] == me().id and not me().deck.up, 4.0)
	else:
		me().oxygen = Save.tank_seconds()
		me().deck.at = Vector3(CocoHull.POOL.x - 0.9, CocoHull.FLOOR, CocoHull.POOL.y - 0.9)
	await wait(0.6)
	await together("dive")
	if role == "host":
		press("forward")
		press("sprint")
		await wait(4.0)
		let_go()
	else:
		await wait(0.8)
		for i in 5:
			face(coco().to_global(Vector3(CocoHull.POOL.x, CocoHull.FLOOR, CocoHull.POOL.y)))
			await get_tree().physics_frame
			await tap("interact")
			await wait(0.7)
			if coco().rider(me().id) < 0:
				break
		say("dived out: %s, in the husk %.2f, note '%s'" % [coco().rider(me().id) < 0, CocoHull.gap(coco(), me().eye()), main.hud._note.text])
		var out := coco().rider(me().id) < 0
		check(out and CocoHull.gap(coco(), me().eye()) > 0.0 and me().swimming or not out and me().deck.up and not me().under, "Moss is out in the water or still dry inside, never in between")
	mark("dived_" + role)
	await seen_mark("dived_host")
	await seen_mark("dived_guest")


# ------------------------------------------------------------------ the host

func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT), "max_players": 4, "rules": {"free_ideas": true, "scary": false, "hunger": 0.0, "thirst": 0.0, "rain": 0}}) == "", "host starts")
	await wait(0.5)
	calm()
	Clock.now = Clock.DAY * 3.12
	add("tree", WinterTree.KIND, PIER, 0.0, {"hung": FULL.duplicate() + [""]})
	add("bare", WinterTree.KIND, PIER + Vector3(0, 0, -3))
	add("chair", CosyCorner.CHAIR, PIER + Vector3(0, 0, -6))
	add("nest", CosyCorner.NEST, PIER + Vector3(0, 0, -9))
	add("tea", CosyCorner.TEA, PIER + Vector3(0, 0, -12), 0.0, {"cups": 1, "leaf": "daisy"})
	add("record", CosyCorner.RECORDS, PIER + Vector3(0, 0, -15))
	add("lamp", "lamp", PIER + Vector3(1.0, 0, 3))
	add("stool", "stool", PIER + Vector3(-1.0, 0, 3))
	await wait(0.3)
	mark("world", here)
	await until(func() -> bool: return Net.roster.size() == 2, 60.0)
	await seen_mark("guest_in")
	await compare("joined")
	await _both()
	# Moss goes, sat in the one that hangs below.
	check(await seen_mark("in_the_nut"), "Moss sits below")
	await wait(0.5)
	check(await until(func() -> bool: return Net.roster.size() == 1, 20.0), "Moss leaves, sitting in the Hazelnut")
	check(await until(func() -> bool: return nut() != null and not nut().occupied() and nut().berth == Ship.Berth.HUNG, 4.0), "its seat is free and it still hangs there")
	mark("left_1")
	var before_ := digest()
	check(world.save_world(), "saved")
	Save.store()
	Net.leave()
	await wait(1.0)
	check(Net.host({"port": coop_port(PORT), "max_players": 4, "rules": {"free_ideas": true, "scary": false, "hunger": 0.0, "thirst": 0.0, "rain": 0}}) == "", "host starts again")
	await wait(1.0)
	calm()
	var after := digest()
	for key: String in after:
		if key.begins_with("ship"):
			before_[key] = after[key]                # nobody sits in it any more
	same(before_, after, "after a restart")
	check(Save.nights.seen.has("snow") and Save.count("night_card_snow") == 1, "Hazel still has her card")
	mark("world_2")
	check(await until(func() -> bool: return Net.roster.size() == 2, 60.0), "Moss is back")
	await seen_mark("guest_in_2")
	await compare("again")
	mark("done")
	await seen_mark("guest_done", 20.0)


# ------------------------------------------------------------------ the guest

func _guest() -> void:
	Save.player_name = "Moss"
	await seen_mark("world", 90.0)
	here = said("world")
	if not await _join(""):
		return
	await compare("joined")
	await _both()
	var had := Save.pack.duplicate()
	me().oxygen = Save.tank_seconds()
	if nut().rider(me().id) < 0:
		if coco().rider(me().id) >= 0:
			me().deck.at = CocoWalk.AT_POOL
			await wait(0.5)
			world.shipyard.order(coco().id, "hop", {"to": nut().id})
		else:
			me().teleport(coco().global_transform * Vector3(0, -3.8, 2.35))
			await wait(0.4)
			CocoHands.board(me(), coco())
			await until(func() -> bool: return coco().rider(me().id) >= 0, 4.0)
			await wait(0.5)
			world.shipyard.order(coco().id, "hop", {"to": nut().id})
	check(await until(func() -> bool: return nut().rider(me().id) == 0, 5.0), "Moss sits in the one below")
	mark("in_the_nut")
	await wait(1.0)
	Net.leave()
	await wait(0.6)
	check(Save.pack == had, "leaving there costs nothing")
	await seen_mark("world_2", 60.0)
	if not await _join("_2"):
		return
	check(Save.pack == had, "and coming back neither (%s)" % [Save.pack])
	await compare("again")
	mark("guest_done")
	await seen_mark("done", 20.0)
