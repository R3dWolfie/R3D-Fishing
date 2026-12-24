extends "res://tests/all_parts_pair.gd"
## tools/test.sh all_parts --evening: a full evening with two players. The restaurant with its stage,
## the counter outside and people on the pier, both at the same thing in the same moment, a friend who
## leaves in the middle of a song, comes back into it, and a host who stops and starts again.

const Tables := preload("res://tests/table_fixture.gd")
const Y := 1.3
var at := {}
var cafe: Cafe
var scoop: Scoop


func rows() -> Array:
	var f := Tables.new()
	at = f.belt_hut(false)
	# The far table makes room for a stage.
	f._without(Vector3(11.6, Y, -45.3), 1.9)
	at.stage = f.prop(CafeShow.KIND, Vector3(12.2, Y, -46.6), -PI * 0.5)
	at.wanted = f.prop(StockData.BOARD, Vector3(6.4, Y, -36.9), 0.0, {})
	at.bar = f.prop(ScoopData.BAR, Vector3(6.0, world.terrain.height(6.0, -23.0), -23.0), PI, {"press": {"fruit": "cherry", "whole": 0, "glasses": 1}, "tubs": [{"id": "honey", "n": 4}, {"id": "", "n": 0}]})
	return f.rows


func rec() -> Dictionary:
	return cafe.places.get(at.sign, {})


func open_up() -> void:
	b.load_state(rows())
	await wait(0.4)
	cafe._mind_signs()
	var r := rec()
	r.name = "Two Paws"
	r.hearts = 60.0
	r.served = 40
	r.open = true
	r.wait = 99999.0
	r.menu = [{"dish": "crab_cakes", "name": "", "price": 1}]
	cafe.tell(at.sign)
	var bay := world.bay
	bay.earned = 6
	bay._places()
	bay.step = 6
	bay._settle()
	bay.publish()
	bay._wait = 99999.0


func digest() -> Dictionary:
	var out := super()
	for id: int in cafe.visits:
		var v: Dictionary = cafe.visits[id]
		out["guest %d" % id] = "%s wants %s has %s" % [v.who, v.dish, v.plate]
	for id: int in scoop.swimmers:
		out["swimmer %d" % id] = "%s wants %s" % [scoop.swimmers[id].who, scoop.swimmers[id].want]
	out.bay = "step %d, %d lanterns, %d boats" % [world.bay.step, world.bay.hung, world.bay.boats]
	out.party = "%s %s" % [cafe.party.shown.get("stage", ""), cafe.party.shown.get("title", "")]
	return out


func diner(who: String, n: int) -> Dictionary:
	var row: Dictionary = cafe.site(at.sign).places[n]
	var v: Dictionary = cafe.guests._new_visit(at.sign, who, row)
	v.way = {"kind": "foot", "land": row.rest, "dock": row.rest, "sea": row.rest}
	var plan := NeighbourPose.still(row.rest, NeighbourPose.SIT, row.seat, row.face)
	plan["rest"] = row.rest
	v.dish = "crab_cakes"
	v.asked = Clock.now
	cafe.guests._go(v, "waiting", plan)
	return v


func swimmer(i: int, who: String, want: String) -> Dictionary:
	var bar: Base.Piece = b.pieces[at.bar]
	var w := scoop.way(bar)
	scoop._serial += 1
	var plan := Scoop._plan({"points": PackedVector3Array([w.spots[i]]), "times": PackedFloat32Array([0.0])}, w.heads[i])
	var v := {"id": scoop._serial, "bar": bar.id, "who": who, "phase": "queue", "plan": plan, "came": Scoop._plan(w.way_in(i, 0.0), w.heads[i]), "want": want, "got": "", "at": Clock.now, "spot": i, "wide": 0.0, "t": 0.0, "wait": -900.0, "said": -900.0}
	scoop.swimmers[v.id] = v
	scoop._publish(v)
	return v


func hold(item: String, n := 1) -> void:
	Save.pack = {}
	Save.give({item: n})
	me().hold_item(item)
	await wait(0.4)


## What both have of something, added up on both sides.
func in_paws(name_: String, item: String) -> int:
	await wait(1.4)
	mark("%s_n_%s" % [name_, role], Save.count(item))
	await seen_mark("%s_n_guest" % name_)
	await seen_mark("%s_n_host" % name_)
	return int(said("%s_n_guest" % name_)) + int(said("%s_n_host" % name_))


func on_stage(x: float) -> void:
	var p: Base.Piece = b.pieces[at.stage]
	me().stand_up()
	me().teleport(p.node.to_global(Vector3(x, ShowLooks.HIGH + 0.06, 0.15)))
	await wait(0.3)
	face(p.node.to_global(Vector3(x, 1.2, 4.0)))


# ------------------------------------------------------------------ what both do

