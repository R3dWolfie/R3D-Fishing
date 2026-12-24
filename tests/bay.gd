extends Bot
## tools/test.sh bay: the pier fills up, the lamp keeps the bay awake, everybody asks for the same
## fish, and islanders come to eat one at a time. Alone, or with --coop a host and a guest.

const PORT := 24987
const Fixture := preload("res://tests/cafe_fixture.gd")
const PARTS := ["words", "deeds", "first_day", "first_boat", "first_lamps", "third", "nobody_there", "evening", "tea", "built_over", "last_lights", "neighbours", "festivals", "speed", "saved", "lamp", "one_fish", "islanders"]

var bay: Bay
var cafe: Cafe
var sync := ""
var only := ""                     # --part=lamp,one_fish runs just those
var told: Array[String] = []


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
		if arg.begins_with("--part="):
			only = arg.trim_prefix("--part=")
	await start()
	bay = world.bay
	cafe = world.cafe
	bay.told.connect(func(line: String) -> void: told.append(line))
	match role:
		"host": await _host()
		"guest": await _guest()
		"visitor": await _visitor()
		_: await _solo()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _mark(name_: String) -> void:
	FileAccess.open(sync.path_join(name_), FileAccess.WRITE).store_8(1)


func _until_mark(name_: String, seconds := 40.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(sync.path_join(name_)), seconds)


func _calm() -> void:
	world.lurker.set_physics_process(false)
	Controls.set_menu_open(false)


func _clock(part: float, day := 0) -> void:
	Clock.now = (floorf(Clock.now / Clock.DAY) + part if day == 0 else day - 1 + part) * Clock.DAY


func _put(kind: String, at: Vector3, yaw := 0.0, data := {}, cell := Vector3i.ZERO, dir := 0) -> Base.Piece:
	var b := world.base
	var id := b._next_id
	b._add.rpc(id, kind, cell, dir, at, yaw, data, false)
	return b.pieces[id]


func _clear() -> void:
	for id: int in world.base.pieces.keys():
		world.base._remove.rpc(id)


## A restaurant's book without the restaurant, so the bay has something to count.
func _hearts(hearts: float, served := 1) -> void:
	if cafe.away.is_empty():
		cafe.away.append(Cafe.fresh())
	cafe.away[0].hearts = hearts
	cafe.away[0].served = served


func _stand(at: Vector3, look := Vector3.INF) -> void:
	me().sitting = false
	me().teleport(at)
	if look.is_finite():
		face(look)
	await wait(0.2)


func _solo() -> void:
	Save.player_name = "Clover"
	Net.play_solo()
	await wait(0.4)
	_calm()
	world.neighbours.visits.set_process(false)
	for part: String in PARTS:
		if only.is_empty() or part in only.split(","):
			await call("_" + part)


# ------------------------------------------------------------------ what counts

