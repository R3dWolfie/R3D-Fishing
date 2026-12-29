extends Bot
## The way down to all four lens pieces, and what the deep places do, alone and with a friend.

const HOUSE_CELL := Vector3i(1, 0, -18)
const PORT := 19961

var yard: Shipyard
var ship: Ship
var house: Base.Piece
var role := "solo"
var sync := ""
var port := PORT
var heard: Array[String] = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	port = coop_port(PORT)
	await start()
	yard = world.shipyard
	yard.said.connect(func(words: String) -> void: heard.append(words))
	world.base.said.connect(func(words: String) -> void: heard.append(words))
	if role == "host":
		await _host()
	elif role == "guest":
		await _guest()
	else:
		await _solo()
	finish()


func _rules() -> void:
	Net.set_rule("hunger", 0.0)
	Net.set_rule("thirst", 0.0)
	Net.set_rule("scary", false)
	Net.set_rule("free_ideas", true)
	world.lurker.set_physics_process(false)


func _solo() -> void:
	Net.play_solo()
	_rules()
	await wait(0.3)
	me().angler.message.connect(func(words: String) -> void: heard.append(words))
	_places()
	await _shine()
	await _old_worlds()
	if not await _buy_ship():
		return
	await _first_two()
	await _smokers()
	await _warm_water()
	await _line_it()
	await _the_well()
	await _lanterns()
	await _shells()
	await _made_of_it()
	await _fish()
	await _words()
	await _keep()
	Net.leave()


## The clue: the next piece shines, so it can be seen from home at night.
func _shine() -> void:
	var g := world.goal
	var was := Clock.now
	var words: Array[String] = []
	g.shine.seen.connect(func(line: String) -> void: words.append(line))
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -52))
	Clock.now = Clock.DAY * 3.3
	await wait(0.3)
	check(g.shine.piece == 0 and g.shine.glow == 0.0 and not g.shine._parts[0].visible and words.is_empty(), "by day there's no light over the water")
	Clock.now = Clock.DAY * 3.8
	await wait(0.4)
	check(g.shine.glow == 1.0 and g.shine._parts[0].visible and Vector2(g.shine.position.x, g.shine.position.z) == SeaMap.LENS[0].at, "at night the first piece shines out of the sea")
	check(words == ["Something shines out of the sea in the east"], "and it says where, once (%s)" % [words])
	g._apply([true, false, false, false], false)
	await wait(0.4)
	check(g.shine.piece == 1 and words.size() == 2 and words[1].ends_with("north west"), "then the next one does (%s)" % [words])
	g._apply([true, true, true, true], false)
	await wait(0.2)
	check(not g.shine.visible, "with all four back nothing shines")
	g.reset()
	Clock.now = was


## What the map offers, as numbers.
func _places() -> void:
	var h := world.harvest
	var baked: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/map/places.json"))
	var stones := 0
	var deepest := 0.0
	var shells := 0
	for i in range(baked.nodes.size(), h.spots.size()):
		if h.kinds[i] == DeepData.STONE:
			stones += 1
			deepest = maxf(deepest, -h.spots[i].y)
		elif h.kinds[i] == DeepData.PEARL_NODE:
			shells += 1
	var same := true
	for i in baked.nodes.size():
		same = same and not h.kinds[i] in [DeepData.STONE, DeepData.PEARL_NODE]
	# And whatever later rounds add comes after these, so their numbers stay too.
	for i in stones + shells:
		same = same and h.kinds[baked.nodes.size() + i] in [DeepData.STONE, DeepData.PEARL_NODE]
	check(same and h.spots.size() >= baked.nodes.size() + stones + shells, "new things to gather come after the %d baked ones" % baked.nodes.size())
	check(stones >= 24 and deepest < DeepData.SAFE[1] - 2.0, "%d heaps of warm stones, all above %.0f m, so the thicker shell reaches them" % [stones, deepest])
	check(stones * 2 >= DeepData.HEARTH.cost.warm_stone * 3, "enough stones for more than one lining")
	check(shells >= 7, "%d wish shells on the floor of the Well" % shells)
	check(world.deep.plumes.size() >= 20, "%d chimneys with warm water over them" % world.deep.plumes.size())
	var heavy := PackedStringArray()
	var fine := true
	for pair: Array in [["chimney", DeepLooks.chimney(), 5200], ["mittens", DeepLooks.mittens(), 6500], ["crab", DeepLooks.crab(), 5600], ["lantern", DeepLooks.lantern(), 2200]]:
		var triangles: int = pair[1].surface_get_array_len(0) / 3
		heavy.append("%s %d" % [pair[0], triangles])
		fine = fine and triangles <= int(pair[2])
	check(fine, "triangles each: %s" % ", ".join(heavy))
	for i in 4:
		var deep := -world.goal._nodes[i].position.y
		print("NOTE  lens %d lies %.1f m down" % [i + 1, deep])
	check(-world.goal._nodes[2].position.y < DeepData.SAFE[1] and -world.goal._nodes[3].position.y < DeepData.SAFE[2] - 2.0, "the thicker shell is enough for lens 3 and the lining for lens 4")


