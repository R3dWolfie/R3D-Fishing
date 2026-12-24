extends Newcomer
## The first half hour of somebody who knows block games and nothing about this one. It only does
## what such a player would try or what the screen says, and writes down every word they read, with
## the time beside it. Not a test with a RESULT that matters: read it. R3D_KEYS=block
## tools/test.sh watch [--as=builder|explorer|quick|reader]

var how_ := "builder"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--as="):
			how_ = arg.trim_prefix("--as=")
	seed(hash(how_))
	await start()
	Save.player_name = "Moss"
	say("title: %s" % " | ".join(window_words()))
	main.menu._play_tab = "Singleplayer"
	main.menu._start(1)
	await until(func() -> bool: return world.me != null, 10.0)
	begin_watch()
	world.lurker.set_physics_process(false)
	await wait(2.0)
	say("arrived at %s, looks round" % me().global_position)
	for i in 4:
		me().yaw += PI * 0.5
		await wait(0.8)
	await _keys_first()
	await call("_" + how_)
	say("END %d fish, $%d, %d pieces, pack %s, done %s" % [Save.bag.size(), Save.money, world.base.pieces.size(), Save.pack, world.deeds._done.keys()])
	finish()


## What a player of block games does first: the pack, a tree, the ground.
func _keys_first() -> void:
	say("presses E")
	await tap("log")
	await wait(0.4)
	read_window()
	say("E again")
	await tap("log")
	await wait(0.2)
	if not main.hud.panels.kind.is_empty():
		say("STUCK the pack is still open")
		await close_window()
	say("Tab")
	await tap("friends")
	await wait(0.4)
	read_window()
	await tap("friends")
	await wait(0.2)
	var tree := _nearest_node(["palm", "pine"])
	if tree.is_finite():
		say("goes to a tree at %s and hits it" % tree)
		await walk_to(tree, 1.6, 30.0)
		face(tree + Vector3.UP * 1.0)
		await wait(0.4)
		press("hit")
		await wait(1.6)
		press("hit", false)
		say("  the tree says: %s" % _line())


func _line() -> String:
	return "%s || %s || %s" % [main.hud._prompt.text.replace("\n", " / "), main.hud._build_hint.text.replace("\n", " / "), main.hud._note.text if main.hud._note_left > 0.0 else ""]


func _nearest_node(kinds: Array) -> Vector3:
	var h := world.harvest
	var best := Vector3.INF
	for i in h.kinds.size():
		if h.kinds[i] in kinds and h._there[i] != 0 and (h.spots[i] as Vector3).y > 0.4 and h.spots[i].distance_to(me().global_position) < best.distance_to(me().global_position):
			best = h.spots[i]
	return best


func _gather(kinds: Array, n: int) -> void:
	for k in n:
		var at := _nearest_node(kinds)
		if not at.is_finite():
			say("STUCK no %s to be seen" % [kinds])
			return
		await walk_to(at, 1.3, 25.0)
		face(at + Vector3.UP * 0.15)
		await wait(0.25)
		if k == 0:
			say("  %s says: %s" % [kinds, _line()])
		var before := Save.pack.duplicate()
		await tap("hit" if k % 2 == 0 else "interact")
		await wait(0.35)
		if before == Save.pack and k == 0:
			say("HESITATES nothing happened at %s: %s" % [kinds, _line()])


func _fish(n: int) -> void:
	await walk_to(Vector3(0, 0, -31), 1.2, 60.0)          # the foot of the pier: you see where you walk
	await walk_to(Vector3(0, 0, -46), 1.2, 60.0)
	await walk_to(Vector3(0, 0, -57), 1.2, 40.0)
	if not me().held == "rod":
		await take_up("rod")
	me().yaw = 0.0
	me().pitch = -0.2
	for i in n:
		await cast_to(0.6, 4.0)
		say("fish %d: %s" % [i + 1, await fish_once(50.0)])


func _make(item: String) -> bool:
	await tap("log")
	await wait(0.5)
	for x: Button in main.hud.panels.find_children("*", "Button", true, false):
		if x.get_meta("makes", "") == item:
			await click_on(x)
			await wait(0.3)
			say("makes %s, foot says: %s" % [item, main.hud.panels._info.text])
			await tap("log")
			await wait(0.2)
			return true
	say("HESITATES no %s in the pack: %s" % [item, " | ".join(window_words()).left(300)])
	await tap("log")
	return false