func _words() -> void:
	var long: Array = []
	for line: String in BayWords.spoken():
		for who: String in ["oskar", "juno", "barnaby", "minnow", "pip", "cosmo"]:
			if Talk.phrase(line, CafePeople.look(who)).skimmed:
				long.append(line)
				break
	check(long.is_empty(), "%d lines fit in one breath %s" % [BayWords.spoken().size(), ", ".join(PackedStringArray(long))])
	check(BayWords.spoken().all(func(line: String) -> bool: return not "!" in line) and BayWords.NEWS.size() == BayDeeds.LAST + 1, "nobody shouts, and every step has its line")
	var wide := BayWords.NEWS.map(func(line: String) -> float: return UiKit.FONT.get_string_size(line.replace("%s", "Barnaby"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x)
	check(wide.max() < 520.0, "the longest one is %d wide at the side of the screen" % int(wide.max()))
	check(BayWords.SITS.keys().all(func(who: String) -> bool: return CafePeople.TRAVELLERS.has(who)) and BayWords.SITS.size() == CafePeople.TRAVELLERS.size(), "every traveller has something of their own to say")


func _deeds() -> void:
	check(BayDeeds.points(world) == 0 and BayDeeds.step_for(0) == 0, "a new world starts with nothing: %s" % BayDeeds.parts(world))
	var last := 0
	var up := true
	for sum in 41:
		var step := BayDeeds.step_for(sum)
		up = up and step >= last and step <= last + 1
		last = step
	check(up and last == BayDeeds.LAST, "more never means less, and no step is jumped")
	# The best restaurant counts, not all of them together.
	var kept := cafe.away.duplicate()
	for i in 3:
		var rec := Cafe.fresh()
		rec.hearts = 25.0
		rec.served = 10
		cafe.away.append(rec)
	check(BayDeeds.points(world) == 2, "three small restaurants count as one")
	cafe.away = kept
	# Only fishing counts too: a hundred fish of six kinds bring the first lanterns.
	var records := world.contest.records.duplicate()
	for kind: String in FishDB.ids().slice(0, 6):
		world.contest.records[kind] = {"name": "Hazel", "kg": 1.0}
	bay.fish = 100
	check(BayDeeds.step_for(BayDeeds.points(world)) == 2, "somebody who only fishes gets lanterns: %s" % BayDeeds.parts(world))
	check(int(bay.save_state().fish) == 100, "and the count is kept with the world")
	bay.fish = 0
	world.contest.records = records
	# Where somebody gets to who mostly likes one thing, with the little that comes along by itself:
	# shells and guests, people who moved in, pieces, ships, the lamp, animals, kinds of fish, islanders.
	var ways := {
		"a cook": [9, 4, 3, 2, 1, 2, 3, 3], "a builder": [1, 8, 6, 5, 0, 3, 2, 1], "a diver": [1, 2, 3, 5, 7, 1, 5, 3], "everybody": [9, 8, 6, 5, 7, 3, 5, 3]}
	for who: String in ways:
		var sum := 0
		for n: int in ways[who]:
			sum += n
		check(BayDeeds.step_for(sum) == BayDeeds.LAST, "%s gets to step %d with %d points" % [who, BayDeeds.step_for(sum), sum])


# ------------------------------------------------------------------ the steps, one after the other

func _first_day() -> void:
	_clock(0.2)
	await _stand(Vector3(0, 1.4, -36), Vector3(-4, 0.5, -54))
	await wait(1.0)
	check(bay.step == 0 and not world.scenery._moored.visible and not world.scenery._mooring.visible, "on the first day no boat lies at the pier")
	check(bay.gulls() == 1 and bay.hung == 0 and bay.night_boats() == 0 and bay.folk.crew.is_empty(), "one gull, no lanterns and nobody around")
	check(bay.hands(me()).is_empty() and told.is_empty(), "and not a word about it")


func _first_boat() -> void:
	_hearts(3.0)
	bay._wait = 0.0
	check(await until(func() -> bool: return bay.step == 1 and bay.folk.crew.has("rower"), 12.0), "after the first guest somebody rows in")
	await wait(0.6)
	var rower: NeighbourActor = bay.folk.actors.rower
	check(rower.plan.job == NeighbourPose.BOAT and not world.scenery._moored.visible and rower.position.distance_to(Scenery.BOAT_AT) > 20.0, "from out at sea, %d m" % int(rower.position.distance_to(Scenery.BOAT_AT)))
	check(bay.view._rig.which == 0 and bay.view._rig.root.position.distance_to(rower.position) < 1.2, "in the boat that is going to stay")
	check(told.is_empty(), "nothing is said before it's there")
	check(await until(func() -> bool: return bay.boats == 1, 40.0), "it ties up")
	await wait(0.6)
	check(world.scenery._moored.visible and world.scenery._mooring.visible and bay.view._rig.is_empty(), "and lies at its rope")
	check(told == ["Somebody left their boat here"], "one short line: %s" % ", ".join(PackedStringArray(told)))
	check(await until(func() -> bool: return not bay.folk.crew.has("rower"), 120.0), "whoever it was goes to the shop and off")
	check(world.scenery._moored.visible and bay.step == 1 and bay.gulls() == 3, "the boat stays, and two more gulls came")


func _first_lamps() -> void:
	told.clear()
	_hearts(25.0, 130)
	world.goal.have[0] = true
	bay._wait = 0.0
	await _stand(Vector3(-0.8, 1.4, -44), Vector3(0, 1.5, -30))
	check(await until(func() -> bool: return bay.step == 2 and bay.folk.crew.has("lamps"), 12.0), "two shells, some guests and a piece of the lens: step 2")
	check(bay.folk.crew.lamps.who == "wisp", "Wisp lights lamps for a living")
	check(await until(func() -> bool: return int(bay.folk.crew.get("lamps", {}).get("lamp", -1)) == 0, 60.0), "she walks out with her ladder")
	await wait(2.5)
	var actor: NeighbourActor = bay.folk.actors.lamps
	check(actor.position.y > Scenery.DECK + 0.8 and bay.view._in_paws.visible and bay.view._ladder.visible, "and climbs it (%.2f m up)" % (actor.position.y - Scenery.DECK))
	check(await until(func() -> bool: return bay.hung == 1, 10.0) and told.is_empty(), "one lantern is up")
	await wait(1.0)
	check(bay.view._poles.multimesh.instance_count == 1 and bay.view._lanterns.multimesh.instance_count == 1, "with its post")
	check(await until(func() -> bool: return bay.hung == 3, 60.0), "then the other two")
	check(await until(func() -> bool: return told.size() == 1, 10.0) and told[0] == "Wisp put lanterns on the first posts", "and that's all that is said: %s" % ", ".join(PackedStringArray(told)))
	check(await until(func() -> bool: return not bay.folk.crew.has("lamps"), 120.0), "she takes the ladder home")
	# The board stands at the first post on one side: the lantern is on the other.
	check(bay.lamp_side(0) == -signf(world.contest.board.position.x), "no lantern hangs in the notice board")


func _third() -> void:
	told.clear()
	world.goal.have[1] = true
	_hearts(245.0, 400)
	for i in 5:
		world.contest.records["kind%d" % i] = {"name": "Moss", "kg": 1.0}
	bay._wait = 0.0
	_clock(0.2)
	check(await until(func() -> bool: return bay.step == 3, 12.0) and bay.folk.crew.has("rower"), "step 3 brings a second boat")
	check(await until(func() -> bool: return bay.boats == 2, 50.0), "it slides up on the sand")
	await wait(0.6)
	var at := bay.beach_at().origin
	check(bay.view._beach != null and absf(at.y - world.terrain.height(at.x, at.z)) < 0.45, "and lies there")
	check(await until(func() -> bool: return bay.hung == 5 and not bay.folk.crew.has("lamps"), 200.0), "lanterns half way down the pier")
	check(told == ["The market boat has its own place at the pier now"], "one line again: %s" % ", ".join(PackedStringArray(told)))
	check(not bay.market_berth().is_empty(), "the market boat has its own place")
	var mark := Vector3(Bay.POST + 0.05, Scenery.DECK + 0.66, Bay.MARKET.land.z + BayLooks.MARK_Z)
	await _stand(Vector3(0.2, 1.4, mark.z), mark)
	check(me().hands.prompt == BayWords.BERTH, "and its board says so (%s)" % me().hands.prompt)
	_clock(0.2)
	cafe.stock.market.day = 0
	check(bay.keeps_berth(Bay.MARKET.dock) and not cafe.guests._berth_free(Bay.MARKET.dock) and cafe.guests._berth_free(Bay.MARKET.dock, true), "guests leave it alone in the morning")
	_clock(0.5)
	check(not bay.keeps_berth(Bay.MARKET.dock), "but not in the afternoon")
	# No restaurant here at all: it comes for whoever is there.
	_put("stool", Vector3(0, world.terrain.height(0, -14), -14))
	cafe.away.clear()
	cafe.places.clear()
	_clock(0.06, Clock.day() + 1)
	check(await until(func() -> bool: return cafe.stock.boat.get("phase", "") == "moored", 60.0), "in the morning the market boat comes, restaurant or not")
	check((cafe.stock.boat.dock as Vector3).distance_to(Bay.MARKET.dock) < 1.0 and cafe.stock.boat.goods.size() >= 4, "to its own place, with %d things" % cafe.stock.boat.goods.size())
	await _stand(Vector3(1.1, 1.4, Bay.MARKET.land.z))
	Save.money = 200
	var good := StockLooks.good_at(cafe.stock.boat, 0)
	face(good)
	await wait(0.3)
	check(me().hands.prompt.begins_with("E  Buy"), "it sells to anybody (%s)" % me().hands.prompt.get_slice("\n", 0))
	var item: String = cafe.stock.boat.goods[0].item
	await tap("interact")
	check(await until(func() -> bool: return Save.count(item) > 0, 3.0) and Save.money < 200, "one %s for $%d" % [Items.name_of(item).to_lower(), 200 - Save.money])
	_clock(0.5)
	await until(func() -> bool: return cafe.stock.boat.is_empty(), 60.0)
	check(cafe.stock.boat.is_empty(), "and at noon it leaves")
	_clear()


## What's done while nobody is at the pier isn't told in twenty lines afterwards.
func _nobody_there() -> void:
	told.clear()
	await _stand(Vector3(-289, world.terrain.height(-289, -44) + 0.4, -44))
	_hearts(500.0, 800)
	world.goal.have = [true, true, true, true]
	world.goal.burning = true
	bay._wait = 0.0
	for i in 18:
		world.contest.records["kind%d" % i] = {"name": "Moss", "kg": 1.0}
	await wait(5.0)
	check(bay.step == 3 and bay.earned == 5 and told.is_empty(), "with nobody at the pier nothing goes on, whatever you've done (step %d, %d earned)" % [bay.step, bay.earned])
	_clock(0.3)
	await _stand(Vector3(0, 1.4, -36))
	check(await until(func() -> bool: return bay.step == 5, 12.0) and bay.hung == Bay.LAMPS.size(), "back at the pier the last step happens, the ones before it are just there")
	check(not bay.stall_up and told.is_empty(), "no stall yet")
	check(await until(func() -> bool: return bay.stall_up, 110.0) and bay.folk.crew.tea.who == "sol", "Sol comes over the beach and puts one up")
	await wait(1.0)
	check(told == ["There's hot tea by the pier in the evening"], "with one line: %s" % ", ".join(PackedStringArray(told)))
	# Taking things away again changes nothing.
	world.contest.records.clear()
	world.goal._apply([false, false, false, false], false)
	cafe.away.clear()
	await wait(5.0)
	check(bay.step == 5 and bay.earned == 5, "it never goes back")


## For a part that is run by itself.
func _to_five() -> void:
	if bay.step < 5:
		bay.earned = 5
		bay.step = 5
		bay._places()
		bay._settle()
		bay.publish()


func _evening() -> void:
	_to_five()
	_clock(0.40)
	await wait(8.0)
	check(bay.folk.crew.has("angler") and not bay.folk.crew.keys().any(func(s: String) -> bool: return s.begins_with("sit")), "by day somebody fishes off the end, and nobody sits about yet")
	check(bay.folk.crew.angler.who == "pike", "Pike, who fishes from piers")
	_clock(0.66)
	check(await until(func() -> bool: return bay.folk.crew.keys().filter(func(s: String) -> bool: return s.begins_with("sit") and bay.folk.crew[s].phase == "there").size() >= 4, 120.0), "in the evening people sit on the edge")
	var right := true
	for slot: String in BayFolk.SEATS:
		if bay.folk.crew.has(slot):
			var actor: NeighbourActor = bay.folk.actors[slot]
			right = right and absf(absf(actor.position.x) - Scenery.PIER_HALF) < 0.3 and absf(actor.position.y - Scenery.DECK) < 0.1 and actor.critter.sitting
			right = right and signf(-actor.global_basis.z.x) == signf(actor.position.x)
	check(right, "with their feet over the water")
	var names := {}
	for row: Dictionary in bay.folk.crew.values():
		names[row.who] = true
	check(names.size() == bay.folk.crew.size(), "nobody is there twice: %s" % ", ".join(PackedStringArray(names.keys())))
	check(names.keys().all(func(who: String) -> bool: return not cafe.guests._somebody(Cafe.fresh()) == who), "and none of them turns up at a table meanwhile")
	var sat: NeighbourActor = bay.folk.actors[bay.folk.crew.keys().filter(func(s: String) -> bool: return s.begins_with("sit"))[0]]
	await _stand(sat.position + Vector3(-signf(sat.position.x) * 1.4, 0.1, 0.4), sat.position + Vector3.UP * 0.55)
	check(me().hands.prompt == "E  Talk to %s" % CafePeople.name_of(sat.who), "you can talk to them (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return sat.speech.bubble != null and sat.speech.bubble.visible, 3.0), "and %s says something" % CafePeople.name_of(sat.who))
	# Boats out in the dark.
	_clock(0.76)
	await wait(1.0)
	var out := range(bay.night_boats()).map(func(i: int) -> Vector3: return bay.view.night_boat(i))
	check(out.size() == 4 and out.all(func(at: Vector3) -> bool: return at.y > 0.98 and Vector2(at.x, at.z).distance_to(Vector2(0, -61)) > 40.0 and world.terrain.height(at.x, at.z) < -3.0), "four boats fish out in the bay, over deep water")
	check(bay.view._lights.filter(func(l: OmniLight3D) -> bool: return l.visible).size() == Bay.ROWS.size(), "and the lanterns are lit")
	_clock(0.80)
	check(await until(func() -> bool: return bay.folk.crew.is_empty(), 90.0), "then everybody goes home")
	_clock(0.99)
	await wait(0.3)
	check(range(4).all(func(i: int) -> bool: return bay.view.night_boat(i).y < 0.35), "and the boats row off before it's light")


func _tea() -> void:
	_to_five()
	_clock(0.60, Clock.day() + 1)
	await _stand(Vector3(0.4, 1.0, -27.0))
	check(await until(func() -> bool: return bay.folk.pours(), 90.0) and bay.folk.crew.tea.who == "sol", "Sol pours tea by the pier")
	var at := bay.stall_spot()
	var before := at * Vector3(0, 0, 1.9)
	before.y = world.terrain.height(before.x, before.z) + 0.1
	await _stand(before, at.origin + Vector3.UP * 0.95)
	check(me().hands.prompt == BayWords.TAKE_TEA, "%s" % me().hands.prompt)
	var cup: String = Bay.TEA.keys()[0]
	Save.pack.erase(cup)
	await tap("interact")
	check(await until(func() -> bool: return Save.count(cup) == 1, 3.0), "a cup of honey lemon tea")
	await wait(0.8)
	bay._rates.clear()                           # that one is in real seconds, and here they fly by
	await tap("interact")
	var no := await until(func() -> bool: return bay.folk.actors.tea.speech._page_of.values().any(func(page: String) -> bool: return BayWords.TEA_AGAIN.begins_with(page)), 6.0)
	check(Save.count(cup) == 1 and no, "one each, and Sol says so")
	_clock(0.60, Clock.day() + 1)
	await wait(1.0)
	await until(func() -> bool: return bay.folk.pours(), 90.0)
	await _stand(before, at.origin + Vector3.UP * 0.95)
	bay._rates.clear()
	await tap("interact")
	check(await until(func() -> bool: return Save.count(cup) == 2, 3.0), "and another the next evening")
	# In the rain nobody sits about.
	var at_ := floorf(Clock.now / Clock.DAY) + 1.0
	while Weather.intensity(at_ * Clock.DAY) < 0.5 or fposmod(at_, 1.0) < 0.62 or fposmod(at_, 1.0) > 0.72:
		at_ += 0.01
	await _stand(Vector3(0, 1.4, -36))
	Clock.now = (at_ - 0.3) * Clock.DAY
	await wait(0.5)
	Clock.now = at_ * Clock.DAY
	await wait(3.0)
	check(world.weather.is_raining() and not bay.folk.crew.values().any(func(r: Dictionary) -> bool: return r.phase in ["coming", "there"]), "on day %d it rains: nobody sits on the pier and the stall is empty" % Clock.day())


# ------------------------------------------------------------------ what others have built goes first

func _built_over() -> void:
	_to_five()
	_clock(0.3)
	bay.folk.reset()
	await wait(0.8)
	check(range(Bay.LAMPS.size()).all(bay.lamp_fits), "on a bare pier every lamp post fits")
	# A room on the pier and a deck beside it.
	var c := NeighbourRoom.cell_at(Vector3(0, 1.5, Bay.ROWS[3]))
	_put("wall", Vector3.ZERO, 0.0, {}, c, 0)
	_put("wall", Vector3.ZERO, 0.0, {}, c, 2)
	world.neighbours.rooms.index()
	var gone := range(Bay.LAMPS.size()).filter(func(n: int) -> bool: return not bay.lamp_fits(n))
	check(gone.size() >= 1 and gone.all(func(n: int) -> bool: return Bay.LAMPS[n][1] == 3), "where somebody built a wall there's no lamp post in it (%s)" % str(gone))
	await wait(1.0)
	check(bay.view._poles.multimesh.instance_count == Bay.LAMPS.size() - gone.size(), "and none is drawn")
	_put("floor", Vector3.ZERO, 0.0, {}, NeighbourRoom.cell_at(Vector3(3.0, 1.5, Bay.MARKET.land.z)), 0)
	check(bay.market_berth().is_empty(), "a deck where the market boat lies: it ties up where guests do, as before")
	check(bay.moor == 0, "the first boat lies where it always did")
	_put("boat_dock", Vector3.ZERO, 0.0, {}, NeighbourRoom.cell_at(Vector3(-3.0, 1.5, -54)), 2)
	await wait(2.6)
	check(bay.moor > 0 and bay.moored_at().x > 0.0 and world.scenery._moored.position.distance_to(bay.moored_at()) < 1.5, "a dock there: the boat ties up on the other side (%d)" % bay.moor)
	var seat: Array = BayFolk.SEATS.sit0
	var spot: Dictionary = bay.folk._spot("sit0")
	check(bay.folk._free(spot), "a free place on the edge")
	_put("floor", Vector3.ZERO, 0.0, {}, NeighbourRoom.cell_at(Vector3(3.0 * seat[1], 1.5, seat[2])), 0)
	check(not bay.folk._free(spot), "isn't one any more with a deck in front of it")
	var sand: Vector3 = Bay.BEACH[0]
	var was := bay.beach
	_put("planter", Vector3(sand.x, world.terrain.height(sand.x, -28.6), -28.9))
	await wait(3.0)
	check(was == 0 and bay.beach != 0 and bay.view._beach.position.distance_to(Vector3(sand.x, 0, sand.y)) > 3.0, "a garden bed on the beach: the boat lies somewhere else")
	_clear()
	await wait(3.0)
	check(bay.beach == 0 and bay.view._poles.multimesh.instance_count == Bay.LAMPS.size(), "and all of it comes back when the place is free")
	# A player on the edge keeps their place.
	await _stand(Vector3(1.3, 1.4, seat[2]))
	check(not bay.folk._free(spot), "nobody sits down where you are")
	# A gull on a post flies up when somebody comes close, and sits down again later.
	_clock(0.3)
	await _stand(Vector3(0, 1.4, -34))
	await wait(1.0)
	var gull := bay.view._gulls[0]
	var perch := bay.view._perch[0]
	check(gull.visible and gull.position.distance_to(perch) < 0.1, "a gull sits by the pier")
	await _stand(perch + Vector3(0.8, 0.2, 0.8))
	await wait(1.0)
	check(gull.position.y > perch.y + 0.8 or not gull.visible, "and flies up when you come")
	check(bay.view._lights.all(func(l: OmniLight3D) -> bool: return not l.shadow_enabled), "the lanterns throw no shadows, that would cost too much")
	var solid := bay.find_children("*", "CollisionObject3D", true, false).filter(func(n: Node) -> bool: return n.get_parent() != null and not n is Area3D)
	check(solid.is_empty(), "and nothing here is solid: not a single wall or body in all of it (%d)" % solid.size())


func _last_lights() -> void:
	bay.folk.reset()
	told.clear()
	bay.step = 5
	bay._settle()
	bay.publish()
	bay.earned = 6
	bay._wait = 0.0
	_clock(0.55)
	await _stand(Vector3(0.8, 1.4, -36), Vector3(0, 1.4, -50))
	check(await until(func() -> bool: return bay.step == 6 and bay.folk.crew.has("lamps"), 12.0), "the last step: Wisp comes once more")
	check(bay.strung == 0 and told.is_empty(), "with everything that was left in the box")
	check(await until(func() -> bool: return bay.strung == 3, 120.0), "behind her the lights go up from post to post")
	check(await until(func() -> bool: return bay.strung == Bay.ROWS.size() and told.size() == 1, 60.0) and told[0] == "Wisp put up all the lights that were left", "all the way to the end: %s" % ", ".join(PackedStringArray(told)))
	check(await until(func() -> bool: return not bay.folk.crew.has("lamps"), 120.0), "and she goes home")


## Whoever lives here comes first: Pike to fish, and in the evening one or two from the fire.
func _neighbours() -> void:
	_to_five()
	bay.folk.reset()
	_clear()
	await wait(0.4)
	var f := Fixture.new()
	var rooms: Array = [f.room(Vector3i(-2, 0, -14), 0), f.room(Vector3i(-2, 0, -17), 0)]
	f.prop("campfire", Vector3(6.0, world.terrain.height(6.0, -18.0), -18.0), 0.0, {"on": true})
	world.base.load_state(f.rows)
	var n := world.neighbours
	n.rooms.index()
	var day := 33
	while range(38, 70).any(func(i: int) -> bool: return Weather.intensity((day - 1 + i * 0.01) * Clock.DAY) > 0.0):
		day += 1                                 # a dry one
	_clock(0.40, day)
	for i in 2:
		n.checks.clear()
		n._arrive(rooms[i].mat, ["pike", "briar"][i], n.rooms.inspect(world.base.pieces[rooms[i].mat], true))
		var bed: Vector3 = world.base.pieces[rooms[i].bed].pos
		n._set_plan(rooms[i].mat, NeighbourPose.still(n.walk.stand(NeighbourRoom.cell_at(bed)), NeighbourPose.WAIT))
		n.homes[rooms[i].mat].phase = ""
	await _stand(Vector3(0, 1.4, -34))
	var pike: int = rooms[0].mat
	check(await until(func() -> bool: return bay.folk.crew.get("angler", {}).get("home", 0) == pike, 60.0), "Pike lives here, so it's our Pike who fishes off the end")
	check(n.company.busy(pike) and not bay.folk.actors.has("angler"), "one Pike, not two")
	check(await until(func() -> bool: return bay.folk.crew.angler.phase == "there" and NeighbourPose.read(n.homes[pike].plan).at.distance_to(BayFolk.FISHING) < 0.2, 60.0), "at the end of the pier")
	_clock(0.625)
	check(await until(func() -> bool: return bay.folk.crew.values().any(func(r: Dictionary) -> bool: return int(r.home) == int(rooms[1].mat) and r.phase == "there"), 150.0), "and Briar comes down from the fire to sit with the others")
	check(n.company.come_along(rooms[1].mat, me()) and not bay.folk.holds(rooms[1].mat), "ask her along for a walk and she gets up")
	n.company.send_home(rooms[1].mat)
	_clock(0.80)
	check(await until(func() -> bool: return not bay.folk.holds(pike) and n.homes[pike].plan.job == NeighbourPose.SLEEP, 120.0), "at night Pike goes home to bed")
	bay.folk.reset()
	n.homes.clear()
	for id: int in n.actors.keys():
		n._receive(id, {})
	_clear()
	await wait(0.6)


func _festivals() -> void:
	bay.step = BayDeeds.LAST
	bay._settle()
	bay.publish()
	_clock(0.3, 18)                              # autumn, day 4: Lantern night
	await wait(2.0)
	check(world.festivals.showing == Seasons.AUTUMN and bay.view._lanterns.multimesh.instance_count == 1, "on Lantern night the festival's own lanterns hang on the posts, ours don't")
	_clock(0.3, 19)
	await wait(2.0)
	check(world.festivals.showing < 0 and bay.view._poles.multimesh.instance_count == Bay.LAMPS.size() and bay.step == BayDeeds.LAST, "and the morning after it looks as it did")
	for day: int in [4, 11, 25]:
		_clock(0.3, day)
		await wait(2.0)
		check(world.festivals.showing >= 0 and bay.view._poles.multimesh.instance_count == Bay.LAMPS.size(), "%s: ours stay up among it" % Seasons.FESTIVALS[world.festivals.showing])
	_clock(0.3, 40)
	await wait(1.0)


func _speed() -> void:
	_clock(0.70)
	await _stand(Vector3(0, 1.4, -36))
	await until(func() -> bool: return bay.folk.crew.size() >= 6, 120.0)
	var t := Time.get_ticks_usec()
	for i in 200:
		bay.view._process(0.016)
	var view := (Time.get_ticks_usec() - t) / 200.0
	t = Time.get_ticks_usec()
	for i in 200:
		bay.folk.tick(BayFolk.TICK)
	var folk := (Time.get_ticks_usec() - t) / 200.0 * 0.04      # of 25 frames one does this
	t = Time.get_ticks_usec()
	for i in 20:
		BayDeeds.points(world)
	var deeds := (Time.get_ticks_usec() - t) / 20.0
	print("NOTE  everything lit, %d people: drawing %.0f us a frame, people %.0f us, the count %.0f us every two seconds" % [bay.folk.crew.size(), view, folk, deeds])
	check(view < 1500.0 and folk < 400.0 and deeds < 3000.0, "all of it at once stays small")


func _saved() -> void:
	bay.folk.reset()
	told.clear()
	world.save_world()
	Net.leave()
	await wait(0.4)
	Net.play_solo()
	await wait(1.5)
	_calm()
	check(bay.step == BayDeeds.LAST and bay.hung == Bay.LAMPS.size() and bay.boats == 2 and told.is_empty(), "a world opens where it was, without a word")
	# A world from before the bay: written without the line.
	_hearts(95.0, 130)
	world.goal._apply([true, false, false, false], false)
	world.contest.records = {}
	for i in 9:
		world.contest.records["kind%d" % i] = {"name": "Moss", "kg": 1.0}
	var due := BayDeeds.step_for(BayDeeds.points(world))
	world.save_world()
	var path := World.world_path(Save.world_slot)
	var data: Dictionary = FileAccess.open(path, FileAccess.READ).get_var()
	check(data.has("bay") and data.bay.step == BayDeeds.LAST, "one line in the save: %s" % data.bay)
	data.erase("bay")
	Net.leave()
	await wait(0.4)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_var(data)
	f = null
	Net.play_solo()
	await wait(6.0)
	_calm()
	check(due >= 2 and bay.step == due and bay.hung == Bay.lamps_at(due) and bay.boats == Bay.boats_at(due) and told.is_empty() and not bay.folk.at_work(), "a world from before starts at the step it has earned, %d, all at once and without a word" % due)


# ------------------------------------------------------------------ the lamp keeps the bay awake

var at := {}


func _restaurant(dishes: Array, hearts := 5.0) -> void:
	var f := Fixture.new()
	at = f.hut(false)
	world.base.load_state(f.rows)
	world.base.kitchen.send_to(1)
	await _stand(Vector3(7.6, 1.35, -43.6))
	await until(func() -> bool: return cafe.places.has(at.sign), 5.0)
	_rec().menu.clear()
	for dish: String in dishes:
		_rec().menu.append({"dish": dish, "name": "", "price": 1})
	_rec().hearts = hearts
	_rec().served = 12
	cafe.tell(at.sign)
	await wait(0.4)


func _rec() -> Dictionary:
	return cafe.places.get(at.sign, {})


func _lamp() -> void:
	Net.set_rule("free_ideas", true)
	world.goal._apply([true, true, true, true], false)
	var boats := bay.night_boats()
	check(CafeData.last_boat(world) == CafeData.LAST_BOAT and CafeData.lights_out(world) == CafeData.LIGHTS_OUT, "without the light the last boat comes at %d%% of the day" % int(CafeData.last_boat(world) * 100))
	_clock(0.80)
	check(not cafe.guests.open_now(), "at 80% nobody rows over any more")
	world.goal._apply([true, true, true, true], true)
	check(cafe.guests.open_now() and is_equal_approx(CafeData.last_boat(world), 0.85) and CafeData.lights_out(world) < 0.97, "while it burns they come until 85%")
	check(cafe.staff._hours(), "and helpers work as long")
	check(bay.night_boats() == boats + Bay.LAMP_BOATS, "with more lights out on the water: %d" % bay.night_boats())
	_clock(0.86)
	check(not cafe.guests.open_now() and cafe.staff._hours(), "after that only who's still at a table")
	_clock(0.96)
	check(not cafe.staff._hours(), "and then it's night for everybody")
	main.hud.panels.open("goal", 0)
	await wait(0.3)
	var lines: Array = main.hud.panels.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check("Guests row over until late in the evening." in lines, "the Lighthouse window says it in one line")
	main.hud.panels.close()
	# A guest who comes after dark has a lamp on the boat.
	await _restaurant(["fish_stew", "crab_cakes", "garden_soup"], 100.0)
	_rec().open = true
	_clock(0.72)
	_rec().wait = 0.5
	check(await until(func() -> bool: return cafe.visits.values().any(func(v: Dictionary) -> bool: return v.phase in ["rowing", "aboard"]), 60.0), "at 72% of the day somebody still sets out")
	await wait(1.5)
	check(not bay.view._lit.is_empty() and bay.view._lit[0].is_visible_in_tree(), "with a light on the boat")
	world.goal._apply([false, false, false, false], false)
	_rec().open = false
	cafe.guests.send_everyone_home(at.sign)
	await until(func() -> bool: return cafe.visits.is_empty(), 90.0)


# ------------------------------------------------------------------ one fish a day

func _one_fish() -> void:
	var line := func(day: int) -> float: return 15.0 if day < 2 else (35.0 if day < 5 else 65.0)
	var kinds := {}
	for day in range(1, 57):
		var n := ShopDay.wanted(world, day)
		var f := FishDB.get_species(n)
		kinds[f.id] = true
		var ok: bool = not f.get("cave", false) and float(f.depth.x) + 2.0 < line.call(day)
		if f.has("isle"):
			ok = ok and day >= 14
		if f.get("glow", false):
			ok = ok and day >= 22
		if not ok:
			check(false, "day %d asks for %s, who can catch that?" % [day, f.name])
		var event := FishingContest.event_for(day, world)
		if event.kind in FishingContest.ONE_FISH + [5] and not f.get("festival", false):
			check(event.fish == f.id, "day %d: the board is about the shop's fish, %s" % [day, f.name])
	check(kinds.size() >= 12, "%d kinds in two years, all of them within reach of the line most people have" % kinds.size())
	_clock(0.3, 1)
	var today := FishingContest.event_for(1, world)
	check(FishingContest.about_fish(world, today) == "That's today's fish" and FishingContest.about_fish(world, FishingContest.event_for(2, world)) == "Tomorrow's fish: Lampion", "the board says so, in the evening for the day after")
	world.contest._draw()
	check(world.contest.words.text.split("\n").size() <= 6, "in six lines")
	# Another kind doesn't count, however big.
	world.contest.contest_day = FishingContest.day_at()
	world.contest.entries = {}
	var want := ShopDay.wanted(world)
	world.contest.record(1, 2 if want != 2 else 1, 6.0, 12.0, 9.0, 0, 0.3, 1)
	var none: bool = not is_finite(float(world.contest.entries.values()[0].score))
	world.contest.record(1, want, 0.4, 5.0, 9.0, 0, 0.3, 1)
	check(none and is_finite(float(world.contest.entries.values()[0].score)), "only that fish counts for it")
	check(RacePieces._valid_inscription("Day 8\nBiggest fish / Lampion") != "" and RacePieces._valid_inscription("Day 3\nLongest fight") != "" and RacePieces._valid_inscription("Day 3\nLongest nap") == "" and RacePieces._valid_inscription("Day 8\nBiggest fish / Somebody") == "", "ribbons from before keep their words, made-up ones don't")
	# The menu: a star by itself, and guests ask for it.
	var dish := ""
	var day := 0
	for d in range(1, 29):
		for key: String in CafeMenu.all():
			if dish.is_empty() and CafeMenu.fish_in(key) == ShopDay.wanted(world, d) and not CafeMenu.needs(key).has("fish:any"):
				dish = key
				day = d
	_clock(0.25, day)
	await _restaurant(["garden_soup", dish, "crab_cakes"], 30.0)
	check(CafeMenu.wanted(dish, world) and not CafeMenu.wanted("garden_soup", world), "day %d wants %s, and %s has it" % [day, FishDB.get_species(ShopDay.wanted(world)).name, CafeMenu.title(dish)])
	var board: Base.Piece = world.base.pieces[at.board]
	await _stand(board.node.to_global(Vector3(0, 0, 1.6)))
	await wait(0.8)
	var starred := func() -> Array: return cafe.view._made[at.board].root.find_children("*", "Label3D", true, false).filter(func(l: Label3D) -> bool: return l.text == "★ today's fish")
	check(starred.call().size() == 1, "it gets a star on the board by itself")
	check(cafe.caught.board_words(dish).contains("Today's fish is in it"), "and says why when you look")
	# Caught today it's worth half again, any other fish a third.
	var pay := 60
	cafe.caught.caught.clear()
	cafe.caught.landed(1, ShopDay.wanted(world))
	var v := {"id": 0, "home": 0, "dish": dish, "place": at.sign}
	check(cafe.caught.board_words(dish).contains("Catch of the day"), "landed by somebody here it's the catch of the day")
	check(cafe.caught.served(v, pay) == 90, "and worth half again on a plate, as at the shop")
	var other := 0 if ShopDay.wanted(world) != 0 else 1
	cafe.caught.landed(1, other)
	var plain := ""
	for key: String in CafeMenu.all():
		if CafeMenu.fish_in(key) == other:
			plain = key
	v.dish = plain
	check(cafe.caught.board_words(plain).contains("aught by") and not cafe.caught.board_words(plain).contains("Catch of the day") and cafe.caught.served(v, pay) == 80, "another fresh fish is worth a third more, as before")
	_clock(0.25, day + 1)
	await wait(1.2)
	check(CafeMenu.wanted(dish, world) or starred.call().is_empty(), "the next morning the star is gone")
	check(ShopDay.pull(world, ShopDay.wanted(world)) > 0.0 and ShopDay.pull(world, 6) == 0.0, "today's fish come to a hook a little sooner")


# ------------------------------------------------------------------ islanders, one at a time

func _talked(who: String) -> void:
	var book: Dictionary = world.isles.quests._books[1]
	var days: Dictionary = book.talked.get_or_add(who, {})
	days[world.isles.world_id] = maxi(1, Clock.day() - 3)


func _comes(who: String) -> bool:
	return cafe.guests._from_an_island(who, _rec())


func _islanders() -> void:
	_clock(0.30, 9)
	for site: IsleSite in world.isles.sites.values():
		site.actor.visiting = Vector3.INF
		site.actor.visit_peer = 0
	world.isles.quests._books[1].talked.clear()
	for row: Dictionary in world.isles.journal.values():
		if row.has("book"):
			row.book.talked.clear()
	_rec().book = {}
	_rec().hearts = 100.0                       # three shells
	check(world.isles.met().is_empty() and not CafePeople.ISLANDERS.keys().any(_comes), "nobody comes from an island you've never been to")
	_talked("marm")
	check(world.isles.met() == ["marm"] and _comes("marm") and not _comes("purl"), "you've met Marm, so Marm may come")
	for who: String in ["purl", "wicket", "moth", "tuck"]:
		_talked(who)
	_rec().book = {"marm": [1, 4]}
	_rec().hearts = 5.0
	check(_comes("marm") and not _comes("purl"), "with one shell it's only Marm")
	_rec().hearts = 25.0
	check(_comes("purl"), "with two shells one more")
	_rec().book = {"marm": [1, 4], "purl": [1, 3]}
	check(not _comes("tuck") and _comes("marm") and _comes("purl"), "and then those two")
	# An old world: everybody has been here already, met or not.
	_rec().book = {"marm": [2, 4], "purl": [1, 3], "wicket": [1, 3], "moth": [1, 3], "tuck": [1, 3]}
	world.isles.quests._books[1].talked.clear()
	check(CafePeople.ISLANDERS.keys().all(_comes), "in a world where all five came before, all five still do")
	# Not from their bed, and not while you stand beside them.
	var site: IsleSite = world.isles.sites[1]
	_clock(0.90)
	check(not world.isles.may_go("marm"), "nobody goes out in the middle of the night")
	_clock(0.30)
	await _stand(site.home + Vector3(0.3, 1.2, 5.2))
	check(not world.isles.may_go("marm") and world.isles.may_go("purl"), "nor while you're on their island")
	await _stand(Vector3(7.6, 1.35, -43.6))
	# At the table.
	var s := cafe.site(at.sign)
	var v := cafe.guests._new_visit(at.sign, "marm", s.places[0])
	v.plan = NeighbourPose.still(s.places[0].rest, NeighbourPose.SIT, s.places[0].seat, s.places[0].face)
	v.phase = "waiting"
	v.dish = "fish_stew"
	cafe.guests.publish(v)
	check(not CafePeople.ISLANDERS.keys().any(_comes), "while one islander eats, no other comes")
	await wait(0.8)
	check(site.actor.dining and site.note.visible and not site.actor.schedule(Clock.now).at.is_finite(), "Marm isn't on Kettle Bank meanwhile")
	var door := site.home + Vector3(0, 0.92, 2.33 + 0.62)
	await _stand(Vector3(door.x, world.terrain.height(door.x, door.z + 1.6) + 0.1, door.z + 1.6), door)
	check(me().hands.prompt == "E  Read the note" and not site.actor.critter.visible, "there's a note on the door (%s)" % me().hands.prompt)
	var heard: Array[String] = []
	world.isles.notice.connect(func(words: String) -> void: heard.append(words))
	_rec().name = "The Salty Spoon"
	await tap("interact")
	await wait(0.2)
	check(heard.size() == 1 and heard[0].contains("The Salty Spoon"), "that says where: %s" % ", ".join(PackedStringArray(heard)))
	check(not world.isles.quests._at_resident(1, 1, false), "and nobody can talk to somebody who isn't there")
	check(range(5).all(func(i: int) -> bool: return IsleNote.words(i, "Hazel's moonlight chowder h").length() < 125), "every note stays short, whatever the place is called")
	cafe.guests._drop(v)
	await wait(0.7)
	check(not site.actor.dining and not site.note.visible, "home again, the note is gone")
	check(site.actor.critter.visible and Vector2(site.actor.position.x - door.x, site.actor.position.z - door.z).length() < 6.0, "and Marm comes out of the front door (%.1f m from it)" % Vector2(site.actor.position.x - door.x, site.actor.position.z - door.z).length())
	check(await until(func() -> bool: return site.actor._catching.is_zero_approx(), 30.0), "back to work")


# ------------------------------------------------------------------ two

func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT), "max_players": 4}).is_empty(), "the world opens")
	await wait(0.4)
	_calm()
	world.neighbours.visits.set_process(false)
	_clock(0.2)
	me().teleport(Vector3(0, 1.4, -36))
	if not await until(func() -> bool: return world.players.size() == 2, 40.0):
		check(false, "a friend joins")
		return
	_hearts(3.0)
	bay._wait = 0.0
	check(await until(func() -> bool: return bay.step == 1, 12.0), "the first step")
	check(await until(func() -> bool: return bay.boats == 1, 60.0), "the boat is in")
	_mark("boat_in")
	await _until_mark("boat_seen")
	# Straight on to an evening with everything lit, and people on the edge.
	bay.earned = 5
	bay.step = 5
	bay._places()
	bay._settle()
	bay.publish()
	_clock(0.655)
	world.clock._send_left = 0.0
	await until(func() -> bool: return bay.folk.crew.size() >= 4 and bay.folk.pours(), 150.0)
	_mark("evening")
	await _until_mark("asked", 60.0)
	await wait(0.5)
	check(bay.step == 5 and bay.hung == Bay.LAMPS.size(), "nothing a guest sends moves the bay")
	check(bay._cups.size() == 1, "one cup of tea for one guest, asked for five times")
	# She goes, the bay moves on, she comes back.
	_mark("go")
	check(await until(func() -> bool: return world.players.size() == 1, 30.0), "she leaves")
	bay.earned = 6
	bay._wait = 0.0
	_clock(0.70)
	check(await until(func() -> bool: return bay.step == 6, 15.0), "the last step without her")
	_mark("moved_on")
	await _until_mark("guest_done", 90.0)