## A ship from before the lining, and one that has only the lining.
func _old_worlds() -> void:
	var old := yard._new_ship(90, Vector3(40, -0.1, -90), 0.0)
	var card := yard._card(old)
	card.erase("hearth")
	card.erase("fits")                # each upgrade stood by itself then
	card["shell"] = true
	yard._apply(old, card)
	check(not old.hearth and is_equal_approx(old.depth_limit(), 120.0), "a Walnut from an older world keeps its 120 m")
	card["hearth"] = true
	card["shell"] = false
	yard._apply(old, card)
	check(is_equal_approx(old.depth_limit(), 200.0), "the lining works by itself")
	yard.reset()


func _buy_ship() -> bool:
	me().teleport(Vector3(0.67, 1.34, -54))
	Net.set_rule("free_building", true)
	world.base.build(ShipDock.HOUSE, HOUSE_CELL, 2, Vector3.ZERO, 0.0)
	await wait(0.25)
	house = world.base.piece_in(Base.key(HOUSE_CELL, 1))
	if house == null:
		check(false, "a boathouse on the pier")
		return false
	yard.buy(house.id, "build", Shipyard.price(Ship.KINDS.walnut.cost))
	await wait(0.25)
	ship = yard.moored(house.id)
	ship.build_left = 0.1
	var ready := await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 3.0)
	Net.set_rule("free_building", false)
	check(ready and is_equal_approx(ship.depth_limit(), 60.0), "a new Walnut is safe to 60 m")
	heard.clear()
	Save.pack = Shipyard.UPGRADES.shell.cost.duplicate()
	yard.buy(ship.id, "shell", Shipyard.UPGRADES.shell.cost)
	await wait(0.3)
	check(ship.shell and is_equal_approx(ship.depth_limit(), 120.0), "the thicker shell is safe to 120 m")
	await _page("dock", house.id)
	await _page("rod")
	return true


func _page(kind: String, id := 0) -> void:
	main.hud.panels.open(kind, id)
	if kind == "rod":
		main.hud.panels._rod_tab = "Bait"
		main.hud.panels._show()
	await wait(0.15)
	var window: Control = main.hud.panels.get_child(0).get_child(0)
	check(window.size.x <= 901 and window.size.y <= 601, "the %s window fits 900 x 600 (%v)" % [kind, window.size])
	main.hud.panels.close()
	await wait(0.05)


# ------------------------------------------------------------------ down and back

func _tank(level: int) -> void:
	Save.tank_level = level
	me().oxygen = Save.tank_seconds()


## Forward to a place with the keys a player has. False when the air ran out.
func _swim(to: Vector3, close: float, quick := false) -> bool:
	press("sprint", quick)
	var ok := await swim_to(to, close, 90.0)
	press("sprint", false)
	return ok


func _take_lens(i: int) -> bool:
	face(world.goal._nodes[i].position)
	await wait(0.1)
	var said := me().hands.prompt
	await tap("interact")
	await wait(0.2)
	return world.goal.have[i] and said == "E  Lens piece"