## In an open window with pictures: click this one so many times.
func _click_makes(item: String, times: int) -> bool:
	for i in times:
		var found: Button = null
		for x: Button in main.hud.panels.find_children("*", "Button", true, false):
			if x.get_meta("makes", "") == item and not x.is_queued_for_deletion():
				found = x
		if found == null:
			say("HESITATES no %s to click in %s" % [item, main.hud.panels.kind])
			return false
		await click_on(found)
		await wait(0.25)
	return true


func _sell() -> void:
	await walk_to(world.scenery.shop_spot, 1.0, 90.0)
	face(world.scenery.shopkeeper.global_position + Vector3.UP * 0.9)
	await wait(0.4)
	say("  the shop says: %s" % _line())
	await tap("interact")
	await wait(0.4)
	read_window()
	if main.hud.panels.kind == "shop":
		for n: Node in _windows():
			if n is Button and n.text.begins_with("Sell"):
				await click_on(n)
				break
	await close_window()


func _place(item: String, at: Vector3) -> void:
	if not Save.hotbar.has(item) and not me().hold_item(item):
		say("HESITATES %s isn't on the hotbar" % item)
		return
	await take_up(item)
	me().teleport(at + Vector3(0, 0.4, 2.2)) if at.distance_to(me().global_position) > 40.0 else await walk_to(at + Vector3(0, 0, 2.2), 0.8, 40.0)
	face(at)
	await wait(0.4)
	say("  with %s in hand: %s" % [item, _line()])
	await tap("reel")
	await wait(0.5)
	say("  after the click: %s, %d pieces stand" % [_line(), world.base.pieces.size()])


func _flat() -> Vector3:
	for r in range(5, 40, 2):
		for i in 16:
			var a := i * TAU / 16.0
			var at := Vector3(Scenery.SPAWN.x + cos(a) * r, 0, -18.0 + sin(a) * r)
			at.y = world.terrain.height(at.x, at.z)
			if at.y > 0.9 and at.y < 3.0 and world.base.why_not("workbench", Vector3i.ZERO, 0, at, 0.0).is_empty() and world.terrain.slope(at.x, at.z) < 0.18:
				return at
	return Scenery.SPAWN


func _builder() -> void:
	await _gather(["driftwood"], 8)
	await _gather(["pebbles", "pebble", "stones"], 4)
	await _gather(["tuft"], 6)
	say("pack %s" % Save.pack)
	await _make("axe")
	var tree := _nearest_node(["palm", "pine"])
	await walk_to(tree, 1.6, 30.0)
	face(tree + Vector3.UP)
	await wait(0.3)
	say("  tree with an axe made: %s" % _line())
	if me().held != "axe":
		await tap("interact")
		await wait(0.3)
		say("  after a right click: held %s, %s" % [me().held, _line()])
	press("hit")
	await wait(9.0)
	press("hit", false)
	say("chopped, pack %s" % Save.pack)
	await _make("piece:workbench")
	var at := _flat()
	await _place("piece:workbench", at)
	await tap("interact")
	await wait(0.4)
	read_window()
	await _click_makes("plank", 3)
	await close_window()
	say("pack %s" % Save.pack)
	await tap("friends")
	await wait(0.4)
	read_window()
	await tap("friends")
	# More wood, for a hut: three trees and what lies about.
	for n in 3:
		var next_tree := _nearest_node(["palm", "pine"])
		if not next_tree.is_finite():
			break
		await walk_to(next_tree, 1.6, 30.0)
		face(next_tree + Vector3.UP)
		if me().held != "axe":
			await take_up("axe")
		await wait(0.2)
		press("hit")
		await wait(6.0)
		press("hit", false)
	await _gather(["driftwood"], 8)
	say("pack %s" % Save.pack)
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == "workbench":
			await walk_to(p.at() + Vector3(0, 0, 1.6), 0.6, 40.0)
			face(p.at() + Vector3.UP * 0.6)
			await wait(0.3)
			await tap("interact")
			await wait(0.4)
	read_window()
	await _click_makes("plank", 12)
	await _click_makes("piece:floor", 2)
	await _click_makes("piece:wall", 2)
	await close_window()
	say("pack %s, hotbar %s" % [Save.pack, Save.hotbar])
	await _place("piece:floor", at + Vector3(4, 0, 0))
	await _place("piece:floor", at + Vector3(4, 0, -3))
	await _place("piece:wall", at + Vector3(4, 0, -1.6))
	say("takes the wall down again")
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == "wall":
			face(p.at() + Vector3.UP * 1.0)
			await wait(0.3)
			say("  looking at the wall: %s" % _line())
			await tap("take_down")
			await wait(0.4)
	say("pack %s" % Save.pack)
	await _make("piece:campfire")
	await _fish(2)
	await _sell()
	await tap("friends")
	await wait(0.4)
	read_window()
	await tap("friends")
	say("waits for the evening")
	Clock.now += Clock.DAY * 0.45
	await wait(4.0)
	say("  %s" % _line())


