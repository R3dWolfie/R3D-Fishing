extends Bot
## tools/test.sh together: handing things over, gestures, holding on to a friend with a big fish,
## the compass and the map, busy signs and pictures: alone, then a host, a guest and a third who comes later.

const PORT := 24951
const PIER := Vector3(0.0, 1.35, -50.0)
const BESIDE := Vector3(0.0, 1.35, -51.7)
const LATER := Vector3(1.6, 1.35, -50.8)

var t: Together
var h: HandOver
var sync := ""
var noted: Array[String] = []
var told: Array[String] = []


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	t = world.together
	h = t.hand_over
	t.noted.connect(func(line: String) -> void: noted.append(line))
	t.told.connect(func(line: String) -> void: told.append(line))
	match role:
		"host": await _host()
		"guest": await _guest()
		"late": await _late()
		_: await _solo()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _mark(name_: String) -> void:
	FileAccess.open(sync.path_join(name_), FileAccess.WRITE).store_8(1)


func _until_mark(name_: String, seconds := 25.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(sync.path_join(name_)), seconds)


func _calm() -> void:
	world.lurker.set_physics_process(false)
	world.neighbours.set_physics_process(false)
	Controls.set_menu_open(false)


func _named(who: String) -> Player:
	for p: Player in world.players.values():
		if Net.name_of(p.id) == who:
			return p
	return null


func _look_at(p: Player) -> void:
	face(Together.chest(p))


func _prompt(words: String, seconds := 3.0) -> bool:
	return await until(func() -> bool: return me().hands.prompt.contains(words), seconds)


func _hold_e(seconds: float) -> void:
	press("interact")
	await wait(seconds)
	press("interact", false)
	await wait(0.05)


func _empty_hand() -> void:
	Save.hotbar[Save.hot] = ""
	me()._take_up()


func _key() -> String:
	return world.isles.world_id


# ------------------------------------------------------------------ alone

func _solo() -> void:
	Save.give({"carrot": 3})
	Net.play_solo()
	await wait(0.4)
	_calm()
	me().teleport(PIER)
	await wait(0.3)
	check(HandOver.givable("carrot") and HandOver.givable("plank") and HandOver.givable("catch:sprat") and not HandOver.givable("axe") and not HandOver.givable("gold_ribbon") and not HandOver.givable(AnimalHome.BASKET) and not HandOver.givable("no such thing"),
		"food, planks and fish can be handed over, tools, ribbons and animal papers can't")
	me().hold_item("carrot")
	await wait(0.2)
	check(not me().hands.prompt.contains("Hold out"), "nothing is offered when nobody is there")
	me().pitch = -0.5
	await tap("point")
	check(t.gestures.kind_of(1) == Gestures.POINT and Save.tally.get("waved", 0) == 1, "one key points at the pier in front of you")
	me().pitch = 1.2
	await wait(0.7)
	await tap("point")
	check(t.gestures.kind_of(1) == Gestures.WAVE, "and waves when you look at the sky")
	await _wheel()
	_books()
	await _box_alone()
	_fight_helps()
	_words()
	# A payment nobody ever saw comes back when the world opens again.
	var key := _key()
	var ticket := "a".repeat(24)
	Save.hand_over = {key: {"out": {ticket: {"item": "carrot", "n": 2, "fish": {}}}, "had": []}}
	world.save_world()
	Save.store()
	Net.leave()
	await wait(0.2)
	Net.play_solo()
	await wait(0.4)
	check(_key() == key and Save.count("carrot") == 5 and Save.hand_over[key].out.is_empty(), "something paid that never arrived is back in the pack, once")
	h.resume(1)
	await wait(0.1)
	check(Save.count("carrot") == 5, "asking again gives nothing more")
	# Closing the world keeps what's still on its way to somebody, and only in this world.
	var way := {"from": "a", "to": "b", "item": "carrot", "n": 1, "fish": {}, "state": "sent"}
	h.journal["5".repeat(24)] = way
	Net.leave()
	await wait(0.2)
	Save.world_slot = 2
	Net.play_solo()
	await wait(0.4)
	check(h.journal.is_empty(), "another world knows nothing of it")
	Net.leave()
	await wait(0.2)
	Save.world_slot = 1
	Net.play_solo()
	await wait(0.4)
	check(h.journal.get("5".repeat(24), {}) == way, "closing a world saves what's still under way in it")