## Lens 1 and 2 with no ship: a bought tank is all it takes.
func _first_two() -> void:
	for i in 2:
		var lens := world.goal._nodes[i].position
		_tank(i + 1)
		# The second lies in the ferry, so come in beside its deck.
		var top := Vector3(lens.x, -1.2, lens.z) if i == 0 else Vector3(lens.x + 1.0, -1.2, lens.z + 1.0)
		me().teleport(top)
		me().oxygen = Save.tank_seconds()
		await wait(0.2)
		var there := await _swim(lens, 2.6)
		if not there and i == 1:
			for side: Vector3 in [Vector3(22, 14, 0), Vector3(-22, 14, 0), Vector3(0, 14, 22), Vector3(0, 14, -22)]:
				me().frozen = false
				me().teleport(lens + side)
				me().oxygen = Save.tank_seconds()
				there = await _swim(lens, 2.6)
				if there:
					break
		var got := there and await _take_lens(i)
		check(got, "lens %d taken by hand with a %d s tank, %.0f air left at %.0f m" % [i + 1, Save.tank_seconds(), me().oxygen, me().depth])
		if not got:
			world.goal.have[i] = true
		me().frozen = false
	_tank(0)


func _put_ship(at: Vector3) -> void:
	if ship.rider(me().id) >= 0:
		yard._clear_seat(ship, me().id)
	yard._empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	yard._snap(ship, at, 0.0)
	me().teleport(at + Vector3(0, -0.4, 1.6))
	await wait(0.3)


func _board() -> bool:
	await wait(0.2)
	yard.order(ship.id, "board")
	return await until(func() -> bool: return ship.rider(me().id) == 0, 1.0)


func _get_out() -> bool:
	await wait(0.2)
	yard.order(ship.id, "leave")
	return await until(func() -> bool: return yard.aboard(me().id) == null, 1.0)


## Down with the ship until it won't go further, then to the lens and back with the first tank.
func _ship_to_lens(i: int) -> void:
	var lens := world.goal._nodes[i].position
	_tank(0)
	await _put_ship(Vector3(lens.x + 3.4, -0.1, lens.z + 0.5))
	check(await _board(), "aboard over lens %d" % [i + 1])
	var from := Clock.now
	press("down")
	await until(func() -> bool: return Clock.now - from > 5.0 and absf(ship.motion.y) < 0.03, 110.0)
	press("down", false)
	var deep := DepthWords.ship_deep(ship)
	await wait(0.3)
	check(me().oxygen > 39.0 and not me().under, "dry in the cabin at %.0f m after %.0f s" % [deep, Clock.now - from])
	check(await _get_out(), "out at %.0f m" % deep)
	check(await _swim(lens, 2.4) and await _take_lens(i), "lens %d taken with the first 40 s tank, %.0f air left" % [i + 1, me().oxygen])
	var back := await _swim(ship.global_position + Vector3.UP * 0.4, 2.8)
	check(back and await _board() and not me().frozen, "back aboard with %.0f air" % me().oxygen)


func _surface() -> void:
	press("up")
	var up := await until(func() -> bool: return ship.at_surface(), 110.0)
	press("up", false)
	check(up and not me().frozen, "and home to the surface")


func _smokers() -> void:
	await _ship_to_lens(2)
	# Stones by hand, a swim from the ship.
	Save.pack = {}
	Save.give({"pick": 1})
	var h := world.harvest
	var at := -1
	for i in h.spots.size():
		if h.kinds[i] == DeepData.STONE and (at < 0 or h.spots[i].distance_to(ship.global_position) < h.spots[at].distance_to(ship.global_position)):
			at = i
	var stone := h.middle(at)
	# The drill and the claw know them too.
	for tool: String in ["drill", "arm"]:
		var target := SubTools.find_target(world, tool, stone + Vector3(0, 0.8, 1.2), (Vector3(0, -0.8, -1.2)).normalized(), true)
		check(target.get("what", "") == DeepData.STONE, "the %s finds warm stones" % SubTools.NAMES[tool].to_lower())
	await _surface()
	yard._clear_seat(ship, me().id)
	me().teleport(stone + Vector3(0, 0.2, 2.0))
	_tank(4)
	me().hold("pick")
	await wait(0.2)
	face(stone)
	await wait(0.15)
	check(me().hands.prompt == "HIT  Dig", "a pickaxe digs them (%s)" % me().hands.prompt)
	press("reel")
	await until(func() -> bool: return Save.count(DeepData.STONE) > 0, 8.0)
	press("reel", false)
	check(Save.count(DeepData.STONE) == 2 and not h.is_there(at), "two warm stones from one heap")