## The other end of the half hour: somebody with a floor and some wood reads the book and does what
## it says, one thing after the other, till the first morning.
func _reader() -> void:
	await _fish(2)
	await _sell()
	say("(fifteen minutes of picking things up go by)")
	Save.give({"wood": 30, "stone": 20, "fibre": 20, "plank": 20})
	Save.tools = ["rod", "axe"]
	Save.money += 60
	var at := _flat()
	for turn in 9:
		await tap("friends")
		await wait(0.4)
		var three := BookPage.three(world)
		say("the book: %s" % " / ".join(three.map(func(one: Dictionary) -> String: return "%s: %s" % [DeedList.title(one), DeedList.words(one)])))
		await tap("friends")
		await wait(0.2)
		var did := false
		for one: Dictionary in three:
			if not _did.has(one.id) and has_method("_do_" + one.id):
				_did[one.id] = true
				say("-- %s" % DeedList.title(one))
				await call("_do_" + one.id, at)
				at += Vector3(0, 0, 0)
				did = true
				break
		if not did:
			say("nothing left it knows how to do")
			break
		await wait(1.5)
		say("done now: %s" % [world.deeds._done.keys()])


var _did := {}


func _spot_for(kind: String, near: Vector3) -> Vector3:
	for r in range(3, 14):
		for i in 12:
			var a := i * TAU / 12.0
			var at := near + Vector3(cos(a) * r, 0, sin(a) * r)
			at.y = world.terrain.height(at.x, at.z)
			if at.y > 0.7 and world.base.why_not(kind, Vector3i.ZERO, 0, at, 0.0).is_empty():
				return at
	return near


func _do_wood(_at: Vector3) -> void:
	await _gather(["driftwood"], 3)


func _do_bench(at: Vector3) -> void:
	if await _make("piece:workbench"):
		await _place("piece:workbench", at)


func _do_idea(_at: Vector3) -> void:
	await walk_to(world.scenery.shop_spot, 1.0, 90.0)
	face(world.scenery.shopkeeper.global_position + Vector3.UP * 0.9)
	await wait(0.4)
	await tap("interact")
	await wait(0.4)
	await click_on(button("Ideas"))
	await wait(0.4)
	read_window()
	var card := button("", "Windows")
	if card == null:
		say("HESITATES no card says Windows")
	else:
		await click_on(card)
		await wait(0.4)
	read_window()
	await close_window()


