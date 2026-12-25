extends Newcomer
## tools/test.sh evening: what somebody new to 0.15.0 stumbled over in one long evening, so that it
## stays mended. Alone, with real keys and clicks where it matters.

var b: Base
var hud: Hud


func _ready() -> void:
	await start()
	Settings.now.pause = 0
	Save.player_name = "Hazel"
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	world.lurker.set_physics_process(false)
	Net.play_solo()
	await get_tree().physics_frame
	b = world.base
	hud = main.hud
	Clock.now = Clock.DAY * 0.2
	await wait(1.0)
	_bar()
	await _bench()
	await _idea()
	await _once()
	await _counter()
	await _dock()
	await _notes()
	_pins()
	_bubbles()
	_bushes()
	await _bay_and_counter()
	Net.leave()
	await get_tree().process_frame
	finish()


## Wood and grass stay in the pack, and a new tool doesn't throw out your dinner.
func _bar() -> void:
	Save.give({"wood": 20, "fibre": 6, "sapling_palm": 2, "stone": 20})
	check(Save.hotbar == ["rod", "", "", "", "", "", "", "", ""], "an armful from the beach goes in the pack, not on the hotbar (%s)" % [Save.hotbar])
	Save.give({"seed_potato": 1, "seed_flax": 1, "coconut": 2, "daisy": 1, "poppy": 1, "seed_pea": 1, "seed_carrot": 1, "grilled_fish": 3, "seed_tomato": 1, "tomato": 1})
	check(Save.hotbar.find("") < 0 and "grilled_fish" in Save.hotbar and not "daisy" in Save.hotbar, "food and seeds do, until it's full, and flowers don't (%s)" % [Save.hotbar])
	Save.give({"axe": 1})
	check("axe" in Save.hotbar and "grilled_fish" in Save.hotbar and "tomato" in Save.hotbar and "coconut" in Save.hotbar, "a new tool takes the place of a seed, not of something to eat (%s)" % [Save.hotbar])
	Save.pack = {}
	Save.tools = ["rod", "hammer"]
	Save.hotbar = ["rod", "hammer", "", "", "", "", "", "", ""]
	Save.changed.emit()


## The names on the cards or rows of the open window, top to bottom, with whether they can be had.
func _titles() -> Array:
	var out: Array = []
	if Controls.block() and hud.panels.kind == "workbench":           # pictures there, and names beside the pointer
		out.append(["Workbench", true])
		for n: Node in hud.panels.find_children("*", "Button", true, false):
			if n.has_meta("makes"):
				var makes: String = n.get_meta("makes")
				out.append([makes if makes.begins_with("rod:") else Items.name_of(makes), String(n.get_meta("locked")).is_empty()])
		return out
	for n: Node in hud.panels.find_children("*", "Label", true, false):
		var words: String = n.text
		if words.begins_with("Idea: ") or words.begins_with("A plan from") or words.begins_with("Find its plan"):
			out[-1][1] = false
		elif Pieces.LIST.values().any(func(i: Dictionary) -> bool: return i.name == words) or Items.LIST.values().any(func(i: Dictionary) -> bool: return i.name == words) or Items.TOOLS.values().any(func(i: Dictionary) -> bool: return i.name == words):
			out.append([words, true])
	return out


func _open_first(list: Array) -> bool:
	var locked := false
	for row: Array in list:
		if row[1] and locked:
			print("     not last: ", row[0], " of ", list.map(func(r: Array) -> String: return ("" if r[1] else "-") + r[0]).slice(-30))
			return false
		locked = locked or not row[1]
	return locked


func _bench() -> void:
	hud.panels.open("workbench")
	await wait(0.2)
	var rows := _titles().slice(1)               # after the window's own name
	check(rows[0][0] == "Plank", "planks are the first thing at a workbench (%s)" % [rows.slice(0, 4)])
	check(_open_first(rows), "and what an idea still has to open comes last")
	hud.panels.close()
	Ideas.bought = {"goggles_snorkel": true}
	hud.panels.brings(Ideas.LIST.goggles_snorkel.get("recipes", []))
	hud.panels.open("workbench")
	await wait(0.2)
	check(_titles()[1][0] == Items.name_of(Ideas.LIST.goggles_snorkel.recipes[0]), "what an idea just brought stands first there, once (%s)" % [_titles().slice(1, 4)])
	hud.panels.close()
	hud.panels.open("workbench")
	await wait(0.2)
	check(_titles()[1][0] == "Plank", "then it's planks again")
	hud.panels.close()