func _guest() -> void:
	Save.player_name = "Moss"
	await wait(1.2)
	if not await _get_in():
		check(false, "she gets in")
		return
	_calm()
	me().teleport(Vector3(0.6, 1.4, -38))
	check(bay.step == 0 and not world.scenery._moored.visible, "an empty pier")
	var rowed := [false]
	check(await until(func() -> bool:
		rowed[0] = rowed[0] or not bay.view._rig.is_empty() and bay.folk.actors.has("rower")
		return bay.boats == 1, 90.0) and rowed[0], "she sees the boat row in too")
	await _until_mark("boat_in")
	await wait(1.0)
	check(told == ["Somebody left their boat here"] and world.scenery._moored.visible, "and hears of it once: %s" % ", ".join(PackedStringArray(told)))
	_mark("boat_seen")
	await _until_mark("evening", 170.0)
	await wait(1.0)
	check(bay.step == 5 and bay.hung == Bay.LAMPS.size() and bay.view._poles.multimesh.instance_count == Bay.LAMPS.size(), "the same step as the host: %d, %d lanterns" % [bay.step, bay.hung])
	var sat := bay.folk.crew.keys().filter(func(s: String) -> bool: return bay.folk.actors.has(s) and s.begins_with("sit"))
	check(sat.size() >= 2 and bay.folk.actors.has("tea"), "the same people: %s" % ", ".join(PackedStringArray(bay.folk.crew.values().map(func(r: Dictionary) -> String: return r.who))))
	check(is_equal_approx(bay.view.night_boat(1).x, bay.view.night_boat(1).x) and bay.night_boats() == 4, "the same boats out in the bay")
	# What a guest might try.
	bay._state.rpc_id(1, 0, [0, 0, 0, 0], [0, 0, 0])
	bay._tell.rpc_id(1, 3, "wisp")
	bay.folk._hello.rpc_id(1, "nobody")
	bay._ask_tea.rpc_id(1)                       # from much too far away
	await wait(1.0)
	var cup: String = Bay.TEA.keys()[0]
	check(Save.count(cup) == 0, "no tea from forty metres off")
	var at_ := bay.stall_spot()
	var before := at_ * Vector3(0, 0, 1.9)
	before.y = world.terrain.height(before.x, before.z) + 0.1
	await _stand(before, at_.origin + Vector3.UP * 0.95)
	check(me().hands.prompt == BayWords.TAKE_TEA, "beside the stall there's tea (%s)" % me().hands.prompt)
	for i in 5:
		bay._ask_tea.rpc_id(1)
		await wait(0.8)
	check(Save.count(cup) == 1, "one cup, however often she asks")
	var who: NeighbourActor = bay.folk.actors[sat[0]]
	await _stand(who.position + Vector3(-signf(who.position.x) * 1.4, 0.1, 0.4), who.position + Vector3.UP * 0.55)
	await tap("interact")
	check(await until(func() -> bool: return who.speech.bubble != null and who.speech.bubble.visible, 4.0), "she can talk to %s" % CafePeople.name_of(who.who))
	_mark("asked")
	await _until_mark("go", 60.0)
	Net.leave()
	await _until_mark("moved_on", 60.0)
	told.clear()
	check(await _get_in(), "back again")
	await wait(2.0)
	check(bay.step == 6 and bay.hung == Bay.LAMPS.size() and told.is_empty(), "a late joiner sees the step it is, %d, without a word" % bay.step)
	_mark("guest_done")
	await wait(0.5)