func _warm_water() -> void:
	var mouth := world.deep.plumes[0]
	_tank(6)
	me().teleport(mouth + Vector3(0, 1.0, 0))
	me().pitch = 0.0
	heard.clear()
	var from := me().global_position.y
	await wait(4.0)
	var rose := me().global_position.y - from
	check(rose > 12.0, "warm water carries a swimmer up %.0f m in 4 s without a key" % rose)
	check(heard.has("The warm water carries you up"), "and says so")
	me().teleport(mouth + Vector3(9, 3.0, 0))
	await wait(0.4)
	from = me().global_position.y
	await wait(1.5)
	check(absf(me().global_position.y - from) < 0.8 or world.deep.warmth(me().eye()) > 0.0, "beside it the water is still")
	check(world.deep.warmth(Vector3(0, -5, -50)) == 0.0, "nothing pushes in the bay")


func _line_it() -> void:
	# At the limit of the thicker shell, over the Well: the ship says what would take it further.
	me().frozen = false
	await _put_ship(Vector3(12, -112, -385))
	_tank(0)
	check(await _board(), "aboard at 112 m in the Well")
	heard.clear()
	DepthWords._told_at = -100000
	press("down")
	await wait(9.0)
	press("down", false)
	var deep := DepthWords.ship_deep(ship)
	check(deep > 117.0 and deep < 120.5, "the thicker shell stops at %.1f m" % deep)
	check(heard.any(func(w: String) -> bool: return "Smoker Field" in w), "and says that warm stones take it further (%s)" % [heard])
	check(DepthWords.ship_words(ship) == "%d m, as deep as this shell goes" % roundi(deep), "the gauge says it's the end (%s)" % DepthWords.ship_words(ship))
	yard._clear_seat(ship, me().id)
	me().teleport(Vector3(0.67, 1.34, -54))
	yard._snap(ship, ShipDock.held_at(house), yard._yaw_of(house))
	yard._hold(ship, house)
	Save.pack = DeepData.HEARTH.cost.duplicate()
	await wait(0.3)
	var why := yard.buy(ship.id, "hearth", DeepData.HEARTH.cost)
	await wait(0.3)
	check(why.is_empty() and ship.hearth and Save.pack.is_empty() and is_equal_approx(ship.depth_limit(), 200.0), "eight warm stones line the shell: safe to 200 m (%s)" % why)
	await _page("dock", house.id)


func _the_well() -> void:
	check(world.goal.next_piece() == 3 and DepthWords.way_there(world, 3) == "Walnut can go down there", "the map says the Walnut can go (%s)" % DepthWords.way_there(world, 3))
	await _page("map")
	await _page("goal")
	await _ship_to_lens(3)
	await _surface()
	check(world.goal.count() == 4 and not world.goal.burning, "all four pieces are back")
	yard._clear_seat(ship, me().id)
	me().teleport(world.scenery.light_door)
	await wait(0.3)
	world.goal.request_light.rpc_id(1)
	await wait(0.2)
	check(world.goal.burning, "and the lamp burns")


# ------------------------------------------------------------------ what lives there

func _lanterns() -> void:
	var deep := world.deep
	var high := -INF
	var low := INF
	var clear := true
	for i in DeepSea.LANTERNS:
		var at := deep.lantern_at(i)
		high = maxf(high, at.y)
		low = minf(low, at.y)
		clear = clear and at.y > world.terrain.height(at.x, at.z) + 1.0
	check(clear and high > -90.0 and low < -165.0, "lanterns in open water from %.0f m to %.0f m" % [-high, -low])
	var i := 0
	while deep.lantern_at(i).y > -100.0 or deep.lantern_at(i).y < -170.0:
		i += 1
	_tank(3)
	me().teleport(deep.lantern_at(i) - Vector3.UP * (Player.EYE + 0.4))
	me().oxygen = 60.0
	await wait(0.6)
	check(me().oxygen > 85.0, "a lantern gives a breath, 60 to %.0f air" % me().oxygen)
	check(not deep.has_air(i), "its bubble is gone")
	me().oxygen = 60.0
	me().teleport(deep.lantern_at(i) - Vector3.UP * (Player.EYE + 0.4))
	await wait(2.0)
	check(me().oxygen < 60.0, "and there's no second one at once (%.0f)" % me().oxygen)
	deep._again[i] = Clock.now
	me().teleport(deep.lantern_at(i) - Vector3.UP * (Player.EYE + 0.4))
	me().oxygen = 60.0
	await wait(0.6)
	check(me().oxygen > 85.0, "when it has grown back it gives another")