func _both() -> void:
	# The same swimmer, both with her cone.
	var bar: Base.Piece = b.pieces[at.bar]
	await seen_mark("dot")
	var dot := int(said("dot"))
	me().teleport(bar.node.to_global(Vector3(-1.7 if role == "host" else 1.7, 0.1, 0.8)))
	await hold("cone_honey")
	await together("dot_now")
	b.kitchen.exchange(bar, "serve", "swim", "cone_honey", dot)
	var cones := await in_paws("dot_cones", "cone_honey")
	check(cones == 1, "one of two cones for Dot, the other stays whose it was (%d left)" % cones)
	# The last glass.
	Save.pack = {}
	await together("glass")
	b.kitchen.exchange(bar, "take", "scoop", "juice_cherry", 0)
	check(await in_paws("glass_n", "juice_cherry") == 1, "one last glass, one paw")
	# The same guest, both with his plate.
	await seen_mark("gus")
	var gus := int(said("gus"))
	var plate := CafeMenu.sample("crab_cakes", 3)
	me().teleport(cafe.visits[gus].plan.points[-1] + Vector3(-0.9 if role == "host" else 0.9, 0.05, 1.0))
	await hold(plate)
	await together("gus_now")
	cafe.hands._exchange(at.sign, "serve", "guest", plate, gus)
	var plates := await in_paws("gus_plates", plate)
	check(plates == 1 and await until(func() -> bool: return cafe.visits.has(gus) and cafe.visits[gus].phase in ["eating", "enjoying"], 5.0), "one of two plates for Gus (%d left)" % plates)
	# The same stool.
	Save.pack = {}
	me().rest_paws()
	var stool: Base.Piece = b.pieces[int(said("free_stool"))]
	me().teleport(stool.pos + Vector3(-0.8 if role == "host" else 0.8, 0.1, 0.8))
	await wait(0.4)
	face(stool.pos + Vector3.UP * 0.5)
	await wait(0.3)
	check(me().hands.prompt.begins_with("E  Sit"), "%s could sit there (%s)" % [role, me().hands.prompt.replace("\n", " / ")])
	await together("stool")
	await tap("interact")
	await wait(1.2)
	mark("sat_" + role, me().sitting)
	await seen_mark("sat_host")
	await seen_mark("sat_guest")
	check(int(said("sat_host")) + int(said("sat_guest")) == 1, "one of us sits there (%s, %s)" % [said("sat_host"), said("sat_guest")])
	await together("up")
	me().stand_up()
	# What the board asks for: one lemon, and two of us with one.
	await seen_mark("note")
	me().teleport(b.pieces[at.wanted].pos + Vector3(-0.5 if role == "host" else 0.5, 0.05, 1.5))
	await hold("lemon")
	Save.money = 100
	await together("lemon")
	b.kitchen.exchange(b.pieces[at.wanted], "serve", "wanted", "lemon", 0)
	var lemons := await in_paws("lemons", "lemon")
	check(lemons == 1, "one lemon for the note, the other stays whose it was (%d left)" % lemons)
	# A cup of tea each, and not two.
	me().rest_paws()
	Save.pack = {}
	var tea := world.bay.stall_spot()
	check(tea.origin.is_finite(), "there's a tea stall")
	me().teleport(tea * Vector3(-0.6 if role == "host" else 0.6, 0.1, 1.7))
	await until(func() -> bool: return world.bay.folk.pours(), 40.0)
	await together("tea")
	world.bay._ask_tea.rpc_id(1)
	await wait(0.9)
	world.bay._ask_tea.rpc_id(1)
	await wait(0.9)
	check(Save.count("meal_lemon_tea_2") == 1, "a cup of tea each, whoever asks twice (%d)" % Save.count("meal_lemon_tea_2"))
	await compare("evening")


func _song() -> void:
	# Up on the stage together.
	await hold(PlayThings.GUITAR if role == "host" else PlayThings.FLUTE)
	await on_stage(-0.45 if role == "host" else 0.45)
	await together("song")
	if role == "guest":
		await wait(0.6)
	press("reel")
	await wait(3.0)
	var band := world.play.band
	# Numbers from 1 up are players. On the islands and by a fire somebody may be playing, too.
	var us := band.on.keys().filter(func(key: int) -> bool: return key > 0)
	check(us.size() == 2 and us.all(func(key: int) -> bool: return band.on[key].song == band.on[1].song and band.on[key].since == band.on[1].since), "both are in one song (of %s)" % [band.on.keys()])
	check(cafe.show.players_on(b.pieces[at.stage]).size() == 2 and cafe.show.playing(at.sign), "both on the stage, for the whole room")
	await together("singing")