func _idea() -> void:
	var guest := DeedList.row("cafe")
	Ideas.bought = {}
	Settings.put("show_all", true)
	check(DeedList.words(guest).begins_with("Idea: A restaurant, $60 at the shop"), "the tree says to buy the idea")
	me().teleport(world.scenery.shop_spot + Vector3(0, 0.4, 0))
	await wait(0.6)
	Save.money = 60
	hud.panels.open_idea()
	await wait(0.2)
	await click("A restaurant")
	check(await until(func() -> bool: return Ideas.has("cafe"), 3.0), "one click buys it")
	check(DeedList.words(guest).begins_with("Put the restaurant sign"), "then it says only the rest: %s" % DeedList.words(guest))
	hud.panels.close()
	hud.panels.tab = "Structure"
	hud.panels.open("build")
	await wait(0.3)
	check(hud.panels.tab == "Home", "the hammer's window opens where the new piece is (%s)" % hud.panels.tab)
	var card: Button = null
	for n: Node in hud.panels.find_children("*", "Label", true, false):
		if n.text == "Restaurant sign":
			card = n.get_parent().get_parent().get_parent()
	var view := hud.panels._scroll.get_global_rect()
	check(card != null and view.encloses(card.get_global_rect()), "and it's in sight without scrolling")
	check(card != null and (card.get_theme_stylebox("normal") as StyleBoxFlat).border_color == UiKit.GOLD, "with a gold rim")
	check(_open_first(_titles()), "what's still locked comes last")
	hud.panels.close()
	hud.panels.open("build")
	await wait(0.2)
	check(hud.panels._fresh.is_empty(), "the next time it's a window like any other")
	hud.panels.close()


func _spot() -> Vector3:
	for r in range(6, 40, 2):
		for i in 16:
			var a := i * TAU / 16.0
			var at := Vector3(Scenery.SPAWN.x + cos(a) * r, 0, -20.0 + sin(a) * r)
			at.y = world.terrain.height(at.x, at.z)
			if at.y > 0.8 and at.y < 3.0 and b._why_not_free("scoop_bar", at, 0.0).is_empty() and world.terrain.slope(at.x, at.z) < 0.2 and absf(world.terrain.height(at.x, at.z + 3.0) - at.y) < 0.6 and world.terrain.height(at.x, at.z + 3.0) > 0.6:
				return at
	return Vector3.INF


## Of a workbench you want one: once it stands you see it, not the outline of the next.
func _once() -> void:
	var at := _spot()
	Save.give({"wood": 20})
	me().teleport(at + Vector3(0, 0.6, 3.0))
	await wait(0.4)
	me().hold("hammer")
	me().hands.builder.choose("workbench")
	face(at + Vector3.UP * 0.2)
	await wait(0.4)
	await tap("reel")
	await wait(0.4)
	var bench: Base.Piece = null
	for p: Base.Piece in b.pieces.values():
		if p.kind == "workbench":
			bench = p
	check(bench != null, "a workbench stands (%s)" % me().hands.builder.why)
	if bench == null:
		return
	face(bench.pos + Vector3.UP * 0.6)
	await wait(0.3)
	check(me().hands.builder.kind.is_empty() and me().hands.prompt == "E  Workbench", "the hammer has let go of it, and the bench says what it is (%s, %s)" % [me().hands.builder.kind, me().hands.prompt])
	await tap("take_down")
	await wait(0.4)
	check(not b.pieces.has(bench.id), "X still takes it away")
	check(Pieces.ONCE.all(func(kind: String) -> bool: return Pieces.LIST.has(kind)), "every piece on that list exists (%s)" % [Pieces.ONCE.filter(func(kind: String) -> bool: return not Pieces.LIST.has(kind))])