func _shells() -> void:
	var h := world.harvest
	var at := h.kinds.find(DeepData.PEARL_NODE)
	var spot := h.spots[at]
	_tank(6)
	me().teleport(spot + Vector3(0, -0.2, 2.0))
	me().oxygen = Save.tank_seconds()
	me().hold("hammer")
	await until(func() -> bool: return DeepData.shell_open(spot) < 0.05, 25.0)
	face(h.middle(at))
	await wait(0.15)
	check(me().hands.prompt == "The shell is closed. It opens by itself", "a closed shell says so (%s)" % me().hands.prompt)
	h.request_hit.rpc_id(1, at, 1)
	await wait(0.2)
	check(h.is_there(at) and Save.count(DeepData.PEARL) == 0, "the host keeps a closed shell's pearl")
	me().oxygen = Save.tank_seconds()
	await until(func() -> bool: return DeepData.shell_open(spot) > 0.9, 25.0)
	face(h.middle(at))
	await wait(0.1)
	check(me().hands.prompt == "E  Wish pearl", "an open one offers its pearl (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.2)
	check(Save.count(DeepData.PEARL) == 1 and not h.is_there(at), "one wish pearl")


func _made_of_it() -> void:
	me().teleport(Vector3(0.0, 1.34, -44.0))
	_tank(0)
	Net.set_rule("free_building", true)
	var b := world.base
	var whys := [b.build(DeepData.KETTLE, Vector3i.ZERO, 0, Vector3(0.6, Scenery.DECK, -41.0), 0.0),
		b.build(DeepData.LAMP, Vector3i.ZERO, 0, Vector3(-0.7, Scenery.DECK, -41.0), 0.0),
		b.build("spark_jar", Vector3i.ZERO, 0, Vector3(0.6, Scenery.DECK, -43.0), 0.0)]
	Net.set_rule("free_building", false)
	await wait(3.2)
	var kettle: Base.Piece = null
	var jar: Base.Piece = null
	for p: Base.Piece in b.pieces.values():
		kettle = p if p.kind == DeepData.KETTLE else kettle
		jar = p if p.kind == "spark_jar" else jar
	check(kettle != null and jar != null, "a warm kettle, a wish lamp and a jar stand on the pier (%s)" % [whys])
	if kettle == null or jar == null:
		return
	check(float(jar.data.get("sparks", 0.0)) > 5.0, "the kettle fills the jar, %.0f sparks so far" % float(jar.data.get("sparks", 0.0)))
	check(b.power.title(kettle) == "Warm kettle, 5 sparks a second", "looking at it says what it makes (%s)" % b.power.title(kettle))
	check("fire" in Cosy.given(DeepData.KETTLE, {}) and "light" in Cosy.given(DeepData.LAMP, {}), "a room counts the kettle as a fire and the jar as a lamp")
	var row := Items.RECIPES.find_custom(func(r: Dictionary) -> bool: return r.gives == DeepData.LURE)
	check(row >= 0 and Items.RECIPES[row].cost.has(DeepData.PEARL), "the workbench makes a lure from pearls")
	check(Baits.item(Baits.LIST.size()) == DeepData.LURE, "the new lure comes last, so older numbers stay")
	var echo := FishDB.ids().find("echo")
	check(not world.shoal.wants(echo, 90.0, false) and "echo" in Baits.targets(Baits.code(DeepData.LURE), 90.0), "it draws the glow fish")


func _fish() -> void:
	for f: Dictionary in DeepData.FISH:
		var kind := FishDB.ids().find(f.id)
		var home := 0
		var all := 0
		for fish: Shoal.Fish in world.shoal.fish.values():
			if fish.species == kind:
				all += 1
				home += int(SeaMap.zone_at(fish.home.x, fish.home.z) == f.zone and -fish.home.y >= f.depth.x and -fish.home.y <= f.depth.y)
		check(all == int(f.lives) and home == all, "%d %s live in %s" % [all, f.name, f.zone])
		check(FishMesh.get_mesh(kind).get_faces().size() / 3 < 9000, "%s uses %d triangles" % [f.name, FishMesh.get_mesh(kind).get_faces().size() / 3])
	check(FishNotes.where(world, FishDB.ids().find("kettlefin")) == "76 to 102 m, only in the Smoker Field", "the log says where (%s)" % FishNotes.where(world, FishDB.ids().find("kettlefin")))
	check(FishNotes.where(world, FishDB.ids().find("wishpenny")) == "92 to 122 m, only in the Well, on glow bait", "and what it takes (%s)" % FishNotes.where(world, FishDB.ids().find("wishpenny")))


func _words() -> void:
	check(is_equal_approx(DepthWords.air_rate(0.0), 1.0), "a breath at the top costs one")
	Save.tools.erase("rebreather")
	var rough := DepthWords.air_rate(100.0)
	Save.give({"rebreather": 1})
	check(is_equal_approx(rough, 6.0) and DepthWords.air_rate(100.0) < 4.0, "at 100 m it costs %.0f, or %.1f with a rebreather" % [rough, DepthWords.air_rate(100.0)])
	_tank(3)
	me().frozen = false
	me().teleport(Vector3(10, -100, -395))
	await wait(0.3)
	var back := DepthWords.way_back(me())
	check(back.to == "up" and back.seconds > 15.0 and DepthWords.back_words(back, 0) == "%d s up" % ceili(back.seconds), "alone the way back is up (%s)" % DepthWords.back_words(back, 0))
	# As the gauge promises: with exactly that air an easy swim gets there.
	me().oxygen = float(back.air) * 1.06
	press("up")
	var made := await until(func() -> bool: return not me().under or me().frozen, 60.0)
	press("up", false)
	check(made and not me().frozen, "and with just that much air an easy swim reaches the top (%.0f left)" % me().oxygen)
	check(DepthWords.hurry(back.air * 1.1, back) == 2 and DepthWords.hurry(back.air * 1.5, back) == 1 and DepthWords.hurry(back.air * 3.0, back) == 0, "gold when it's time to turn, red when it's time to go")
	me().frozen = false
	await _put_ship(Vector3(28, -100, -395))
	me().teleport(Vector3(10, -100, -395))
	await wait(0.2)
	back = DepthWords.way_back(me())
	check(back.to == "to Walnut" and back.seconds < 8.0, "with the ship close by the way back is to the ship (%s)" % DepthWords.back_words(back, 0))
	me().teleport(Vector3(0.0, 1.34, -44.0))


func _keep() -> void:
	world.save_world()
	world.load_world()
	await wait(0.3)
	var same := yard.ships.values().filter(func(s: Ship) -> bool: return s.hearth and s.shell)
	check(same.size() == 1 and world.goal.burning and world.goal.count() == 4, "the lining and the lamp are still there after a reload")


# ------------------------------------------------------------------ with a friend

func _flag(stage: String) -> void:
	var file := FileAccess.open(sync.path_join(stage), FileAccess.WRITE)
	file.store_string(stage)


func _flagged(stage: String) -> bool:
	return FileAccess.file_exists(sync.path_join(stage))


## The host steers. The guest gets out at the bottom of the Well with a first tank.
func _host() -> void:
	Save.player_name = "Pilot"
	check(Net.host({"port": port}).is_empty(), "host opens")
	_rules()
	await wait(0.3)
	ship = yard._new_ship(1, Vector3(13.4, -178.0, -394.5), 0.0)
	ship.shell = true
	ship.hearth = true
	ship.berth = Ship.Berth.FREE
	ship.look_finished()
	me().teleport(ship.global_position + Vector3(0, -0.4, 1.6))
	_tank(6)
	check(await _board(), "the host takes the helm")
	_flag("ready")
	check(await until(func() -> bool: return ship.crew.count(0) == 2, 40.0), "the guest sits beside them")
	press("down")
	await until(func() -> bool: return ship.global_position.y < -184.0, 12.0)
	await wait(1.0)
	press("down", false)
	_flag("down")
	check(await until(func() -> bool: return world.goal.have[3], 40.0), "the host sees the guest find lens 4")
	check(await until(func() -> bool: return ship.crew.count(0) == 2, 30.0), "and climb back in")
	_flag("aboard")
	await until(func() -> bool: return _flagged("far"), 10.0)
	await wait(0.4)
	check(not world.goal.have[0] and not world.goal.have[2], "pieces far away stay where they are")
	check(await until(func() -> bool: return _flagged("breathed"), 30.0), "the guest tried the lanterns")
	check(world.deep._again.size() >= 1, "the host knows whose bubble is gone")
	check(await until(func() -> bool: return _flagged("shells"), 40.0), "the guest tried the shells")
	_flag("host_done")
	await wait(1.0)
	Net.leave()


func _guest() -> void:
	Save.player_name = "Diver"
	check(await until(func() -> bool: return _flagged("ready"), 30.0), "the host is ready")
	check(Net.join("127.0.0.1:%d" % port) == "", "guest joins")
	check(await until(func() -> bool: return Net.active and me() != null and yard.ships.size() == 1, 15.0), "the ship arrives with the world")
	ship = yard.ships.values()[0]
	check(ship.hearth and is_equal_approx(ship.depth_limit(), 200.0), "a late joiner sees the lining")
	_tank(6)
	me().teleport(ship.global_position + Vector3(0, -0.4, 1.7))
	await wait(0.5)
	yard.order(ship.id, "board")
	check(await until(func() -> bool: return ship.rider(me().id) == 1, 3.0), "the guest has the seat beside the helm")
	check(await until(func() -> bool: return _flagged("down"), 25.0), "down at the bottom")
	await wait(0.4)
	_tank(0)
	yard.order(ship.id, "leave")
	check(await until(func() -> bool: return yard.aboard(me().id) == null, 2.0), "out with a first tank")
	var lens := world.goal._nodes[3].position
	await _swim(lens, 2.4)
	face(lens)
	await tap("interact")
	check(await until(func() -> bool: return world.goal.have[3], 2.0), "the guest picks up lens 4 at %.0f m with %.0f air left" % [me().depth, me().oxygen])
	await _swim(ship.global_position + Vector3.UP * 0.4, 2.8)
	yard.order(ship.id, "board")
	check(await until(func() -> bool: return ship.rider(me().id) >= 0, 3.0) and not me().frozen, "and is back aboard with %.0f air" % me().oxygen)
	await until(func() -> bool: return _flagged("aboard"), 10.0)
	world.goal.request_lens.rpc_id(1, 0)
	world.goal.request_lens.rpc_id(1, 2)
	await wait(0.4)
	_flag("far")
	yard.order(ship.id, "leave")
	await until(func() -> bool: return yard.aboard(me().id) == null, 2.0)
	_tank(6)
	var i := 0
	while world.deep.lantern_at(i).y > -110.0 or world.deep.lantern_at(i).y < -165.0:
		i += 1
	for step in 30:
		me().teleport(world.deep.lantern_at(i) - Vector3.UP * (Player.EYE + 0.3))
		me().oxygen = 100.0
		await wait(0.25)
		if me().oxygen > 120.0:
			break
	check(me().oxygen > 120.0, "a lantern gives the guest a breath (%.0f)" % me().oxygen)
	check(await until(func() -> bool: return world.deep._full[i] < 0.5, 1.0), "and the guest sees its bubble go")
	_flag("breathed")
	# The shell: closed for everyone at the same moment.
	var h := world.harvest
	var at := h.kinds.find(DeepData.PEARL_NODE)
	me().teleport(h.spots[at] + Vector3(0, -0.2, 2.0))
	me().oxygen = Save.tank_seconds()
	await until(func() -> bool: return DeepData.shell_open(h.spots[at]) < 0.01 and DeepData.shell_open(h.spots[at], Clock.now + 1.5) < 0.01, 25.0)
	h.request_hit.rpc_id(1, at, 1)
	await wait(0.5)
	check(h.is_there(at) and Save.count(DeepData.PEARL) == 0, "a closed shell gives a guest nothing")
	me().oxygen = Save.tank_seconds()
	await until(func() -> bool: return DeepData.shell_open(h.spots[at]) > 0.95, 25.0)
	h.request_hit.rpc_id(1, at, 1)
	h.request_hit.rpc_id(1, at, 1)
	await wait(0.6)
	check(not h.is_there(at) and Save.count(DeepData.PEARL) == 1, "an open one gives its pearl once")
	_flag("shells")
	await until(func() -> bool: return _flagged("host_done"), 10.0)
	Net.leave()