func _books() -> void:
	var key := "b".repeat(24)
	var good := {"item": "carrot", "n": 2.0, "fish": {}}
	var raw := {key: {"out": {"c".repeat(24): good, "short": good, "d".repeat(24): {"item": 4}, "e".repeat(24): {"item": "carrot", "n": 900, "fish": {}}}, "had": ["f".repeat(24), 7, "x"]}, "bad": 3}
	var clean := HandOver.tidy(raw)
	check(clean.keys() == [key] and clean[key].out.keys() == ["c".repeat(24)] and clean[key].had == ["f".repeat(24)] and clean[key].out["c".repeat(24)].n is int, "a damaged book keeps only its good pages")
	# Money is held out like anything else.
	Save.money = 80
	check(HandOver.givable("coins") and HandOver.most("coins") == 80 and HandOver.words("coins", 50) == "$50" and not Present.fits("coins"), "money can be given, but not wrapped")
	var paid := []
	check(HandOver._take("coins", 50, paid) and Save.money == 30 and not HandOver._take("coins", 31, paid) and Save.money == 30, "and only what's there")
	Save.hand_over = {key: {"out": {"a".repeat(24): {"item": "coins", "n": 50000, "fish": {}}}, "had": []}}
	check(HandOver.tidy(Save.hand_over)[key].out["a".repeat(24)].n == 50000, "a big sum on its way is kept with the save")
	Save.hand_over = {}
	Save.money = 0
	check(HandOver.tidy(null).is_empty() and Save.PROFILE.has("hand_over"), "old saves have no book, and servers keep it with the pack")


## The mouse goes that way, as far as it takes.
func _mouse(way: Vector2) -> void:
	for i in 6:
		var ev := InputEventMouseMotion.new()
		ev.relative = way * 10.0
		Input.parse_input_event(ev)
		await get_tree().process_frame


## Holds the key, goes that way and lets go.
func _pick(way: Vector2) -> void:
	press("point")
	await wait(0.4)
	await _mouse(way)
	press("point", false)
	await wait(0.15)


func _wheel() -> void:
	var g := t.gestures
	var wheel := g.wheel
	me().pitch = -0.4
	await wait(1.0)
	g.acts.clear()
	press("point")
	await wait(0.4)
	check(wheel.open and g.kind_of(1) == Gestures.NONE and me().hands.prompt.is_empty(), "holding the key opens the wheel and does nothing yet")
	var yaw := me().yaw
	await _mouse(Vector2(0.87, 0.5))
	check(wheel.picked == 2 and is_equal_approx(me().yaw, yaw), "the mouse picks one and doesn't turn us (%d)" % wheel.picked)
	press("point", false)
	await wait(0.15)
	check(not wheel.open and g.kind_of(1) == Gestures.DANCE and g.full(1), "letting go dances, with nothing in the paws")
	await wait(1.0)
	press("forward")
	await wait(0.2)
	press("forward", false)
	await wait(0.2)
	check(g.kind_of(1) == Gestures.NONE and not g.full(1), "a step ends it")
	await _pick(Vector2(0.87, 0.5))
	await wait(0.6)
	await _pick(Vector2(-0.87, -0.5))
	check(g.kind_of(1) == Gestures.LAUGH, "from one straight into the next")
	await wait(0.6)
	await tap("point")
	check(g.kind_of(1) == Gestures.NONE, "and a short press ends it as well")
	for row: Array in [[Vector2(0.87, -0.5), Gestures.HOORAY, "cheers"], [Vector2(-0.87, 0.5), Gestures.HEART, "sends a heart"], [Vector2(-0.87, -0.5), Gestures.LAUGH, "laughs"], [Vector2(0, -1), Gestures.WAVE, "waves"]]:
		await wait(0.6)
		await _pick(row[0])
		check(g.kind_of(1) == row[1], "the wheel %s" % row[2])
		g.acts.clear()
	await wait(0.6)
	var stood := me().global_position
	await _pick(Vector2(0, 1))
	check(me().sitting and me().global_position.y < stood.y, "and sits down right there")
	await wait(0.5)
	await _pick(Vector2(0.87, -0.5))
	check(g.kind_of(1) == Gestures.HOORAY and me().sitting, "cheering goes sitting down, too")
	g.acts.clear()
	await tap("up")
	await wait(0.4)
	check(not me().sitting and me().global_position.distance_to(stood) < 0.5, "up again on the same spot (%.2f m off)" % me().global_position.distance_to(stood))
	await _pick(Vector2.ZERO)
	check(g.kind_of(1) == Gestures.NONE, "the middle of the wheel is nothing")
	me().teleport(PIER)
	await wait(0.3)