func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT), "max_players": 4, "rules": {"free_ideas": true, "scary": false, "hunger": 0.0, "thirst": 0.0, "rain": 0}}) == "", "host starts")
	await wait(0.5)
	cafe = world.cafe
	scoop = world.scoop
	calm()
	Clock.now = Clock.DAY * 9.60
	await open_up()
	check(cafe.site(at.sign) != null and cafe.site(at.sign).places.size() >= 7, "%d places" % cafe.site(at.sign).places.size())
	scoop._bar(at.bar).wait = 99999.0
	var gus := diner("gus", 0)
	diner("juno", 1)
	var dot := swimmer(0, "dot", "cone_honey")
	swimmer(1, "hob", "cone_honey")
	var taken: Array = cafe.visits.values().map(func(v: Dictionary) -> int: return int(v.plan.target))
	mark("free_stool", cafe.site(at.sign).places.filter(func(r: Dictionary) -> bool: return not int(r.seat) in taken).back().seat)
	rec().share = {Cafe.my_key(): 200}
	rec().wanted = [{"id": "lemon", "n": 1, "by": "Hazel", "own": true}]
	cafe.tell(at.sign)
	mark("gus", gus.id)
	mark("dot", dot.id)
	mark("note")
	mark("world", at)
	await until(func() -> bool: return Net.roster.size() == 2, 60.0)
	await seen_mark("guest_in")
	await compare("joined")
	await _both()
	await _song()
	# He goes in the middle of it, and the song goes on.
	check(await until(func() -> bool: return Net.roster.size() == 1, 20.0), "Moss leaves in the middle of the song")
	await wait(0.8)
	check(world.play.band.on.keys().filter(func(key: int) -> bool: return key > 0) == [1] and cafe.show.playing(at.sign), "and Hazel plays on alone (of %s)" % [world.play.band.on.keys()])
	mark("alone")
	# There's a party in the room when he comes back.
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	cafe.party.now = {"who": "gus", "tale": "gus", "kind": "birthday", "title": "Aunt Ottilie's birthday", "place": at.sign, "size": 6, "mains": ["crab_cakes", "crab_cakes"], "day": Clock.day(), "stage": "booked", "by": {}, "moved": false}
	Clock.now = floorf(Clock.now / Clock.DAY) * Clock.DAY + Clock.DAY * 0.43
	cafe.party._tell()
	check(await until(func() -> bool: return cafe.party.on(at.sign), 20.0), "a party begins")
	mark("party", cafe.party._all_guests().size())
	check(await until(func() -> bool: return Net.roster.size() == 2, 60.0), "Moss comes back in the middle of it")
	await seen_mark("guest_in_2")
	await seen_mark("heard_it")
	press("reel", false)
	await compare("party")
	# Stop and start again.
	await seen_mark("guest_out")
	await until(func() -> bool: return Net.roster.size() == 1, 20.0)
	var money := Save.money
	var share: int = int(rec().share.get(Cafe.my_key(), 0))
	check(world.save_world(), "saved")
	Save.store()
	Net.leave()
	await wait(1.0)
	check(Net.host({"port": coop_port(PORT), "max_players": 4, "rules": {"free_ideas": true, "scary": false, "hunger": 0.0, "thirst": 0.0, "rain": 0}}) == "", "host starts again")
	await wait(1.5)
	calm()
	check(Save.money == money and int(rec().share.get(Cafe.my_key(), 0)) == share, "her money and what's in the till are the same ($%d, $%d)" % [Save.money, share])
	check(cafe.party.now.get("stage", "") in ["booked", "on"] and rec().name == "Two Paws" and world.bay.step == 6, "the party is still on for tonight, the bay looks the same (%s, step %d)" % [cafe.party.now.get("stage", ""), world.bay.step])
	mark("world_3")
	await until(func() -> bool: return Net.roster.size() == 2, 60.0)
	await seen_mark("guest_in_3")
	await compare("again")
	mark("done")
	await seen_mark("guest_done", 20.0)


func _guest() -> void:
	Save.player_name = "Moss"
	await seen_mark("world", 90.0)
	at = said("world")
	cafe = world.cafe
	scoop = world.scoop
	if not await _join(""):
		return
	await compare("joined")
	await _both()
	await _song()
	var had := Save.pack.duplicate()
	var money := Save.money
	Net.leave()
	press("reel", false)
	await wait(0.6)
	check(Save.pack == had and Save.money == money, "leaving in the middle of a song costs nothing")
	check(world.play.band.on.is_empty(), "and the music stays there")
	await seen_mark("party", 60.0)
	if not await _join("_2"):
		return
	check(await until(func() -> bool: return cafe.party.shown.get("stage", "") == "on" and cafe.visits.values().filter(func(v: Dictionary) -> bool: return v.has("party")).size() == int(said("party")), 10.0), "back in the middle of a party of %d" % int(said("party")))
	check(await until(func() -> bool: return world.play.band.on.has(1) and cafe.show.playing(at.sign), 6.0), "with Hazel up on the stage")
	check(world.play.band.place(world.play.band.on[1]) > 3.0, "in the middle of her song (%.1f s in)" % world.play.band.place(world.play.band.on[1]))
	mark("heard_it")
	await compare("party")
	check(Save.pack == had and Save.money == money, "and what he had is still his")
	Net.leave()
	await wait(0.4)
	mark("guest_out")
	await seen_mark("world_3", 60.0)
	if not await _join("_3"):
		return
	await compare("again")
	mark("guest_done")
	await seen_mark("done", 20.0)