## On a server without anybody at its keyboard, in a world that 0.13.0 wrote.
func _visitor() -> void:
	Save.player_name = "Moss"
	await wait(6.0)
	if not await _get_in(PORT + 2, 1):
		check(false, "in through the server's door")
		return
	_calm()
	await wait(2.5)
	check(bay.step >= 2 and bay.hung == Bay.lamps_at(bay.step) and bay.boats == Bay.boats_at(bay.step) and told.is_empty(), "the old world's bay has come as far as it has earned: step %d" % bay.step)
	me().teleport(Vector3(0.4, 1.4, -36))
	me().yaw = 0.0
	_mark("in")
	check(await until(func() -> bool: return Clock.part() > 0.65, 30.0), "evening")
	check(await until(func() -> bool: return bay.folk.crew.values().any(func(r: Dictionary) -> bool: return r.phase == "there"), 100.0), "somebody comes to the pier: %s" % ", ".join(PackedStringArray(bay.folk.crew.values().map(func(r: Dictionary) -> String: return r.who))))
	await wait(1.0)
	check(bay.folk.crew.keys().all(func(slot: String) -> bool: return int(bay.folk.crew[slot].home) > 0 or bay.folk.actors.has(slot)), "and is drawn here")
	_mark("done")
	await wait(1.0)


func _get_in(port := PORT, others := 2) -> bool:
	for i in 20:
		if Net.join("127.0.0.1:%d" % coop_port(port)) == "" and await until(func() -> bool: return Net.active and world.players.size() == others and me() != null, 4.0):
			return true
		await wait(0.5)
	return false