func _box_alone() -> void:
	var cost: Dictionary = PictureBox.PIECES[PictureBox.KIND].cost
	Save.give(cost)
	var spot := Vector3(0, Scenery.DECK, -53.0)
	me().teleport(Vector3(0, Scenery.DECK + 0.05, -50.2))
	await wait(0.2)
	check(world.base.build(PictureBox.KIND, Vector3i.ZERO, 0, spot, 0.0) == "" and Save.count("glass") == 0, "the picture box can be built from the start")
	var box: Base.Piece = null
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == PictureBox.KIND:
			box = p
	check(box != null, "and stands there")
	if box == null:
		return
	face(box.pos + Vector3.UP * 1.1)
	check(await _prompt("E  Picture box"), "it says what E does")
	await tap("interact")
	check(t.pictures.counting.has(box.id), "E starts the count")
	await until(func() -> bool: return not t.pictures.counting.has(box.id), 8.0)
	await wait(0.1)
	check(Save.pictures.size() == 1 and PictureBox.unpack(Save.pictures[0]).who.size() == 1 and box.data.last == Save.pictures[0], "whoever stands in front is in the picture and keeps it")
	check(PictureBox.caption(PictureBox.unpack(Save.pictures[0])).contains("day 1"), "it says who and when: %s" % PictureBox.caption(PictureBox.unpack(Save.pictures[0])))
	me().teleport(Vector3(0, Scenery.DECK + 0.05, -54.5))
	await wait(0.2)
	noted.clear()
	t.pictures._start.rpc_id(1, box.id)
	await until(func() -> bool: return noted.has("Nobody was in front of it"), 8.0)
	check(noted.has("Nobody was in front of it") and Save.pictures.size() == 1, "behind it there's nobody to see")
	check(noted.any(func(l: String) -> bool: return l.contains("Stand in front of the round eye")), "the count says when you're not in it")
	var again: Array = PictureBox.tidy_all(JSON.parse_string(JSON.stringify(Save.pictures)))
	check(again == Save.pictures and PictureBox.pack(PictureBox.unpack(again[0])) == again[0], "a picture is the same after saving, %d characters long" % again[0].length())
	check(PictureBox.unpack("AAAA").is_empty() and PictureBox.unpack("x".repeat(9000)).is_empty() and PictureBox.tidy_all([4, "nonsense", {}]).is_empty(), "nonsense isn't a picture")
	check(PictureBox.tidy({"who": [3, {"name": "x".repeat(90), "x": INF, "held": "nothing real"}], "day": "no"}).who[0].name.length() == 16 and PictureBox.tidy({"who": []}).is_empty() and PictureBox.tidy(7).is_empty(), "a made-up picture is trimmed to what one can be")
	world.base._add(77, "picture_small", Vector3i.ZERO, 0, Vector3(1.0, Scenery.DECK + 0.6, -53.4), 0.0, {}, false)
	var frame: Base.Piece = world.base.pieces[77]
	PictureBox.frame_hands(me().hands, frame, true)
	await wait(0.2)
	check(frame.data.get("photo", "") == Save.pictures[0], "E on a frame hangs your picture")
	PictureBox.frame_hands(me().hands, frame, true)
	await wait(0.2)
	check(not frame.data.has("photo") and frame.data.picture == 1, "and then goes on to the next painted one")
	world.base.take_down(77)
	check(world.base.take_down(box.id) == "", "taking the box down")
	await wait(0.1)
	check(Save.count(PieceItems.id(PictureBox.KIND)) == 1 if Controls.block() else Save.has_all(cost), "gives everything back")       # there the whole box
	Save.take(cost)
	me().teleport(PIER)
	await wait(0.3)


func _pull(help: int, heave: bool) -> Array:
	var f := FishFight.new()
	f.begin(5, 14.0, 77, Rods.LIST[Rods.FIRST], 1)
	f.help = help
	var at := Vector3(0, -9, -16)
	var worst := 0.0
	var ticks := 0
	while ticks < 60 * 100 and f.move < FishFight.Move.LAST_RUN and not f.snapped:
		if heave and ticks % 66 == 0 and f.tension < LandingHelp.EASY:
			f.heave()
		at = f.step(1.0 / 60.0, at, Vector3(0, -0.3, 0), Vector3.FORWARD, -30.0, -0.26, 0.0, f.tension < 0.8, false, false, false, 80.0, true)
		worst = maxf(worst, f.tension)
		ticks += 1
	return [ticks / 60.0, worst, f.snapped]


func _fight_helps() -> void:
	var alone := _pull(0, false)
	var one := _pull(1, false)
	var heaving := _pull(1, true)
	print("NOTE a 14 kg fish: alone %.1f s, a friend holding on %.1f s, heaving %.1f s" % [alone[0], one[0], heaving[0]])
	check(not alone[2] and alone[0] < 100.0, "the big fish can be landed alone")
	check(one[0] < alone[0] and heaving[0] < one[0] and heaving[0] > alone[0] * 0.45, "a friend makes it quicker, and heaving a little more")


func _words() -> void:
	check(FriendView.far(Vector3.ZERO, Vector3(0, 0, -30)) == "30 m north" and FriendView.far(Vector3.ZERO, Vector3(83, 0, 0)) == "85 m east" and FriendView.far(Vector3.ZERO, Vector3(1, -20, 0)) == "20 m down" and FriendView.far(Vector3.ZERO, Vector3(1, 0, 1)) == "right here", "distances read like somebody telling you")
	check(LandingHelp.names([1]) == Net.name_of(1), "names read like a sentence")