## The ice cream counter says what goes in, also to somebody who still holds the hammer.
func _counter() -> void:
	var at := _spot()
	b.load_state([[1, "scoop_bar", Vector3i.ZERO, 0, at, 0.0, {}], [2, "cafe_board", Vector3i.ZERO, 0, at + Vector3(4.5, 0, 0), 0.0, {}]])
	me().teleport(at + Vector3(0, 0.6, 2.4))
	me().hold("hammer")
	me().hands.builder.choose("")
	await wait(0.4)
	face(b.pieces[1].node.to_global(ScoopLooks.PARTS[0]))
	await wait(0.3)
	check(me().hands.prompt.begins_with("The press makes juice"), "with the hammer in the paws the press says what goes in (%s)" % me().hands.prompt)
	me().hands.builder.choose("stool")
	await wait(0.2)
	check(not me().hands.prompt.begins_with("The press"), "with a piece on it, it's about building")
	me().hands.builder.choose("")
	me().teleport(at + Vector3(4.5, 0.6, 2.4))
	await wait(0.4)
	face(b.pieces[2].pos + Vector3.UP * 1.2)
	await wait(0.3)
	check(me().hands.prompt.begins_with("Your own menu"), "and so does the menu board (%s)" % me().hands.prompt)
	await tap("take_down")
	await wait(0.4)
	check(not b.pieces.has(2), "where X is the hammer's, not a line of the menu")
	b.load_state([])
	me().hold("rod")