func _do_roof(at: Vector3) -> void:
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == "workbench":
			await walk_to(p.at() + Vector3(0, 0, 1.6), 0.6, 40.0)
			face(p.at() + Vector3.UP * 0.6)
			await wait(0.3)
			await tap("interact")
			await wait(0.4)
	await _click_makes("piece:floor", 1)
	await _click_makes("piece:wall", 2)
	await _click_makes("piece:roof", 1)
	await close_window()
	say("pack %s hotbar %s" % [Save.pack, Save.hotbar])
	var floor_at := _spot_for("workbench", at)
	await _place("piece:floor", floor_at)
	var stands: Base.Piece = null
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == "floor":
			stands = p
	if stands == null:
		return
	me().teleport(stands.at() + Vector3(0, 0.4, 0))
	for look: Vector3 in [Vector3(1.4, 1.0, 0), Vector3(-1.4, 1.0, 0)]:
		await take_up("piece:wall")
		face(stands.at() + look)
		await wait(0.4)
		say("  wall: %s" % _line())
		await tap("reel")
		await wait(0.4)
	await take_up("piece:roof")
	face(stands.at() + Vector3(1.0, 2.8, 0))
	await wait(0.4)
	say("  roof: %s" % _line())
	await tap("reel")
	await wait(0.4)
	say("  %d pieces: %s" % [world.base.pieces.size(), world.base.pieces.values().map(func(p: Base.Piece) -> String: return p.kind)])


func _do_bed(at: Vector3) -> void:
	await _make("piece:bed")
	var bed := _spot_for("bed", at)
	await _place("piece:bed", bed)
	Clock.now += Clock.DAY * 0.5
	await wait(1.0)
	face(bed + Vector3.UP * 0.4)
	await wait(0.4)
	say("  at the bed in the evening: %s" % _line())
	await tap("interact")
	await wait(3.0)
	say("  in it: %s, asleep %s" % [_line(), me().asleep])
	await wait(8.0)
	say("  later: day %d, %s, asleep %s" % [Clock.day(), _line(), me().asleep])
	await tap("up")
	await wait(1.0)


func _do_cook(at: Vector3) -> void:
	if await _make("piece:campfire"):
		var fire := _spot_for("campfire", at)
		await _place("piece:campfire", fire)
		await wait(0.4)
		say("  at the fire: %s" % _line())
		await tap("interact")
		await wait(0.4)
		read_window()
		await close_window()


func _do_farm(at: Vector3) -> void:
	if await _make("piece:planter"):
		var bed := _spot_for("planter", at)
		await _place("piece:planter", bed)
		Save.give({"seed_radish": 2})
		say("(two radish seeds from the shop)")
		await wait(0.4)
		say("  at the planter: %s" % _line())
		await take_up("seed_radish")
		await wait(0.4)
		say("  with seeds: %s" % _line())
		await tap("reel")
		await wait(0.6)
		say("  after a right click: %s" % _line())


func _do_harvest(at: Vector3) -> void:
	await _make("can")
	say("  the can is on the hotbar: %s, %s" % [Save.hotbar, _line()])
	if Save.hotbar.has("can"):
		await take_up("can")
		await wait(0.3)
		say("  with a can: %s" % _line())
	var _x := at


func _explorer() -> void:
	await _fish(3)
	await _sell()
	await tap("friends")
	await wait(0.4)
	read_window()
	await tap("friends")
	say("talks to whoever is on the pier, jumps in the water")
	await walk_to(Vector3(0, 0, -50), 1.5, 60.0)
	await walk_to(Vector3(5, 0, -50), 1.0, 10.0)
	await wait(1.0)
	say("  in the water: %s" % _line())
	press("down")
	await wait(2.5)
	press("down", false)
	say("  under it: %s" % _line())
	press("up")
	await wait(4.0)
	press("up", false)
	await tap("map")
	await wait(0.4)
	read_window()
	await tap("map")
	await _gather(["daisy", "poppy", "tulip", "tuft", "kelp"], 4)
	say("pack %s" % Save.pack)


func _quick() -> void:
	await _fish(1)
	await _gather(["driftwood"], 6)
	await _gather(["pebbles", "pebble", "stones"], 3)
	await _gather(["tuft"], 3)
	await _make("axe")
	await _sell()
	say("buys the first idea there is")
	await walk_to(world.scenery.shop_spot, 1.0, 40.0)
	main.hud.panels.open_idea()
	await wait(0.4)
	read_window()
	await close_window()
	say("drops something with Q")
	for item: String in Save.hotbar:
		if item and item not in Items.HOTBAR:
			await take_up(item)
			await tap("drop")
			await wait(0.5)
			say("  %s: %s" % [item, _line()])
			break
	await tap("pick")
	await wait(0.2)
	say("  middle click: held %s %s" % [me().held, me().held_item])