# ------------------------------------------------------------------ host

## Stages the bite at the actual hook, so the fight is the same every time (from tests/tackle.gd).
func _bite_for(kind: int, kilos: float, hook_depth: float) -> Shoal.Fish:
	me().yaw = 0.0
	me().pitch = -0.06
	me().hold("rod")
	await wait(0.1)
	if not await cast_to(0.94, hook_depth):
		return null
	if not await until(func() -> bool: return -me().hook.y > minf(hook_depth - 0.2, me().bobber.y - world.ground_at(me().bobber) - 0.8), 12.0):
		return null
	var f := Shoal.Fish.new()
	f.id = world.shoal._next_id
	world.shoal._next_id += 1
	f.species = kind
	f.weight = kilos
	f.pos = me().hook
	f.mode = Shoal.Mode.BITE
	f.timer = Shoal.BITE_GRACE
	f.peer = me().id
	world.shoal.fish[f.id] = f
	world.shoal._spawn.rpc(f.id, kind, kilos, f.pos)
	world.shoal._bite.rpc_id(me().id, f.id, kind, kilos)
	return f


func _host() -> void:
	Save.player_name = "Red"
	Save.give({"carrot": 5, "plank": 30})
	check(Net.host({"port": coop_port(PORT), "max_players": 4}) == "", "host starts")
	await wait(0.3)
	_calm()
	me().teleport(PIER)
	_mark("world")
	check(await until(func() -> bool: return _named("Hazel") != null, 25.0), "Hazel joins")
	var hazel := _named("Hazel")
	if hazel == null:
		return
	await _until_mark("guest_here")
	await wait(0.4)

	# One carrot, held out and taken.
	me().hold_item("carrot")
	_look_at(hazel)
	check(await _prompt("E  Hold out Carrot to Hazel"), "looking at a friend with a carrot in hand offers it: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return h.offers.get(1, {}).get("item", "") == "carrot", 2.0) and await _prompt("Holding out Carrot"), "E holds one out")
	_mark("offer_one")
	check(await until(func() -> bool: return Save.count("carrot") == 4, 8.0), "Hazel takes it and one is gone here")
	check(await until(func() -> bool: return h.journal.is_empty() and Save.hand_over[_key()].out.is_empty(), 3.0) and h.offers.is_empty(), "the ticket is settled and crossed off on both sides")

	# A dance, and a heart for it.
	t.gestures.ask(Gestures.DANCE)
	_mark("dancing")
	await _until_mark("heart")
	check(t.gestures.kind_of(hazel.id) == Gestures.HEART, "Hazel sends a heart")
	t.gestures.ask(Gestures.NONE)

	# All of them, by holding the key.
	await _until_mark("one_done")
	_look_at(hazel)
	await _prompt("Hold out Carrot")
	await _hold_e(0.6)
	check(await until(func() -> bool: return h.offers.get(1, {}).get("n", 0) == 4, 2.0), "holding E offers all four")
	_mark("offer_all")
	check(await until(func() -> bool: return Save.count("carrot") == 0, 8.0), "and all four go")

	# Looking at a friend, the left mouse is still for what's in the paw.
	await _until_mark("all_done")
	Save.give({"carrot": 1})
	Save.food = 40.0
	me().hold_item("carrot")
	_look_at(hazel)
	await _prompt("E  Hold out Carrot to Hazel")
	if Controls.block():                          # one button for both there: it holds the carrot out, so one turns away to eat
		me().yaw += PI
		await wait(0.3)
	await tap("reel")
	check(await until(func() -> bool: return Save.count("carrot") == 0 and Save.food > 40.0, 3.0), "a snack is eaten while looking at a friend")

	# Planks from the pack window, more than Hazel has room for.
	Save.give({"plush": 1})
	me().hold_item("plush")
	_look_at(hazel)
	check(await _prompt("E  Hold out Plush otter to Hazel"), "things you could put down are gifts too")
	_empty_hand()
	var offers := GivePage.offers()
	check("plank" in offers and "carrot" not in offers, "the pack window lists what's really there")
	me().hands.wants_panel.emit("give", hazel.id)
	await get_tree().process_frame
	check(main.hud.panels.kind == "give", "right mouse opens what you could give")
	var hint: String = main.hud.panels._info.text
	check(hint.contains("%s adds one more" % Controls.key("interact")), "and says which key adds one more (%s)" % hint)
	main.hud.panels.close()
	await wait(0.1)
	h.offer(me(), "plank", 1)
	await wait(0.2)
	check(me().hands.keys.begins_with("E  One more, hold for all"), "and so does the line once it's held out (%s)" % me().hands.keys)
	h.put_away()
	await wait(0.2)
	h.offer(me(), "plank", 20)
	_mark("offer_planks")
	check(await _until_mark("planks_done"), "Hazel tries to take planks")
	await wait(0.3)
	check(Save.count("plank") == 27 and h.offers.get(1, {}).get("n", 0) == 17, "only what fits is taken: %d left, %d still held out" % [Save.count("plank"), h.offers.get(1, {}).get("n", 0)])
	h.put_away()
	await wait(0.2)
	check(h.offers.is_empty() and Save.count("plank") == 27, "the rest goes back")

	# A fish comes the other way, with its own weight.
	_mark("your_turn")
	check(await until(func() -> bool: return h.offers.has(hazel.id), 8.0), "Hazel holds out a fish")
	_look_at(hazel)
	check(await _prompt("E  Take Puddle Sprat from Hazel"), "the prompt says what it is: %s" % me().hands.prompt)
	var weighs := float(h.offers[hazel.id].weight) if h.offers.has(hazel.id) else -1.0
	await tap("interact")
	check(await until(func() -> bool: return Save.bag.size() == 1, 4.0) and is_equal_approx(float(Save.bag[0].weight), 0.31) and is_equal_approx(weighs, 0.31), "the same fish arrives, weight and all")
	await wait(0.5)
	# Everything said twice.
	var had: Array = Save.hand_over[_key()].had
	h._receive(_key(), had[-1], "catch:sprat", 1, {"fish_id": "sprat", "weight": 0.31, "value": 3}, "Hazel")
	check(Save.bag.size() == 1, "the same delivery twice is one fish")
	_mark("fish_done")

	# Money.
	Save.money = 300
	h.offer(me(), HandOver.COINS, 50)
	h.offer(me(), HandOver.COINS, 250)
	_mark("money")
	check(await _until_mark("money_had"), "Hazel took the money")
	check(await until(func() -> bool: return Save.money == 50 and h.offers.is_empty() and h.journal.is_empty(), 4.0), "$250 went, $50 is left: $%d" % Save.money)
	_mark("money_done")

	# What the host won't pass on.
	check(await _until_mark("nonsense_done"), "Hazel's odd requests are in")
	await wait(0.3)
	check(not h.offers.has(hazel.id), "tools, bad numbers and too many aren't held out")

	# A paw up, and the third player comes in just now.
	_empty_hand()
	_look_at(hazel)
	await _prompt("Hold up a paw to Hazel")
	await tap("interact")
	check(await until(func() -> bool: return t.gestures.kind_of(1) == Gestures.PAW, 2.0), "E with empty paws holds one up")
	_mark("paw_up")
	check(await until(func() -> bool: return t.gestures.kind_of(1) == Gestures.CLAP and t.gestures.kind_of(hazel.id) == Gestures.CLAP, 7.0), "Hazel answers with a high five")
	_mark("clapped")
	await _until_mark("late_ready", 40.0)
	var moss := _named("Moss")
	check(moss != null, "Moss comes later")
	await wait(1.0)
	_look_at(hazel)
	await _prompt("Hold up a paw")
	await tap("interact")
	_mark("paw_again")
	check(await until(func() -> bool: return t.gestures.kind_of(1) == Gestures.HUG, 7.0), "holding E is a hug")
	await wait(1.4)
	var gap := Vector2(hazel.global_position.x - me().global_position.x, hazel.global_position.z - me().global_position.z).length()
	check(gap < 1.15 and gap > 0.55, "they stand close for it, %.2f m" % gap)
	await wait(1.6)

	# All three in one picture.
	world.base._add.rpc(900, PictureBox.KIND, Vector3i.ZERO, 0, Vector3(0.5, Scenery.DECK, -46.4), PI, {}, false)
	world.base._add.rpc(901, "picture_small", Vector3i.ZERO, 0, Vector3(1.9, Scenery.DECK + 0.6, -49.6), 0.0, {}, false)
	await wait(0.3)
	t.pictures._start.rpc_id(1, 900)
	check(await until(func() -> bool: return not Save.pictures.is_empty(), 9.0), "the picture box goes off")
	var in_it: Array = PictureBox.unpack(Save.pictures[0]).who.map(func(w: Dictionary) -> String: return w.name) if not Save.pictures.is_empty() else []
	in_it.sort()
	check(in_it == ["Hazel", "Moss", "Red"], "all three are in it: %s" % [in_it])
	_mark("pictured")
	check(await until(func() -> bool: return world.base.pieces[901].data.get("photo", "") == Save.pictures[0], 6.0), "Hazel hangs it up")
	await _until_mark("junk_hung")
	await wait(0.2)
	check(world.base.pieces[901].data.get("photo", "") == Save.pictures[0], "and nonsense from afar doesn't replace it")
	_mark("picture_done")

	# A big fish, with help.
	check(t.signs.kind_of(hazel.id) == BusySigns.FREE, "Hazel isn't busy yet")
	_mark("write")
	check(await until(func() -> bool: return t.signs.kind_of(hazel.id) == BusySigns.WRITING, 5.0) and FriendView.doing(world, hazel) == "writing", "you can tell that Hazel is writing")
	_mark("written")
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -59))
	await wait(0.4)
	world.shoal.clear()
	Settings.now.fishing = 1
	var f := await _bite_for(5, 6.0, 4.0)
	check(f != null, "a big one bites")
	if f == null:
		_mark("fighting")
		return
	await tap("reel")
	_mark("fighting")
	check(await until(func() -> bool: return t.landing.helpers.get(1, []) == [hazel.id], 9.0) and me().angler.fight != null and me().angler.fight.help == 1, "Hazel holds on, and the line is stronger for it")
	var tugged := await until(func() -> bool: return t.landing.tug(hazel.id) > 0.0, 5.0)
	check(tugged, "and heaves")
	var bag := Save.bag.size()
	await play_fish(func() -> bool: return Save.bag.size() == bag, true, 60.0)
	check(await until(func() -> bool: return Save.bag.size() == bag + 1, 2.0), "the fish is landed")
	check(told.any(func(l: String) -> bool: return l == "Landed with Hazel") and t.gestures.fish.has(1), "it says who helped, and the fish is held up: %s" % [told])
	check(await until(func() -> bool: return t.landing.helpers.is_empty(), 3.0), "nobody hangs on after it")
	_mark("landed")

	# Leaving in the middle.
	Save.give({"carrot": 3})
	me().teleport(PIER)
	me().hold_item("carrot")
	h.offer(me(), "carrot", 2)
	_mark("offer_gone")
	check(await until(func() -> bool: return _named("Hazel") == null, 15.0), "Hazel leaves")
	await wait(0.3)
	await _until_mark("left_with", 5.0)
	var count := Save.count("carrot")
	var gone := FileAccess.get_file_as_bytes(sync.path_join("left_with"))[0]      # they may have got them just in time
	check(count == 3 and gone == 0 or count == 1 and (_on_the_way("carrot") == 2 or gone == 2), "nothing is lost when somebody leaves: %d here, %d on the way, %d with them" % [count, _on_the_way("carrot"), gone])
	h.put_away()
	# A delivery that never got its answer waits for them, one that did isn't sent again.
	var token := ""
	for name_: String in ["guest_token"]:
		token = FileAccess.get_file_as_string(sync.path_join(name_))
	h.journal["1".repeat(24)] = {"from": "somebody", "to": token, "item": "carrot", "n": 2, "fish": {}, "state": "sent"}
	h.journal["2".repeat(24)] = {"from": token, "to": "somebody", "item": "plank", "n": 2, "fish": {}, "state": "done"}
	h.journal["3".repeat(24)] = {"from": token, "to": "somebody", "item": "plank", "n": 3, "fish": {}, "state": "back"}
	world.save_world()
	h.load_state(h.save_state())
	_mark("come_back")
	check(await _until_mark("back_done", 25.0), "Hazel comes back")
	await wait(0.4)
	check(h.journal.values().all(func(e: Dictionary) -> bool: return e.from == "somebody" and e.state == "done"), "every ticket of theirs is settled: %s" % [h.journal])
	_mark("end")
	await wait(0.6)