## Looking into an empty dock says what goes in it, wherever you look, not only at its frame.
func _dock() -> void:
	var dock := Vector3i(1, 0, -16)
	b.load_state([[1, "boat_dock", dock, 0, Vector3.ZERO, 0.0, {}]])
	me().teleport(Vector3(0.0, Scenery.DECK + 0.1, dock.z * 3.0))
	me().hold("rod")
	await wait(0.6)
	face(b.pieces[1].at() + Vector3(0.2, -0.9, 0.0))
	await wait(0.3)
	check(me().hands.prompt == "E  Build the Acorn", "looking into the middle of an empty dock (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.2)
	check(hud.panels.kind == "dock", "E opens it")
	hud.panels.close()
	me().yaw += PI
	await wait(0.3)
	check(me().hands.prompt != "E  Build the Acorn", "with our back to it, it's quiet")
	b.load_state([])


func _notes() -> void:
	hud.note("", 0.0)
	hud._places = {}
	hud._cast_tip = false
	world.zone_entered.emit("Kelp Shelf")
	check(hud._note.text == "Kelp Shelf", "the name of a place comes up")
	hud.note("", 0.0)
	world.zone_entered.emit("Kelp Shelf")
	check(hud._note.text.is_empty(), "but not again a minute later")
	# The day first, then how the restaurant did.
	Cosy.morning = ""
	b.woke_up.emit()
	world.cafe.told.emit("The restaurant yesterday: 3 guests, $140 in")
	check(hud._note.text.begins_with("Day "), "waking up you read which day it is (%s)" % hud._note.text)
	check(await until(func() -> bool: return hud._note.text.begins_with("The restaurant yesterday"), 8.0), "and then how the restaurant did")
	# The first time we get hungry it says what helps, once. And nobody is told about the hammer all day.
	Net.set_rule("hunger", 1.0)
	hud.note("", 0.0)
	Save.food = 12.0
	check(await until(func() -> bool: return hud._note.text.begins_with("You're hungry") and hud._note_left > 0.0, 4.0), "hungry for the first time: it says what helps (%s)" % hud._note.text)
	hud.note("", 0.0)
	await wait(2.5)
	check(not (hud._note.text.begins_with("You're hungry") and hud._note_left > 0.0), "once is enough")
	Net.set_rule("hunger", 0.0)
	Save.food = 90.0
	Save.log_book = {"0": {"count": 1, "best": 0.4}}
	Save.tally["sold"] = 10.0
	Save.tools = ["rod"]
	Ideas.bought = {}
	b.load_state([])
	hud.note("", 0.0)
	var asked := []
	for i in 12:
		await wait(0.4)
		if hud._note_left > 0.0:
			asked.append(hud._note.text)
	check(asked.is_empty() and not hud.first_line.visible, "after the first fish nobody is told what to do (%s)" % [asked])
	Save.tools = ["rod", "hammer"]
	hud.note("", 0.0)
	# A window covers the middle of the screen: what comes up meanwhile is read at its foot.
	hud.note("Smoke rises from the kiln", 3.0)
	hud.panels.open("pack")
	await wait(0.2)
	check(not hud._note.visible, "no note pokes out from behind a window")
	hud.note("You're full", 3.0)
	await wait(0.1)
	check(hud.panels._info.text == "You're full", "what comes up while one is open stands at its foot (%s)" % hud.panels._info.text)
	hud.panels.close()
	await wait(0.2)
	check(hud._note.visible and hud._note_left > 1.0, "and is still there when it's closed")
	hud.note("", 0.0)


## The pins of the neighbours sit on what they wear, not in the air beside it.
func _pins() -> void:
	var ball := Soft.new()
	ball.ball(Figure.HEAD, Vector3.ONE * 0.4, Color.WHITE)
	var at := Figure.HEAD + Vector3(0.5, 0.4, -0.3)
	check(absf(NeighbourPeople._on_what_they_wear(ball, at).distance_to(Figure.HEAD) - 0.4) < 0.03, "a pin goes to the surface of a hat")
	check(NeighbourPeople._on_what_they_wear(Soft.new(), at) == at, "and stays where it was meant to be when there's nothing")


## Speech bubbles stay off the money, off the lines on the right and off each other.
func _bubbles() -> void:
	var b1 := SpeechBubble.new()
	SpeechBubble.taken = [Rect2(0, 0, 200, 120), Rect2(900, 60, 380, 100)]
	check(is_equal_approx(b1._off_the_hud(Rect2(100, 60, 200, 40), 1280.0), 108.0), "over the money it moves to the right of it")
	check(is_equal_approx(b1._off_the_hud(Rect2(850, 80, 200, 40), 1280.0), -158.0), "over the lines on the right it moves to the left of them")
	check(b1._off_the_hud(Rect2(400, 60, 200, 40), 1280.0) == 0.0, "in between it stays")
	b1.free()


## A shrub steps aside for what's set down in it, and comes back.
func _bushes() -> void:
	var bushes: Bushes = world.get_children().filter(func(n: Node) -> bool: return n is Bushes)[0]
	var some: Array = bushes._spots.values().reduce(func(all: Array, more: Array) -> Array: return all + more, [])
	check(some.size() > 20, "%d shrubs on the two islands" % some.size())
	var at: Vector3 = some[0][2].origin
	b.load_state([[1, "stool", Vector3i.ZERO, 0, at + Vector3(0.3, 0.05, 0), 0.7, {}]])
	bushes.settle()
	check(bushes._aside.size() >= 1 and bushes._aside[0][2].origin == at, "a stool in a shrub: the shrub steps aside")
	b.load_state([])
	bushes.settle()
	check(bushes._aside.is_empty(), "and is back when the stool is gone")
	# The same for the meadow: no daisy grows through a bed.
	var blades: Array = bushes._meadow.values().reduce(func(all: Array, more: Array) -> Array: return all + more, [])
	var here: Vector3 = blades[0][2].origin
	b.load_state([[1, "planter", Vector3i.ZERO, 0, here + Vector3(0.4, 0.02, 0.2), 0.4, {}]])
	bushes.settle()
	var through: Array = blades.filter(func(one: Array) -> bool: return one[2].origin.distance_to(here + Vector3(0.4, 0.02, 0.2)) < 0.5 and not one in bushes._aside)
	check(blades.size() > 2000 and bushes._aside.size() >= 1 and through.is_empty(), "nothing of the meadow grows through a bed (%d of %d step aside)" % [bushes._aside.size(), blades.size()])
	b.load_state([])
	bushes.settle()
	check(bushes._aside.is_empty(), "and it's back when the bed is gone")


## A counter near the pier, with the bay at its fullest: nobody swims through a boat or queues in the tea stall.
func _bay_and_counter() -> void:
	var bay := world.bay
	for at: Vector3 in [Vector3(6.0, 0, -23.0), Vector3(-6.0, 0, -25.0), Vector3(-9.0, 0, -26.5), Vector3(0, Scenery.DECK, -36.0), Vector3(0, Scenery.DECK, -52.0)]:
		if at.y == 0.0:
			at.y = world.terrain.height(at.x, at.z)
		b.load_state([[1, ScoopData.BAR, Vector3i.ZERO, 0, at, PI, {"press": {"fruit": "cherry", "whole": 0, "glasses": 3}}]])
		bay.folk.reset()
		bay.earned = 6
		bay._places()
		bay.step = 6
		bay._settle()
		bay.publish()
		bay._wait = 9999.0
		await wait(0.7)
		var bar: Base.Piece = b.pieces[1]
		var w := world.scoop.way(bar)
		await wait(0.6)
		# It looks round again after half a second on the clock on the wall, and a test runs ahead of that.
		var began := Time.get_ticks_msec()
		while Time.get_ticks_msec() < began + 600:
			await get_tree().process_frame
		w = world.scoop.way(bar)
		var bad := PackedStringArray()
		for i in w.spots.size():
			if bay.lies_at(w.spots[i], 0.4):
				bad.append("place %d" % i)
			for plan: Dictionary in [w.way_in(i, 0.0), w.way_in(i, 1.0), w.way_in(i, -1.0), w.way_out(w.spots[i], i, 0.5)]:
				for p: Vector3 in plan.get("points", PackedVector3Array()):
					if bay.lies_at(p, 0.3):
						bad.append("way %d at %.1f, %.1f" % [i, p.x, p.z])
						break
		check(not w.spots.is_empty() and bad.is_empty(), "a counter at %.0f, %.0f: %d in the queue, %s, clear of boats and the tea stall (%s)" % [at.x, at.z, w.spots.size(), "over the edge" if w.hop.is_finite() else "from the beach", ", ".join(bad) if w.why.is_empty() else w.why])
		if w.hop.is_finite():
			check(not world.cafe.guests._berth_free(Vector3(w.hop.x, 0.28, w.hop.z)), "and no guest ties up where they pop up")
			var near := BayFolk.SEATS.keys().filter(func(slot: String) -> bool:
				var spot := bay.folk._spot(slot)
				return bay.folk._free(spot) and (spot.at as Vector3).distance_to(at) < 2.3)
			check(near.is_empty(), "nobody sits down right beside the counter (%s)" % [near])
	# And a houseboat that comes to lie right where they swim.
	var here := Vector3(6.0, world.terrain.height(6.0, -23.0), -23.0)
	b.load_state([[1, ScoopData.BAR, Vector3i.ZERO, 0, here, PI, {"press": {"fruit": "cherry", "whole": 0, "glasses": 3}}]])
	await wait(0.7)
	var before := world.scoop.way(b.pieces[1])
	await wait(0.6)
	before = world.scoop.way(b.pieces[1])
	var middle: Vector3 = Vector3(before.land.x, 0, before.land.z) + before.out * 13.0
	var ship := world.shipyard._new_ship(world.shipyard._next_id, middle, 0.0, Ship.WILLOW)
	ship.berth = Ship.Berth.FREE
	await wait(0.4)
	var close := func() -> float:
		var least := INF
		var trail: PackedVector3Array = world.scoop.way(b.pieces[1]).way_in(0, 0.0).points
		for i in trail.size() - 1:
			var at := Geometry3D.get_closest_point_to_segment(ship.global_position, trail[i], trail[i + 1])
			least = minf(least, Vector2(at.x - ship.global_position.x, at.z - ship.global_position.z).length())
		return least
	check(await until(func() -> bool: return close.call() > 3.4, 4.0), "a houseboat lies in their way: they come round it (%.1f m from her middle)" % close.call())
	world.shipyard.reset()
	# The old turtle, steered right up to the pier: neither swimmers nor boats go through it.
	var old := world.crumpet
	old.plan = {"at": Vector2(middle.x, middle.z), "yaw": 0.0, "legs": [], "until": floorf(Clock.now / Clock.DAY) + 1.1}
	check(await until(func() -> bool: return old.global_position.distance_to(Vector3(middle.x, old.global_position.y, middle.z)) < 1.0, 4.0), "Crumpet lies in the bay (%s)" % old.global_position)
	var through := func() -> bool:
		var trail: PackedVector3Array = world.scoop.way(b.pieces[1]).way_in(0, 0.0).get("points", PackedVector3Array())
		for i in trail.size() - 1:
			if trail[i].y < 0.1 and old.blocks(trail[i], trail[i + 1], 0.4):
				return true
		return trail.is_empty()
	check(await until(func() -> bool: return not through.call(), 4.0), "swimmers come round it")
	check(old.blocks(old.global_position + Vector3(20, 0, 0), old.global_position + Vector3(-20, 0, 0)) and not old.blocks(old.global_position + Vector3(20, 0, 14), old.global_position + Vector3(-20, 0, 14)) and not world.cafe.guests._berth_free(old.global_position), "and no boat rows through it or ties up in it")
	old.plan = {}
	b.load_state([])
	await wait(0.6)
	bay.folk.reset()
	bay.step = 0
	bay.earned = 0
	bay._settle()
	bay.publish()