func _on_the_way(item: String) -> int:
	var n := 0
	for e: Dictionary in h.journal.values():
		if e.item == item and e.state in ["sent", "done"] and e.from == Pets.owner_token(1):
			n += int(e.n)
	return n


# ------------------------------------------------------------------ guest

func _guest() -> void:
	Save.player_name = "Hazel"
	await _until_mark("world", 25.0)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest connects")
	if not await until(func() -> bool: return Net.active and world.players.size() == 2 and me() != null, 16.0):
		check(false, "guest is in")
		return
	FileAccess.open(sync.path_join("guest_token"), FileAccess.WRITE).store_string(Save.token.left(64).sha256_text())
	_calm()
	me().teleport(BESIDE)
	var red: Player = world.players[1]
	await wait(0.5)
	_mark("guest_here")

	await _until_mark("offer_one")
	check(await until(func() -> bool: return h.offers.has(1), 3.0) and told.has("Red holds out Carrot"), "guest hears about it: %s" % [told])
	_look_at(red)
	check(await _prompt("E  Take Carrot from Red"), "and can take it")
	await tap("interact")
	h.take(1)
	h._ask_take.rpc_id(1, 1, 5)          # an eager paw asks three times
	check(await until(func() -> bool: return Save.count("carrot") == 1, 4.0), "guest has the carrot")
	await wait(0.5)
	check(Save.count("carrot") == 1 and noted.has("Carrot from Red"), "exactly one")
	await _until_mark("dancing")
	check(await until(func() -> bool: return t.gestures.kind_of(1) == Gestures.DANCE and t.gestures.full(1), 3.0), "guest sees Red dance")
	t.gestures.ask(Gestures.HEART)
	check(await until(func() -> bool: return t.gestures.kind_of(me().id) == Gestures.HEART, 3.0), "and sends a heart back")
	_mark("heart")
	check(await until(func() -> bool: return t.gestures.kind_of(1) == Gestures.NONE, 5.0), "guest sees it end, too")
	_mark("one_done")

	await _until_mark("offer_all")
	await until(func() -> bool: return h.offers.get(1, {}).get("n", 0) == 4, 3.0)
	_look_at(red)
	await _prompt("Take Carrot x4")
	# From too far away first.
	me().teleport(BESIDE - Vector3(0, 0, 6))
	await wait(0.4)
	h._ask_take.rpc_id(1, 1, 20)
	await wait(0.4)
	check(Save.count("carrot") == 1 and noted.has("Come a little closer"), "too far away gets nothing")
	me().teleport(BESIDE)
	await wait(0.4)
	_look_at(red)
	await _prompt("Take Carrot x4")
	await tap("interact")
	check(await until(func() -> bool: return Save.count("carrot") == 5, 4.0), "guest has all five")
	_mark("all_done")

	# Room for three planks only.
	await _until_mark("offer_planks")
	await until(func() -> bool: return h.offers.get(1, {}).get("item", "") == "plank", 3.0)
	Save.pack = {"carrot": 5, "plank": 17, "stone": (Save.slots() - 2) * Items.STACK}
	check(HandOver._room("plank") == 3, "room for three planks")
	_look_at(red)
	await _prompt("Take Plank")
	await wait(0.2)
	await tap("interact")
	check(await until(func() -> bool: return Save.count("plank") == 20, 4.0), "three fit")
	await wait(0.5)
	await _prompt("Take Plank")
	noted.clear()
	await tap("interact")
	await wait(0.4)
	check(Save.count("plank") == 20 and noted.has("Your pack is full"), "a full pack says so")
	_mark("planks_done")

	await _until_mark("your_turn")
	Save.bag = []
	Save._bag_fish(0, 0.31)
	me().hold_item("catch:sprat")
	_look_at(red)
	await _prompt("Hold out Puddle Sprat")
	await tap("interact")
	check(await until(func() -> bool: return Save.bag.is_empty(), 9.0) and await until(func() -> bool: return Save.hand_over[_key()].out.is_empty(), 3.0), "guest's fish is handed over once")
	await _until_mark("fish_done")
	await _until_mark("money")
	await until(func() -> bool: return h.offers.get(1, {}).get("n", 0) == 250, 3.0)
	Save.money = 5
	_look_at(red)
	await _prompt("Take $250")
	await tap("interact")
	check(await until(func() -> bool: return Save.money == 255, 4.0), "guest has $250 more: $%d" % Save.money)
	_mark("money_had")
	await _until_mark("money_done")
	h._paid.rpc_id(1, "9".repeat(24), {})        # a ticket nobody gave out
	h._got.rpc_id(1, "9".repeat(24))
	for odd: Array in [["axe", 1, 0.0], ["carrot", 900, 0.0], ["catch:sprat", 3, 1.0], ["catch:sprat", 1, NAN], [AnimalHome.BASKET, 1, 0.0]]:
		h._hold_out.rpc_id(1, odd[0], odd[1], odd[2])
	t.gestures._ask.rpc_id(1, Gestures.HUG, 1, Vector3.ZERO)
	t.gestures._ask.rpc_id(1, Gestures.POINT, 0, Vector3(900, 0, 0))
	t.gestures._ask.rpc_id(1, 77, 0, Vector3.ZERO)
	await wait(0.6)
	check(t.gestures.kind_of(me().id) == Gestures.NONE, "a hug nobody offered and a far-off point do nothing")
	_mark("nonsense_done")

	await _until_mark("paw_up")
	_empty_hand()
	check(await until(func() -> bool: return t.gestures.kind_of(1) == Gestures.PAW, 3.0), "guest sees the paw")
	_look_at(red)
	check(await _prompt("E  High five Red"), "and what to do")
	await tap("interact")
	check(await until(func() -> bool: return t.gestures.kind_of(me().id) == Gestures.CLAP, 3.0), "high five")
	await _until_mark("paw_again", 45.0)
	await until(func() -> bool: return t.gestures.kind_of(1) == Gestures.PAW, 3.0)
	_look_at(red)
	await _prompt("High five Red")
	await _hold_e(0.6)
	check(await until(func() -> bool: return t.gestures.kind_of(me().id) == Gestures.HUG and t.gestures.kind_of(1) == Gestures.HUG, 3.0), "a hug for both")
	_mark("hugged")

	await _until_mark("pictured", 20.0)
	check(await until(func() -> bool: return Save.pictures.size() == 1, 3.0), "guest keeps the picture too")
	if not Save.pictures.is_empty():
		t.pictures._hang.rpc_id(1, 901, 0, Save.pictures[0])
	await until(func() -> bool: return world.base.pieces[901].data.has("photo"), 3.0)
	me().teleport(BESIDE - Vector3(0, 0, 8))
	await wait(0.4)
	t.pictures._hang.rpc_id(1, 901, 0, "")
	t.pictures._hang.rpc_id(1, 900, 0, "e30=")
	await wait(0.3)
	me().teleport(BESIDE)
	_mark("junk_hung")

	await _until_mark("write")
	main.hud.chat.start()
	await _until_mark("written")
	main.hud.chat.stop()
	await _until_mark("fighting", 30.0)
	me().teleport(Vector3(0.9, Scenery.DECK + 0.1, -58.2))
	await wait(0.4)
	_look_at(red)
	check(await until(func() -> bool:
		_look_at(red)
		return me().hands.prompt.contains("E  Hold on to Red"), 5.0), "guest can hold on")
	press("interact")
	check(await _prompt("Holding on to Red"), "and does")
	await wait(0.5)
	await tap("reel")
	await until(func() -> bool: return red.line != Player.Line.FIGHT, 60.0)
	press("interact", false)
	check(await until(func() -> bool: return noted.any(func(l: String) -> bool: return l.begins_with("You and Red landed a")), 4.0) and Save.bag.is_empty(), "both hear that they did it together, the fish is Red's")
	check(Save.tally.get("landed_together", 0) == 1, "and it counts for both")

	# Take and leave at once.
	await _until_mark("offer_gone", 20.0)
	Save.pack = {}
	me().teleport(BESIDE)
	await wait(0.4)
	await until(func() -> bool: return h.offers.has(1), 3.0)
	h.take(1)
	await get_tree().process_frame
	Net.leave()
	FileAccess.open(sync.path_join("left_with"), FileAccess.WRITE).store_8(Save.count("carrot"))
	await wait(0.3)
	# While away: three tickets of ours are open, and we've had one we'll be sent again.
	await _until_mark("come_back", 20.0)
	var before := Save.count("carrot")
	var key: String = Save.hand_over.keys()[0]
	Save.hand_over[key].out = {"2".repeat(24): {"item": "plank", "n": 2, "fish": {}}, "3".repeat(24): {"item": "plank", "n": 3, "fish": {}}, "4".repeat(24): {"item": "plank", "n": 4, "fish": {}}}
	Save.store()
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest rejoins")
	check(await until(func() -> bool: return Net.active and me() != null, 16.0), "guest is back")
	check(await until(func() -> bool: return Save.hand_over[key].out.is_empty(), 6.0), "every open payment is settled")
	await wait(0.4)
	check(Save.count("plank") == 7, "what was taken stays gone, what wasn't comes back: %d planks" % Save.count("plank"))
	check(Save.count("carrot") >= before + 2 and Save.count("carrot") <= before + 4, "a gift that was under way was waiting: %d, was %d" % [Save.count("carrot"), before])
	_mark("back_done")
	await _until_mark("end", 10.0)


# ------------------------------------------------------------------ the third

func _late() -> void:
	Save.player_name = "Moss"
	await _until_mark("clapped", 60.0)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "third connects")
	if not await until(func() -> bool: return Net.active and world.players.size() == 3 and me() != null, 16.0):
		check(false, "third is in")
		_mark("late_ready")
		return
	_calm()
	me().teleport(LATER)
	await wait(0.5)
	_mark("late_ready")
	var red: Player = world.players[1]
	var hazel := _named("Hazel")
	check(FriendView.others(world).size() == 2 and FriendView.doing(world, red) != "", "the map tells the newcomer about both: %s, %s" % [FriendView.doing(world, red), FriendView.far(me().global_position, red.global_position)])
	check(await until(func() -> bool: return t.gestures.kind_of(1) == Gestures.PAW, 10.0), "a third sees the paw")
	check(await until(func() -> bool: return t.gestures.kind_of(1) == Gestures.HUG and t.gestures.kind_of(hazel.id) == Gestures.HUG, 10.0), "and the hug, on both")
	check(await until(func() -> bool: return Save.pictures.size() == 1 and world.base.pieces.has(901) and world.base.pieces[901].data.get("photo", "") == Save.pictures[0], 20.0), "the third has the picture as well, and sees it on the wall")
	check(await until(func() -> bool: return t.landing.helpers.get(1, []) == [hazel.id], 60.0), "and who holds on to whom")
	check(await until(func() -> bool: return t.gestures.fish.has(1), 60.0), "and the catch held up")
	check(await until(func() -> bool: return h.offers.get(1, {}).get("item", "") == "carrot", 20.0), "and what's held out")
	await _until_mark("end", 60.0)
