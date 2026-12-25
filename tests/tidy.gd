extends Bot
## Things that gather, travel and get put away by themselves, and that nothing is ever lost
## or copied on the way.
##   tools/test.sh tidy            alone, then a host and a guest (use the co-op lock)
##   tools/test.sh tidy --solo     alone only

const PORT := 24743
const PIER := Vector3(0.6, 1.34, -48.0)

var role := "solo"
var sync := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	Save.player_name = {"host": "Hazel", "guest": "Moss"}.get(role, "Clover")
	match role:
		"host":
			await _host()
		"guest":
			await _guest()
		_:
			await _solo()
	finish()


func _tidy() -> Tidy:
	return world.base.tidy


func _panels() -> Panels:
	return main.hud.panels


static func _sum(items: Dictionary) -> int:
	return Tidy.held(items)


## Every thing in the world: packs, chests, baskets, machines, shells on the way, and what waits for room.
func _all(with_pack := true) -> int:
	var n := _sum(Save.pack) if with_pack else 0
	for p: Base.Piece in world.base.pieces.values():
		n += _sum(p.data.get("items", {})) + _sum(p.data.get("out", {})) + p.data.get("fish", []).size()
	for s: Tidy.Shell in _tidy().shells.values():
		n += _sum(s.items) + s.fish.size()
	for row: Dictionary in _tidy().loose:
		n += _sum(row.items) + row.fish.size()
	return n


func _dug() -> int:
	var n := 0
	for p: Base.Piece in world.base.pieces.values():
		n += int(p.data.get("dug", 0))
	return n


## Toys come wound up for a good while, unless the test says otherwise.
func _row(id: int, kind: String, at: Vector3, data := {}, yaw := 0.0) -> Array:
	if kind in TidyData.TOYS and not data.has("wound"):
		data["wound"] = 9000.0
	return [id, kind, Vector3i.ZERO, 0, at, yaw, data]


func _load(rows: Array) -> void:
	world.base.load_state(rows)
	_tidy().greet(1)                    # as at the start of a world


func _links(to: Array) -> Dictionary:
	return {"line_links": PackedInt32Array(to)}


func _piece(id: int) -> Base.Piece:
	return world.base.pieces.get(id)


func _node(kind: String, to: Vector3) -> int:
	var h := world.harvest
	var best := -1
	for i in h.spots.size():
		if h.kinds[i] == kind and h.is_there(i) and (best < 0 or h.spots[i].distance_to(to) < h.spots[best].distance_to(to)):
			best = i
	return best


func _beside(node: int, turn := 0.6) -> Vector3:
	var away: float = TidyData.WORK[world.harvest.kinds[node]].away
	var at := world.harvest.spots[node] + Vector3(sin(turn), 0, cos(turn)) * away
	at.y = world.ground_at(at + Vector3.UP)
	return at


## Runs the host's slow tick without waiting for it: the clock moves with it.
func _run(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		Clock.now += Tidy.STEP
		_tidy().tick(Tidy.STEP)
		left -= Tidy.STEP


# Alone

func _solo() -> void:
	Net.play_solo()
	Net.set_rule("free_building", true)
	for rule: String in ["hunger", "thirst"]:
		Net.set_rule(rule, 0.0)
	await wait(0.2)
	world.lurker.set_physics_process(false)
	me().teleport(PIER)
	Save.tools = ["rod", "axe", "pick", "hammer", "big_pack"]
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	_words_fit()
	await _placing()
	await _crab_work()
	_cradle_work()
	await _bed_work()
	_evening()
	Clock.now = Clock.DAY * 8.05
	await _keep_making()
	await _first_day()
	await _signs()
	_plan()
	await _put_away()
	_cut_off()
	await _lines()
	_travel()
	_full_chest()
	_taken_down()
	_saved()
	_asleep()
	_fish()
	_ways()
	_home_farm()
	_mill()
	_thousand()
	_from_chests()
	await _fetching()
	await _finding()
	await _long_run()
	_many_homes()
	_worth()
	await _windows()


func _words_fit() -> void:
	for kind: String in TidyData.PIECES:
		check(Pieces.LIST.has(kind) and str(Pieces.LIST[kind].about).length() > 20, "%s says what it's for" % kind)
	for id: String in TidyData.IDEAS:
		check(Ideas.LIST.has(id) and Ideas.LIST[id].branch == "Workshop", "the idea %s is in Workshop" % id)
	var cards := {}
	for id: String in Ideas.LIST:
		var at := "%s %s" % [Ideas.LIST[id].branch, Ideas.LIST[id].card]
		check(not cards.has(at), "%s has a card of its own (%s, %s)" % [id, at, cards.get(at, "")]) if cards.has(at) else null
		cards[at] = id
	var known := {}
	for kind: String in TidyData.WORK:
		known[kind] = Harvest.KINDS.has(kind)
		for item: String in TidyData.WORK[kind].gives:
			if not Items.LIST.has(item):
				known[kind] = false
	check(not known.values().has(false), "a crab only works at things that exist and brings things that exist (%s)" % [known])
	var sunk := {}
	for i in 400:
		sunk[TidyData.sunk((i + 0.5) / 400.0, fposmod(i * 0.37, 1.0))] = true
	var sizes := {}
	for kind: String in TidyData.PIECES:
		sizes[kind] = Pieces.plain(kind).surface_get_array_len(0)
	for shape: Array in [["nutshell", TidyLooks.nutshell()], ["mast", TidyLooks.mast()]]:
		sizes[shape[0]] = shape[1].surface_get_array_len(0)
	var t0 := Time.get_ticks_usec()
	var kit := MeshKit.new()
	for item: String in ["wood", "fibre", "coconut", "driftwood", "rope", "seed_pea"]:
		TidyLooks.bake(kit, Items.mesh_of(item), Transform3D.IDENTITY)
	print("NOTE  a mixed heap of six: %d corners, %.1f ms the first time" % [kit.verts.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	print("NOTE  corners in each model: %s" % [sizes])
	check(sunk.keys().all(func(item: String) -> bool: return Items.LIST.has(item)) and sunk.has("wood") and sunk.size() > 6, "what sinks into a cradle is real (%s)" % [sunk.keys()])


func _placing() -> void:
	var b := world.base
	_load([])
	var node := _node("copper", Vector3(-20, -7, -60))
	var at := _beside(node)
	check(b.why_not(TidyData.CRAB, Vector3i.ZERO, 0, at) == "", "a crab goes beside copper on the sea floor (%s)" % b.why_not(TidyData.CRAB, Vector3i.ZERO, 0, at))
	_load([_row(1, TidyData.CRAB, at, {"out": {}})])
	_tidy().fresh()
	check(_tidy().node_of(_piece(1)) == node, "and knows what it stands beside")
	_tidy().invalidate()
	check(b.why_not(TidyData.CRAB, Vector3i.ZERO, 0, _beside(node, 2.5)) != "", "also right after somebody else set one down")
	check(b.why_not(TidyData.CRAB, Vector3i.ZERO, 0, _beside(node, 0.6 + PI)) == "Another crab works here already", "one crab for each place")
	check(b.why_not(TidyData.CRAB, Vector3i.ZERO, 0, PIER) != "", "not on a floor with nothing to dig (%s)" % b.why_not(TidyData.CRAB, Vector3i.ZERO, 0, PIER))
	var open := Vector3(-30, 0, -44)
	open.y = world.terrain.height(open.x, open.z)
	check(b.why_not(TidyData.CRAB, Vector3i.ZERO, 0, open) == "", "open ground does (%s)" % b.why_not(TidyData.CRAB, Vector3i.ZERO, 0, open))
	_load([_row(1, TidyData.CRADLE, open, {"out": {}})])
	_tidy().fresh()
	check(b.why_not(TidyData.CRADLE, Vector3i.ZERO, 0, open + Vector3(3, 0, 0)).begins_with("Leave 5 m"), "cradles keep apart (%s)" % b.why_not(TidyData.CRADLE, Vector3i.ZERO, 0, open + Vector3(3, 0, 0)))
	check(b.why_not(TidyData.CRADLE, Vector3i.ZERO, 0, PIER) == "Goes in deeper water", "a cradle wants water")
	# With the paws: aim at a boulder and it stands beside it, facing it.
	_load([])
	var rock := _node("boulder", Vector3(5.5, 1, -30))
	var spot := world.harvest.spots[rock]
	var stand := spot + Vector3(0.3, 0, 4.4)
	stand.y = world.ground_at(stand + Vector3.UP * 3.0) + 0.1
	me().teleport(stand)
	Save.hotbar = ["rod", "piece:windup_crab", "", "", "", "", "", "", ""]
	Save.hot = 0
	await wait(0.3)
	await tap("slot2")
	face(spot + Vector3.UP * 0.4)
	await wait(0.3)
	check(me().hands.builder.why == "", "aimed at a boulder it fits by itself (%s)" % me().hands.builder.why)
	await tap("reel")
	await wait(0.3)
	var crab: Base.Piece = null
	for p: Base.Piece in b.pieces.values():
		if p.kind == TidyData.CRAB:
			crab = p
	check(crab != null and _tidy().node_of(crab) == rock, "one click and it stands at the boulder")
	if crab != null:
		var ahead := Basis(Vector3.UP, crab.yaw) * Vector3.BACK
		check(ahead.dot(((spot - crab.pos) * Vector3(1, 0, 1)).normalized()) > 0.95, "looking at it")
	await tap("slot1")


func _crab_work() -> void:
	var b := world.base
	Clock.now = Clock.DAY * 4.1
	var node := _node("copper", Vector3(-20, -7, -60))
	_load([_row(1, TidyData.CRAB, _beside(node), {"out": {}})])
	var p := _piece(1)
	var each: float = TidyData.WORK.copper.seconds / TidyData.DIG_PACE
	_run(each * 3.0 + 2.0)
	check(_piece(1).data.out == {"copper_ore": 3}, "wound up, one ore every %.0f s (%s)" % [each, _piece(1).data.out])
	check(p.data.get("pace") == Tidy.Pace.WOUND and TidyWords.gatherer(_tidy(), p) == "Digs copper ore, until evening", "and says so: %s" % TidyWords.gatherer(_tidy(), p))
	# Run down it sleeps, and nothing happens.
	p.data["wound"] = 0.0
	p.data["out"] = {}
	_run(each * 2.0 + 4.0)
	check(_piece(1).data.out.is_empty() and p.data.pace == Tidy.Pace.ASLEEP and "Asleep. Wound up, it digs" in TidyWords.gatherer(_tidy(), p), "run down it sleeps: %s" % TidyWords.gatherer(_tidy(), p))
	# Sparks from a jar within reach on the sea floor save the winding, and are no quicker.
	var jar := p.pos + Vector3(1.8, 0, 1.6)
	jar.y = world.ground_at(jar + Vector3.UP * 2.0)
	_load([_row(1, TidyData.CRAB, _beside(node), {"out": {}, "wound": 0.0}), _row(2, "spark_jar", jar, {"sparks": 180.0})])
	for i in int(each * 3.0) + 3:
		Clock.now += 1.0
		b.power.step(1.0, Clock.now)
		_tidy().tick(1.0)
	p = _piece(1)
	check(int(p.data.out.get("copper_ore", 0)) == 3 and p.data.get("pace") == Tidy.Pace.SPARKS, "on sparks it needs no winding and is no quicker (%s, pace %s)" % [p.data.out, p.data.get("pace")])
	check(float(_piece(2).data.sparks) < 150.0 and float(_piece(2).data.sparks) > 135.0, "for half a spark a second (%.0f left of 180)" % float(_piece(2).data.sparks))
	check("on sparks" in TidyWords.gatherer(_tidy(), p), TidyWords.gatherer(_tidy(), p))
	_load([_row(1, TidyData.CRAB, _beside(node), {"out": {"copper_ore": 19}})])
	_run(each * 4.0)
	p = _piece(1)
	check(_sum(p.data.out) == TidyData.BASKET[TidyData.CRAB] and p.data.pace == Tidy.Pace.FULL and "full" in TidyWords.gatherer(_tidy(), p), "a full basket stops it: %s" % TidyWords.gatherer(_tidy(), p))
	# Somebody takes the ore by hand: it waits, and the place is not used up by it.
	p.data["out"] = {}
	check(world.harvest.is_there(node), "the crab never takes the ore away")
	world.harvest.away[node] = 500.0
	world.harvest._show(node, false)
	_run(each * 2.0)
	p = _piece(1)
	check(p.data.out.is_empty() and p.data.pace == Tidy.Pace.AWAY and "grow back" in TidyWords.gatherer(_tidy(), p), "dug by hand, it waits: %s" % TidyWords.gatherer(_tidy(), p))
	world.harvest.away.erase(node)
	world.harvest._show(node, true)
	# Take it with E. The key gets a turn with it.
	_load([_row(1, TidyData.CRAB, _beside(_node("boulder", Vector3(5.5, 1, -30))), {"out": {"stone": 7}})])
	p = _piece(1)
	var stand := p.pos + (p.pos - world.harvest.spots[_node("boulder", Vector3(5.5, 1, -30))]).normalized() * 1.6
	stand.y = world.ground_at(stand + Vector3.UP * 3.0) + 0.1
	me().teleport(stand)
	Save.pack = {}
	await wait(0.4)
	face(p.pos + Vector3.UP * 0.35)
	await wait(0.2)
	check(me().hands.prompt.begins_with("E  Take 7 stone"), "it says what's in the basket: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.3)
	check(Save.count("stone") == 7 and _piece(1).data.out.is_empty() and absf(float(_piece(1).data.get("wound", 0.0)) - Toys.until_evening()) < 5.0, "E takes it all and winds the crab up (%d stone, %s)" % [Save.count("stone"), _piece(1).data])
	Save.pack = {"stone": Items.STACK * Save.slots()}
	_piece(1).data["out"] = {"stone": 4}
	await wait(0.2)
	await tap("interact")
	await wait(0.2)
	check(_piece(1).data.out == {"stone": 4}, "a full pack takes nothing and loses nothing")
	Save.pack = {}
	b.ask(1, "gather_take", {"items": {"stone": 400}})
	b.ask(1, "gather_take", {"items": {"stone": -3}})
	b.ask(1, "gather_take", {"items": "stone"})
	b.ask(1, "gather_take", {})
	await wait(0.2)
	check(Save.count("stone") == 4 and _piece(1).data.out.is_empty(), "no more than there is comes out, and nonsense does nothing (%d)" % Save.count("stone"))


func _cradle_work() -> void:
	var at := Vector3(-24.0, 0, -52.0)
	at.y = world.terrain.height(at.x, at.z)
	_load([_row(1, TidyData.CRADLE, at, {"out": {}})])
	_run(TidyData.CRADLE_SECONDS * 8.0)
	var got := _sum(_piece(1).data.out)
	check(got >= 7 and got <= 16, "a cradle caught %d things in four minutes (%s)" % [got, _piece(1).data.out])
	_run(TidyData.CRADLE_SECONDS * 20.0)
	check(_sum(_piece(1).data.out) == TidyData.BASKET[TidyData.CRADLE] and "full" in TidyWords.gatherer(_tidy(), _piece(1)), "and stops when it's full: %s" % TidyWords.gatherer(_tidy(), _piece(1)))


## The three toys at a bed: who does what, and what they leave to paws.
func _bed_work() -> void:
	Clock.now = Clock.DAY * 5.05
	var at := PIER + Vector3(-0.6, -0.04, -2.0)
	var plots: Array[Dictionary] = []
	for i in 6:
		plots.append(Garden.plant(["carrot", "carrot", "pea", "flax", "daisy", "pumpkin"][i], 3, 1.0 if i != 2 else 0.4, 0.8 if i != 1 else 0.95))
	plots[4]["crossed"] = true
	plots[5]["giant"] = 4
	plots[3]["weed"] = true
	_load([_row(1, "planter", at, {"plots": plots, "moisture": 0.6, "rich": 0})])
	var beside := at + Vector3(0, 0, 0.5 + ToyWays.AWAY)
	check(world.base.why_not(TidyData.CRAB, Vector3i.ZERO, 0, beside, PI) == "", "a crab goes beside a planter, also on a floor (%s)" % world.base.why_not(TidyData.CRAB, Vector3i.ZERO, 0, beside, PI))
	world.base._add(2, TidyData.CRAB, Vector3i.ZERO, 0, beside, PI, {"out": {}, "wound": 9000.0}, false)
	_tidy().fresh()
	check(_tidy().bed_of(_piece(2)) == _piece(1) and world.base.why_not(TidyData.CRAB, Vector3i.ZERO, 0, at - Vector3(0, 0, 1.2)) == "Another crab works here already", "one crab to a bed (%s)" % world.base.why_not(TidyData.CRAB, Vector3i.ZERO, 0, at - Vector3(0, 0, 1.2)))
	_run(1.0)
	check(_piece(1).data.plots[0].has("crop") and _tidy().work.jobs.has(2), "it walks there before anything comes off")
	_run(20.0)
	check(int(_piece(2).data.out.get("weed", 0)) == 1 and _piece(1).data.plots.filter(func(plot: Dictionary) -> bool: return plot.has("crop")).size() == 5, "it takes its time with plants, weeds go at once (%s)" % [_piece(2).data.out])
	_run(Toys.PICK + 10.0)
	var out: Dictionary = _piece(2).data.out
	plots.assign(_piece(1).data.plots)
	check(int(out.get("carrot", 0)) >= 3 and int(out.get("fibre", 0)) >= 3 and int(out.get("weed", 0)) == 1, "it picks carrots and flax and pulls the weed (%s)" % [out])
	check(plots[1].get("crop") == "carrot" and Garden.stars(plots[1]) == 3, "a carrot with three stars is left for paws")
	check(not plots[0].has("crop") and plots[0].get("was") == "carrot" and plots[0].get("firm", false), "planting isn't its job: the place remembers what stood there (%s)" % [plots[0]])
	check(float(plots[2].grown) < 1.0 and plots[4].get("crossed", false) and plots[5].has("giant"), "what isn't ripe stays, and so do a new flower and a giant pumpkin")
	_piece(2).data["out"] = {}
	check(TidyWords.gatherer(_tidy(), _piece(2)) == "Picks what's ripe, one by one, until evening", TidyWords.gatherer(_tidy(), _piece(2)))
	# The mole at the same bed: the same again, with seeds from its tub.
	var tub := at + Vector3(0.2, 0, -1.0)
	check(world.base.why_not(TidyData.MOLE, Vector3i.ZERO, 0, tub) == "", "a mole goes there too (%s)" % world.base.why_not(TidyData.MOLE, Vector3i.ZERO, 0, tub))
	world.base._add(3, TidyData.MOLE, Vector3i.ZERO, 0, tub, 0.0, {"out": {}, "wound": 9000.0}, false)
	_run(10.0)
	check(not _piece(1).data.plots[0].has("crop") and TidyWords.gatherer(_tidy(), _piece(3)) == "No carrot seeds", "without seeds it says what's missing: %s" % TidyWords.gatherer(_tidy(), _piece(3)))
	_piece(3).data["seeds"] = {"seed_carrot": 2, "seed_flax": 1, "seed_tomato": 3}
	_run(40.0)
	plots.assign(_piece(1).data.plots)
	check(plots[0].get("crop") == "carrot" and plots[3].get("crop") == "flax" and not plots[0].get("firm", false) and _piece(3).data.seeds == {"seed_carrot": 1, "seed_tomato": 3}, "it plants what stood there and nothing else (%s, left %s)" % [[plots[0].get("crop"), plots[3].get("crop")], _piece(3).data.seeds])
	check(plots[0].get("toy", false) and not plots[1].get("toy", false), "and what it planted is marked")
	plots[0]["grown"] = 1.0
	plots[0]["care"] = 1.0
	plots[0]["care_time"] = 1.0
	plots[1]["grown"] = 1.0
	check(Garden.stars(plots[0]) == Toys.STARS and Garden.stars({"care": 1.0, "care_time": 1.0}) == 3, "two stars at best, paws can have three")
	# The crab hands the seeds it picks to the mole beside it.
	_piece(3).data["seeds"] = {}
	_piece(2).data["out"] = {}
	_run(8.0)
	check(int(_piece(3).data.seeds.get("seed_carrot", 0)) + int(_piece(1).data.plots[0].has("crop")) == 1 and not _piece(2).data.out.has("seed_carrot"), "the crab gives its seed to the mole (%s, %s)" % [_piece(3).data.seeds, _piece(2).data.out])
	await _snail_work(at)
	await _one_bed()
	_no_new_plants(at)
	# Planted trees: fruit when it's ripe, wood from a pine that stays standing.
	Clock.now = Clock.DAY * 6.05
	var soil := Vector3(-12.0, 0, 6.0)
	soil.y = world.terrain.height(soil.x, soil.z)
	var near := soil + Vector3(0.85, 0, 0)
	near.y = world.terrain.height(near.x, near.z)
	for tree: Array in [["tree_apple", {"grown": 1.0, "fruit": 5, "season": Seasons.SUMMER}, "apple"], ["tree_pine", {"grown": 1.0}, "wood"]]:
		_load([_row(1, tree[0], soil, tree[1]), _row(2, TidyData.CRAB, near, {"out": {}})])
		_run(TidyData.WORK.pine.seconds * 3.0 + 1.0)
		check(int(_piece(2).data.out.get(tree[2], 0)) >= 3 and _piece(1) != null, "beside a planted %s it brings %s (%s, %s)" % [tree[0], tree[2], _piece(2).data.out, TidyWords.gatherer(_tidy(), _piece(2))])
	_load([_row(1, "duck_house", at, {"pets": [], "hatching": [], "eggs": 4, "dawn": 1}), _row(2, TidyData.CRAB, at + Vector3(0, 0, 1.9), {"out": {}})])
	_run(16.0)
	check(int(_piece(2).data.out.get("egg", 0)) == 3 and int(_piece(1).data.eggs) == 1, "beside a duck house it collects eggs (%s, %s)" % [_piece(2).data.out, TidyWords.gatherer(_tidy(), _piece(2))])
	await _by_paw(at)


func _snail_work(at: Vector3) -> void:
	var dry: Array[Dictionary] = []
	for i in 6:
		dry.append(Garden.plant("tomato", 1, 0.3, 0.2))
	Clock.now = Clock.DAY * 5.1
	_load([_row(1, "planter", at, {"plots": dry, "moisture": 0.35, "rich": 0}), _row(2, TidyData.SNAIL, at + Vector3(0, 0, 1.05), {"out": {}}, PI / 2)])
	_run(20.0)
	check(is_equal_approx(float(_piece(1).data.moisture), 0.35) and "No water" in TidyWords.gatherer(_tidy(), _piece(2)), "without water it says so: %s" % TidyWords.gatherer(_tidy(), _piece(2)))
	_load([_row(1, "planter", at, {"plots": dry, "moisture": 0.2, "rich": 0}), _row(2, TidyData.SNAIL, at + Vector3(0, 0, 1.05), {"out": {}}, PI / 2), _row(3, "barrel", at + Vector3(4, 0, 0), {"water": 5})])
	_run(60.0)
	var span := Garden.liking(Items.CROPS.tomato)
	var wet: float = _piece(1).data.moisture
	check(wet > span.x and wet < span.y, "it waters as tomatoes like it (%.2f, between %.2f and %.2f)" % [wet, span.x, span.y])
	check(int(_piece(3).data.water) == 3, "one fill of the barrel is four showers (%d left of 5)" % int(_piece(3).data.water))
	check(_piece(1).data.plots.all(func(plot: Dictionary) -> bool: return plot.get("toy", false)), "nobody else watered today: it counts as looked after by a toy")
	Toys.by_paw(_piece(1))
	check(not _piece(1).data.plots.any(func(plot: Dictionary) -> bool: return plot.get("toy", false)), "a can of water by paw makes them somebody's own again")
	_piece(1).data["moisture"] = 0.3
	_run(40.0)
	check(float(_piece(1).data.moisture) > 0.4 and not _piece(1).data.plots.any(func(plot: Dictionary) -> bool: return plot.get("toy", false)), "and that holds for the rest of the day, snail or not")
	_piece(1).data["paw_day"] = 0
	_piece(1).data["moisture"] = 0.3
	_run(20.0)
	check(_piece(1).data.plots[0].get("toy", false), "the next day without a can it counts as a toy's again")
	# A plant of somebody's own that still waits for its name is left to them.
	var ripe := {"crop": "tomato", "grown": 1.0, "care": 0.6, "care_time": 1.0, "rev": 1}
	Toys.nameless = ["tomato"]
	check(not Toys.may_pick(ripe) and Toys.may_pick(ripe.merged({"crop": "carrot"}, true)), "the crab leaves a plant that still wants a name")
	Toys.nameless = []
	check(Toys.may_pick(ripe), "and picks it once it has one")
	_piece(3).data["water"] = 0
	_piece(2).data["drops"] = 0
	check(TidyWords.gatherer(_tidy(), _piece(2)) == "The rain barrel is empty", TidyWords.gatherer(_tidy(), _piece(2)))


## One of each looks after one bed, and six in a home are enough.
func _one_bed() -> void:
	Clock.now = Clock.DAY * 5.1
	var here := Vector3(-18.0, 0, 8.0)
	var rows: Array = []
	for i in 3:
		var at := here + Vector3(0, 0, i * 2.4)
		at.y = world.terrain.height(at.x, at.z)
		var plots: Array[Dictionary] = []
		for n in 6:
			plots.append(Garden.plant("carrot", 1, 1.0, 0.7))
		rows.append(_row(i + 1, "planter", at, {"plots": plots, "moisture": 0.5, "rich": 0}))
	var middle := here + Vector3(0, 0, 1.2)
	middle.y = world.terrain.height(middle.x, middle.z)
	rows.append(_row(10, TidyData.CRAB, middle, {"out": {}}))
	_load(rows)
	_tidy().fresh()
	check(_tidy().beds_of(_piece(10)).size() == 1, "between two beds a crab looks after one (%d)" % _tidy().beds_of(_piece(10)).size())
	_run(70.0)
	var left := [0, 0, 0]
	for i in 3:
		left[i] = _piece(i + 1).data.plots.filter(func(plot: Dictionary) -> bool: return plot.has("crop")).size()
	check(mini(left[0], left[1]) < 6 and maxi(left[0], left[1]) == 6 and left[2] == 6, "and not after the others (%s, %d in its basket)" % [left, _sum(_piece(10).data.out)])
	for i in 5:
		var at := here + Vector3(4.0 + i * 3.2, 0, 0)
		at.y = world.terrain.height(at.x, at.z)
		world.base._add(20 + i, TidyData.CRAB, Vector3i.ZERO, 0, at, 0.0, {"out": {}, "wound": 9000.0}, false)
	_tidy().fresh()
	var spot := here + Vector3(1.7, 0, 0)
	spot.y = world.terrain.height(spot.x, spot.z)
	check(world.base.why_not(TidyData.MOLE, Vector3i.ZERO, 0, spot) == "Six toys are enough for one home", "a seventh is one too many (%s)" % world.base.why_not(TidyData.MOLE, Vector3i.ZERO, 0, spot))
	world.base._remove(24)
	check(world.base.why_not(TidyData.MOLE, Vector3i.ZERO, 0, spot) == "", "the sixth isn't (%s)" % world.base.why_not(TidyData.MOLE, Vector3i.ZERO, 0, spot))


## Flowers side by side cross where paws planted them, and never where a toy did.
func _no_new_plants(at: Vector3) -> void:
	for toy: bool in [false, true]:
		var got := 0
		for turn in 60:
			var plots: Array[Dictionary] = []
			for i in 6:
				plots.append(Garden.empty())
			plots[0] = Garden.plant("daisy", 1, 1.0, 0.9)
			plots[1] = Garden.plant("poppy", 1, 1.0, 0.9)
			if toy:
				plots[1]["toy"] = true
			_load([_row(1, "planter", at, {"plots": plots, "moisture": 0.5, "rich": 0})])
			Garden._pair(_piece(1), 0, 1, turn)
			got += int(_piece(1).data.plots.any(func(plot: Dictionary) -> bool: return plot.get("crossed", false)))
		check(got == 0 if toy else got > 8, "%s: %d new flowers in 60 tries" % ["planted by a toy" if toy else "planted by paw", got])


## All of it through the player's own eyes and keys.
func _by_paw(at: Vector3) -> void:
	Clock.now = Clock.DAY * 7.05
	var plots: Array[Dictionary] = []
	for i in 6:
		plots.append(Garden.plant("carrot", 1, 0.5, 0.4))
	plots[0] = Garden.empty(1)
	plots[0]["was"] = "carrot"
	_load([_row(1, "planter", at, {"plots": plots, "moisture": 0.6, "rich": 0})])
	me().teleport(at + Vector3(0.2, 0, 2.6))
	Save.pack = {"piece:windup_crab": 1, "piece:windup_mole": 1, "piece:windup_snail": 1, "seed_carrot": 3}
	Save.hotbar = ["rod", "piece:windup_crab", "piece:windup_mole", "piece:windup_snail", "seed_carrot", "", "", "", ""]
	Save.hot = 0
	await wait(0.3)
	var spots := {"slot2": Vector3(0.7, 0.4, 0.3), "slot3": Vector3(-0.6, 0.4, 0.3), "slot4": Vector3(0.0, 0.4, 0.2)}
	for key: String in spots:
		if key == "slot4":
			me().teleport(at + Vector3(0.2, 0, -2.4))
			await wait(0.2)
		await tap(key)
		face(at + (spots[key] as Vector3) * Vector3(1, 1, 1 if key != "slot4" else -1))
		await wait(0.3)
		check(me().hands.builder.why == "", "%s: aimed at the bed it fits (%s), it says: %s" % [me().hands.builder.kind, me().hands.builder.why, me().hands.prompt])
		await tap("reel")
		await wait(0.3)
	_tidy().fresh()
	var toys := {}
	for p: Base.Piece in world.base.pieces.values():
		if p.kind in TidyData.TOYS:
			toys[p.kind] = p
	check(toys.size() == 3 and _tidy()._beds.size() == 3, "one click each and all three look after the bed (%s)" % [toys.keys()])
	if toys.size() < 3:
		return
	check(toys.values().all(func(p: Base.Piece) -> bool: return absf(float(p.data.wound) - Toys.until_evening()) < 5.0), "and come wound up until evening")
	var mole: Base.Piece = toys[TidyData.MOLE]
	me().teleport(mole.pos + (mole.pos - at).normalized() * 1.9 + Vector3.UP * 0.1)
	await tap("slot5")
	face(mole.pos + Vector3.UP * 0.4)
	await wait(0.3)
	check("Give it 3 carrot seeds" in me().hands.prompt, "seeds in your paws, a mole in front of you: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await wait(0.3)
	check(_sum(mole.data.get("seeds", {})) + int(_piece(1).data.plots[0].has("crop")) == 3 and Save.count("seed_carrot") == 0, "one click and they're in its tub (%s, %s)" % [mole.data.get("seeds"), Save.pack])
	await tap("slot1")
	await wait(0.2)
	check("Pat it" in me().hands.prompt, "wound up it wants a pat: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	mole.data["wound"] = 0.0
	await wait(0.2)
	check("Wind it up" in me().hands.prompt, "run down it wants winding: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.3)
	check(Toys.wound(mole) and mole.data.get("by") == Save.player_name, "one press winds it up, and it knows who did (%s)" % mole.data.get("by"))
	for odd: Dictionary in [{}, {"item": "stone", "n": 2}, {"item": "seed_carrot", "n": -2}, {"item": "seed_carrot", "n": 400}, {"item": 5, "n": "x"}, {"item": "no_seed", "n": 1}]:
		world.base.ask(mole.id, "toy_seeds", odd)
	await wait(0.2)
	check(_sum(mole.data.get("seeds", {})) <= 3 and mole.data.seeds.keys().all(func(id: String) -> bool: return Toys.is_seed(id)), "nonsense in its tub is refused (%s)" % [mole.data.seeds])
	# Taken down, it gives back what was in it.
	mole.data["seeds"] = {"seed_pea": 4}
	mole.data["out"] = {}
	Save.pack = {}
	world.base.take_down(mole.id)
	await wait(0.3)
	check(Save.count("seed_pea") == 4 and _piece(mole.id) == null, "taken down, its seeds come along (%s)" % [Save.pack])


## In the evening they run down, in the morning somebody winds them up. Sleep doesn't make them work.
func _evening() -> void:
	var node := _node("copper", Vector3(-20, -7, -60))
	Clock.now = Clock.DAY * 5.0 + Clock.DAY * (Clock.NIGHT_AT - 0.01)
	_load([_row(1, TidyData.CRAB, _beside(node), {"out": {}})])
	_run(4.0)
	var p := _piece(1)
	check(p.data.pace == Tidy.Pace.WOUND, "before evening it's awake")
	_run(12.0)
	check(Clock.is_night() and not Toys.wound(p) and p.data.pace == Tidy.Pace.ASLEEP and "Asleep" in TidyWords.gatherer(_tidy(), p), "at dusk it runs down: %s" % TidyWords.gatherer(_tidy(), p))
	p.data["out"] = {}
	_tidy()._wind(p, me())
	_run(30.0)
	check(p.data.out.is_empty() and TidyWords.gatherer(_tidy(), p) == "Asleep until morning, wound up", "wound up at night it sleeps on: %s" % TidyWords.gatherer(_tidy(), p))
	var before := _dug()
	_tidy().fast_forward(200.0)
	check(_dug() == before, "a night's sleep brings nothing")
	Clock.now = Clock.DAY * 6.0 + 5.0
	_run(60.0)
	check(p.data.pace == Tidy.Pace.WOUND and _dug() > before, "in the morning it gets up and works (%d dug)" % (_dug() - before))
	Clock.now = Clock.DAY * 6.0 + Clock.DAY * (Clock.NIGHT_AT - 0.005)
	_run(12.0)
	check(not Toys.wound(p), "until that evening, and no longer")


## A kiln with a sign keeps going from the chests around until there's enough.
func _keep_making() -> void:
	var at := PIER + Vector3(1.6, -0.04, -2.2)
	_load([
		_row(1, "kiln", at, {}.merged(_links([2]))),
		_row(2, "chest", at + Vector3(-2.6, 0, 0), {"items": {"sand": 9, "wood": 30}, "wants": "kind:5"})])
	me().teleport(PIER + Vector3(0.6, 0, 0.4))
	Save.pack = {"glass": 2}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	Save.hot = 0
	await wait(0.2)
	me().hold_item("glass")
	face(at + Vector3.UP * 0.8)
	await wait(0.2)
	check("LMB  Keep making glass" in me().hands.prompt, "glass in your paws, a kiln in front of you: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await wait(0.2)
	check(_piece(1).data.get("wants") == "glass" and _piece(1).parts.has("sign"), "one click hangs the sign (%s)" % [_piece(1).data.get("wants")])
	await tap("slot1")
	for i in 90:
		Clock.now += 1.0
		_tidy().tick(1.0)
		world.base._run(1.0, false)
	var made := int(_piece(2).data.items.get("glass", 0)) + int(_piece(1).data.get("out", {}).get("glass", 0))
	check(made == 4 and int(_piece(2).data.items.sand) == 1 and int(_piece(2).data.items.wood) == 26, "all the sand turned to glass and rode home by itself (%s)" % [_piece(2).data.items])
	check("Waits for sand" in TidyWords.maker(_tidy(), _piece(1)), "then it says what's missing: %s" % TidyWords.maker(_tidy(), _piece(1)))
	_piece(2).data["items"] = {"glass": 100, "sand": 40, "wood": 40}
	_piece(1).data.erase("queue")
	_run(20.0)
	check(_piece(2).data.items == {"glass": 100, "sand": 40, "wood": 40} and "Enough for now" in TidyWords.maker(_tidy(), _piece(1)), "it stops when there's plenty: %s" % TidyWords.maker(_tidy(), _piece(1)))
	for odd: String in ["plank", "copper_axe", "grilled_fish", "kind:5"]:
		world.base.ask(1, "chest_sign", {"wants": odd})
	await wait(0.1)
	check(_piece(1).data.get("wants") == "glass", "a kiln can't be told to make planks (%s)" % [_piece(1).data.get("wants")])
	_panels().open("station", 1)
	await wait(0.2)
	var keep: Button = null
	for b: Button in _panels().find_children("*", "Button", true, false):
		if b.get_meta("keep", "") == "copper":
			keep = b
	check(keep != null, "the kiln's window has the same switch")
	if keep != null:
		keep.pressed.emit()
		await wait(0.2)
		check(_piece(1).data.get("wants") == "copper", "and it works (%s)" % [_piece(1).data.get("wants")])
	_panels().close()


## Somebody new, with what a first morning on the beach gives. Counts what they press and how
## long it takes from wanting a helper to having one, through the real windows and keys.
func _first_day() -> void:
	Net.set_rule("free_building", false)
	Net.set_rule("free_ideas", false)
	Ideas.bought.clear()
	var cost: Dictionary = Pieces.LIST[TidyData.CRAB].cost
	check(cost.keys().all(func(item: String) -> bool: return item in ["wood", "stone", "fibre"]) and int(Ideas.LIST.little_helpers.price) <= 20, "the first crab costs $%d and what lies on the beach (%s)" % [Ideas.LIST.little_helpers.price, cost])
	var rock := _node("boulder", Vector3(5.5, 1, -30))
	var spot := world.harvest.spots[rock]
	var chest_at := spot + Vector3(2.4, 0, 4.4)
	chest_at.y = world.ground_at(chest_at + Vector3.UP * 3.0)
	_load([_row(1, "chest", chest_at, {"items": {}})])
	Save.money = 25
	Save.tools = ["rod", "axe", "hammer"]
	Save.pack = {"wood": 3, "stone": 2, "fibre": 6}
	Save.hotbar = ["rod", "axe", "hammer", "", "", "", "", "", ""]
	Save.hot = 0
	me().teleport(world.scenery.shop_spot)
	await wait(0.4)
	# At the shop.
	var t0 := Clock.now
	var presses := 0
	_panels().open("shop")
	_panels().open("ideas")
	presses += 2
	await wait(0.4)
	for b: Button in _panels().find_children("*", "Button", true, false):
		if b.get_meta("idea", "") == "little_helpers":
			b.pressed.emit()
			presses += 1
			break
	await wait(0.3)
	check(Ideas.has("little_helpers") and Save.money == 5, "bought")
	_panels().close()
	var walk := me().global_position.distance_to(spot) / 4.5
	var stand := spot + Vector3(0.6, 0, 4.0)
	stand.y = world.ground_at(stand + Vector3.UP * 3.0) + 0.1
	me().teleport(stand)
	await wait(0.4)
	var bought_at := Clock.now
	# At the rock: hammer, pieces, the crab, click.
	await tap("slot3")
	await tap("pick_piece")
	presses += 2
	await wait(0.3)
	check(_panels().kind == "build", "the hammer's pieces are open")
	_panels().tab = "Work"
	_panels()._show()
	presses += 1
	await wait(0.2)
	_panels().close()
	me().hands.builder.choose(TidyData.CRAB)
	presses += 1
	face(spot + Vector3.UP * 0.5)
	await wait(0.4)
	await tap("reel")
	presses += 1
	await wait(0.3)
	var crab: Base.Piece = null
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == TidyData.CRAB:
			crab = p
	check(crab != null and _tidy().node_of(crab) == rock, "the crab stands at the rock (%s)" % me().hands.builder.why)
	if crab == null:
		return
	var placed := Clock.now
	var to_crab := presses
	check(await until(func() -> bool: return _sum(crab.data.get("out", {})) > 0, 30.0), "and brings its first stone by itself")
	var first := Clock.now
	# One more step: a line to the chest.
	me().hands.builder.choose(TidyData.LINE)
	face(TidyData.pin(crab))
	await wait(0.3)
	await tap("reel")
	face(TidyData.pin(_piece(1)))
	await wait(0.3)
	await tap("reel")
	await wait(0.3)
	_tidy().fresh()
	check(_tidy().lines.size() == 1, "a line to the chest: pick it, click, click (%s)" % me().hands.prompt)
	check(await until(func() -> bool: return _sum(_piece(1).data.items) > 0, 60.0), "and the stone is in the chest")
	print("NOTE  from wanting it to a working crab: %d presses, %.0f s at the rock (plus %.0f s walk from the shop). First stone %.0f s after that. Bringing it home: 4 presses more, first stone in the chest %.0f s after the crab was set down" % [to_crab, placed - bought_at, walk, first - placed, Clock.now - placed])
	check(to_crab <= 9 and placed - bought_at < 60.0, "well under a minute")
	check(Clock.now - t0 < 150.0, "all of it in %.0f s" % (Clock.now - t0))
	# What it takes to gather all of it by hand, crab and line, from where you wake up.
	var need := {"driftwood": 3, "pebble": 2, "tuft": 3}
	var here := Scenery.SPAWN
	var far := 0.0
	var taken := {}
	while not need.is_empty():
		var best := -1
		for i in world.harvest.spots.size():
			if need.has(world.harvest.kinds[i]) and world.harvest.is_there(i) and not taken.has(i) and (best < 0 or world.harvest.spots[i].distance_to(here) < world.harvest.spots[best].distance_to(here)):
				best = i
		taken[best] = true
		far += world.harvest.spots[best].distance_to(here)
		here = world.harvest.spots[best]
		need[world.harvest.kinds[best]] -= 1
		if need[world.harvest.kinds[best]] <= 0:
			need.erase(world.harvest.kinds[best])
	far += here.distance_to(world.scenery.shop_spot)
	print("NOTE  gathering it all by hand: 8 things to pick up, %.0f m on foot from waking up to the shop" % far)
	Net.set_rule("free_building", true)
	await tap("slot1")


func _signs() -> void:
	_load([_row(1, "chest", PIER + Vector3(1.2, -0.04, -1.8), {"items": {"plank": 25}})])
	me().teleport(PIER)
	Save.pack = {"plank": 9, "seed_pea": 3}
	Save.hotbar = ["rod", "axe", "", "", "", "", "", "", ""]
	Save.hot = 1
	await wait(0.3)
	check(me().hold_item("plank") and me().held_item == "plank" and Save.hotbar[2] == "plank", "a plank can be held up (%s)" % [Save.hotbar])
	face(_piece(1).pos + Vector3.UP * 0.4)
	await wait(0.2)
	check("LMB  Sign it for plank" in me().hands.prompt, "the chest offers a sign: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await wait(0.2)
	check(_piece(1).data.get("wants") == "plank" and _piece(1).parts.has("sign"), "a click hangs its picture (%s)" % [_piece(1).data.get("wants")])
	check(me().hands.prompt.begins_with("E  Chest for plank"), "and the chest has a name: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await wait(0.2)
	check(_piece(1).data.get("wants") == "kind:%d" % PackOrder.MATERIALS and me().hands.prompt.begins_with("E  Chest for materials"), "again for its whole kind: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await wait(0.2)
	check(not _piece(1).data.has("wants") and not _piece(1).parts.has("sign"), "and once more takes it off")
	await tap("slot1")
	await wait(0.1)
	check(Save.hotbar == ["rod", "axe", "", "", "", "", "", "", ""] and Save.count("plank") == 9, "the plank only borrowed its place (%s)" % [Save.hotbar])
	Save.hotbar = ["rod", "axe", "pick", "hammer", "can", "brush", "bucket", "hoe", "seed_pea"]
	Save.tools = ["rod", "axe", "pick", "hammer", "can", "brush", "bucket", "hoe", "big_pack"]
	await tap("slot2")
	me().hold_item("plank")
	await wait(0.1)
	await tap("slot1")
	await wait(0.1)
	check(Save.hotbar[1] == "axe" and not "plank" in Save.hotbar, "with a full hotbar the axe comes back (%s)" % [Save.hotbar])
	for odd: Variant in ["kind:99", "kind:x", "axe", "no_such_thing", 7, ["plank"], "x".repeat(90)]:
		world.base.ask(1, "chest_sign", {"wants": odd})
	await wait(0.1)
	check(not _piece(1).data.has("wants"), "nonsense on a sign is ignored (%s)" % [_piece(1).data.get("wants")])


func _plan() -> void:
	var at := PIER
	_load([
		_row(1, "chest", at + Vector3(1, 0, -2), {"items": {"plank": 5}}),
		_row(2, "chest", at + Vector3(3, 0, -2), {"items": {}, "wants": "kind:5"}),
		_row(3, "chest", at + Vector3(5, 0, -2), {"items": {}, "wants": "plank"}),
		_row(4, "chest", at + Vector3(7, 0, -2), {"items": {"carrot": 2, "rope": 1}, "wants": "kind:2"}),
		_row(5, "chest", at + Vector3(40, 0, -2), {"items": {"carrot": 2}})])
	var rows := Tidy.plan(world.base, at, {"plank": 12, "stone": 6, "seed_pea": 3, "carrot": 4, "pot": 1})
	var by := {}
	for row: Array in rows:
		by[row[0].id] = row[1]
	check(by == {3: {"plank": 12}, 2: {"stone": 6}, 4: {"seed_pea": 3}}, "planks to their own sign, stone to materials, seeds to seeds; no home for carrots and the pot (%s)" % [by])
	_piece(3).data["items"] = {"glass": Items.STACK * Base.CHEST_SLOTS - 25}
	rows = Tidy.plan(world.base, at, {"plank": 60})
	by = {}
	for row: Array in rows:
		by[row[0].id] = row[1]
	check(by == {3: {"plank": 20}, 2: {"plank": 40}}, "a full chest hands over to the next best (%s)" % [by])


func _put_away() -> void:
	_load([
		_row(1, "chest", PIER + Vector3(1.0, -0.04, -2.0), {"items": {"plank": 5}, "wants": "kind:5"}),
		_row(2, "chest", PIER + Vector3(-1.0, -0.04, -2.0), {"items": {"carrot": 2}})])
	me().teleport(PIER)
	Save.pack = {"plank": 12, "stone": 30, "carrot": 4, "seed_pea": 3, "grilled_fish": 2}
	Save.hotbar = ["rod", "carrot", "grilled_fish", "", "", "", "", "", ""]
	Save.hot = 0
	var before := _all()
	await wait(0.7)
	check(("P  Put 42 things away" in me().hands.keys) != Controls.block(), "the line over the hotbar offers it (%s)" % me().hands.keys)
	await tap("put_away")
	await wait(0.4)
	check(Save.pack == {"carrot": 4, "seed_pea": 3, "grilled_fish": 2}, "one press: the hotbar's carrots and what has no home stay (%s)" % [Save.pack])
	check(_piece(1).data.items == {"plank": 17, "stone": 30}, "the rest is in the right chest (%s)" % [_piece(1).data.items])
	check(_all() == before, "nothing made or lost (%d of %d)" % [_all(), before])
	check(main.hud._note.text.begins_with("Put away 42 things"), "it says so: %s" % main.hud._note.text)
	var lines: Array = main.hud._feed.get_children().map(func(l: Node) -> String: return l.text)
	check(lines.any(func(t: String) -> bool: return t.begins_with("Chest for materials: ")), "and what went where (%s)" % [lines])
	await tap("put_away")
	await wait(0.2)
	check(main.hud._note.text.length() > 10 and _all() == before, "again there's nothing to do, and it says why: %s" % main.hud._note.text)
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	await tap("put_away")
	await wait(0.3)
	check(_piece(2).data.items == {"carrot": 6} and Save.count("grilled_fish") == 2, "off the hotbar, the carrots go to the other carrots (%s)" % [_piece(2).data.items])
	me().teleport(PIER + Vector3(0, 0, 9))
	_load([])
	await wait(0.2)
	await tap("put_away")
	await wait(0.1)
	check(main.hud._note.text == "No chest near here", main.hud._note.text)


## The line dropped between the press and the answer. Coming back settles it, one way or the other.
func _cut_off() -> void:
	_load([_row(1, "chest", PIER + Vector3(1.0, -0.04, -2.0), {"items": {}, "wants": "kind:5"})])
	_tidy().greet(1)
	var t := _tidy()
	var key := t._world_key()
	Save.pack = {"seed_pea": 1}
	var seq := t._seq
	Save.tidy_away[key] = {"seq": seq, "ticket": "0123456789abcdef", "items": {"wood": 5}}
	t.greet(1)
	check(Save.count("wood") == 5 and Save.tidy_away.is_empty(), "the host never heard of it: everything is back in the pack (%s)" % [Save.pack])
	seq = t._seq
	Save.take({"wood": 5})
	Save.tidy_away[key] = {"seq": seq, "ticket": "aaaabbbbccccdddd", "items": {"wood": 5}}
	me().teleport(PIER)
	t._put_away(seq, "aaaabbbbccccdddd", {"wood": 5})
	Save.tidy_away[key] = {"seq": seq, "ticket": "aaaabbbbccccdddd", "items": {"wood": 5}}     # as if the answer never came
	t._put_away(seq, "aaaabbbbccccdddd", {"wood": 5})
	t._put_away(seq, "ffffbbbbccccdddd", {"wood": 5})
	t._put_away(seq - 1, "aaaabbbbccccdddd", {"wood": 5})
	t._put_away(seq + 9, "aaaabbbbccccdddd", {"wood": 5})
	t.greet(1)
	check(_piece(1).data.items == {"wood": 5} and Save.count("wood") == 0 and Save.tidy_away.is_empty(), "it was put away before the line dropped: it's there once, however often it's asked (%s, %s)" % [_piece(1).data.items, Save.pack])


func _lines() -> void:
	var rock := _node("boulder", Vector3(5.5, 1, -30))
	var crab := _beside(rock)
	var chest := crab + Vector3(3.6, 0, 1.2)
	chest.y = world.ground_at(chest + Vector3.UP * 3.0)
	_load([_row(1, TidyData.CRAB, crab, {"out": {}}), _row(2, "chest", chest, {"items": {}}), _row(3, "chest", crab + Vector3(26, 0, 0), {"items": {}})])
	Net.set_rule("free_building", false)
	Net.set_rule("free_ideas", true)
	Save.pack = {"fibre": 3}
	Save.hotbar = ["rod", "piece:basket_line", "", "", "", "", "", "", ""]
	Save.hot = 0
	var stand := (crab + chest) * 0.5 + Vector3(-0.8, 0, 2.6)
	stand.y = world.ground_at(stand + Vector3.UP * 3.0) + 0.1
	me().teleport(stand)
	await wait(0.4)
	await tap("slot2")
	face(TidyData.pin(_piece(1)))
	await wait(0.2)
	check("Start at the wind-up crab" in me().hands.prompt, "a line starts at an end: %s" % me().hands.prompt)
	await tap("reel")
	face(TidyData.pin(_piece(2)))
	await wait(0.2)
	check("Hang it on the chest" in me().hands.prompt, me().hands.prompt)
	await tap("reel")
	await wait(0.3)
	_tidy().fresh()
	check(_tidy().lines.size() == 1 and Save.pack.is_empty(), "two clicks hang it, and it's paid for (%s)" % [Save.pack])
	check(_tidy().line_why(1, 3) == "Those ends are too far apart", "16 m at most")
	check(world.base.why_keep(2) == "", "an empty chest on a line can still go")
	face(TidyData.pin(_piece(1)))
	await wait(0.1)
	await tap("reel")
	face(TidyData.pin(_piece(2)))
	await wait(0.2)
	check("Take the line down" in me().hands.prompt, me().hands.prompt)
	await tap("reel")
	await wait(0.3)
	check(_tidy().lines.is_empty() and Save.pack == {"fibre": 3}, "the same two again take it down and give it back (%s)" % [Save.pack])
	# Taken down with the chest, the line comes back too.
	check(_tidy().hang(1, 2) == "", "hung again")
	await wait(0.2)
	world.base.take_down(2)
	await wait(0.3)
	_tidy().fresh()
	check(Save.count("fibre") == 3 and (Save.count("plank") == 5 or Save.count("piece:chest") == 1) and _tidy().lines.is_empty() and _piece(1).data.get("line_links", PackedInt32Array()).is_empty(), "a chest taken down brings its line back (%s)" % [Save.pack])
	Net.set_rule("free_building", true)
	await tap("slot1")


## A little home: a crab and a machine, a post, and four chests in a row on lines.
func _village(extra := {}) -> void:
	var node := _node("copper", Vector3(-20, -7, -60))
	var crab := _beside(node)
	var row: Array[Vector3] = []
	for i in 6:
		var at := crab + Vector3(3.0 + i * 1.6, 0, 3.0)
		at.y = world.ground_at(at + Vector3.UP * 4.0)
		row.append(at)
	_load([
		_row(1, TidyData.CRAB, crab, {"out": {"copper_ore": 6}}.merged(_links([2]))),
		_row(2, TidyData.POST, row[0], _links([3])),
		_row(3, "chest", row[1], {"items": {}, "wants": "copper_ore"}.merged(extra.get(3, {}), true).merged(_links([4]))),
		_row(4, "chest", row[2], {"items": {"seed_pea": 4, "wood": 25, "pot": 1}}.merged(extra.get(4, {}), true).merged(_links([5]))),
		_row(5, "chest", row[3], {"items": {}, "wants": "kind:2"}.merged(extra.get(5, {}), true).merged(_links([6]))),
		_row(6, "chest", row[4], {"items": {}, "wants": "kind:5"}.merged(extra.get(6, {}), true))])
	_tidy().fresh()


func _travel() -> void:
	Save.pack = {}
	_village()
	var before := _all()
	check(_tidy().lines.size() == 5 and TidyWords.chest_ahead(_tidy(), _piece(1)) == "It goes to the chest for copper ore", "lines need no settings: %s" % TidyWords.chest_ahead(_tidy(), _piece(1)))
	_run(3.0)
	check(not _tidy().shells.is_empty() and _all() == before, "shells are on their way with things in them (%d shells, %d of %d)" % [_tidy().shells.size(), _all(), before])
	# No two of them ever hang in the same spot, wherever they came from.
	var closest := INF
	for i in 400:
		Clock.now += 0.1
		if i % 10 == 0:
			_tidy().tick(1.0)
		var at: Array = []
		for s: Tidy.Shell in _tidy().shells.values():
			if s.born <= Clock.now and s.ends > Clock.now:
				at.append([_tidy().shell_at(s), s.path])
		for a in at.size():
			for c in a:
				if at[a][1][-1] == at[c][1][-1]:
					closest = minf(closest, at[a][0].distance_to(at[c][0]))
	check(closest > 0.55, "shells on their way keep apart (%.2f m at the closest)" % closest)
	_run(75.0)
	var dug := _dug()
	check(int(_piece(3).data.items.get("copper_ore", 0)) >= 6, "ore went to the chest with its sign (%s)" % [_piece(3).data.items])
	check(_piece(5).data.items == {"seed_pea": 4} and _piece(6).data.items == {"wood": 25}, "a chest without a sign passes on what has one elsewhere: seeds %s, materials %s" % [_piece(5).data.items, _piece(6).data.items])
	check(_piece(4).data.items == {"pot": 1}, "and keeps what has none (%s)" % [_piece(4).data.items])
	check(_all() == before + dug, "and every thing is still somewhere (%d of %d)" % [_all(), before + dug])
	# The one call for other parts of the game.
	var rest := _tidy().offer(_piece(1), {"seed_pea": 3, "carrot": 2, "axe": 1, "stone": 5})
	check(rest == {"axe": 1}, "offer() takes what a chest wants and hands back the rest (%s)" % [rest])
	_run(20.0)
	check(int(_piece(5).data.items.get("seed_pea", 0)) == 7 and int(_piece(4).data.items.get("carrot", 0)) == 2, "and it gets there (%s, %s)" % [_piece(5).data.items, _piece(4).data.items])


func _full_chest() -> void:
	var full := {"items": {"glass": Items.STACK * Base.CHEST_SLOTS}}
	_village({3: full, 6: full})
	var before := _all()
	_run(40.0)
	check(_all() == before + _dug() and _tidy().shells.values().filter(func(s: Tidy.Shell) -> bool: return s.waits and s.path[-1] == 3).size() == 1, "the right chest is full: one basket waits there, the rest stays with the crab (%d of %d, %s)" % [_all(), before + _dug(), _piece(1).data.out])
	check("is full" in TidyWords.gatherer(_tidy(), _piece(1)), "and says so: %s" % TidyWords.gatherer(_tidy(), _piece(1)))
	# Filled by hand while a shell is on its way.
	_village()
	_run(2.0)
	check(not _tidy().shells.is_empty(), "a shell is on its way")
	for id: int in [3, 6]:
		_piece(id).data["items"] = {"glass": Items.STACK * Base.CHEST_SLOTS}
	before = _all()
	_run(25.0)
	var waits := 0
	for s: Tidy.Shell in _tidy().shells.values():
		waits += int(s.waits)
	check(waits > 0 and _all() == before + _dug(), "it waits at the end of the line (%d waiting, %d of %d)" % [waits, _all(), before + _dug()])
	check(TidyHands._waiting(_tidy(), 3) != "", "the chest says what waits: %s" % TidyHands._waiting(_tidy(), 3))
	_piece(3).data["items"] = {}
	_run(12.0)
	check(int(_piece(3).data.items.get("copper_ore", 0)) >= 6, "and goes in as soon as there's room (%s)" % [_piece(3).data.items])


func _taken_down() -> void:
	_village()
	var before := _all()
	_run(3.0)
	var links: PackedInt32Array = _piece(3).data.line_links
	check(_tidy().shells.size() >= 2, "shells on the way (%d)" % _tidy().shells.size())
	_piece(1).data["line_links"] = PackedInt32Array()
	_tidy().invalidate()
	_run(1.0)
	check(_all() == before + _dug() and _sum(_piece(1).data.out) >= 6, "the line is gone: the ore is back in the crab's basket (%s)" % [_piece(1).data.out])
	_village()
	_run(3.0)
	before = _all() - _dug()
	world.base._remove(3)
	_run(2.0)
	check(_all() == before + _dug(), "the chest it was going to is gone: nothing is (%d of %d)" % [_all(), before + _dug()])
	_run(60.0)
	check(_all() == before + _dug() and links.size() == 1, "nor later (%d of %d)" % [_all(), before + _dug()])
	# Everything gone at once, with things in the water: kept until there's a chest again.
	_village()
	_run(2.0)
	var on_way := 0
	for s: Tidy.Shell in _tidy().shells.values():
		on_way += _sum(s.items)
	for id: int in [3, 4, 5, 6]:
		_piece(id).data["items"] = {}
	_piece(1).data["out"] = {}
	for id: int in [3, 4, 5, 6, 1]:
		world.base._remove(id)
	_run(6.0)
	var kept := 0
	for row: Dictionary in _tidy().loose:
		kept += _sum(row.items)
	check(on_way > 0 and kept == on_way, "with no chest left at all they're kept safe (%d of %d)" % [kept, on_way])
	world.save_world()
	world.load_world()
	kept = 0
	for row: Dictionary in _tidy().loose:
		kept += _sum(row.items)
	check(kept == on_way, "also over a save (%d)" % kept)
	world.base._add(20, "chest", Vector3i.ZERO, 0, _piece(2).pos + Vector3(2, 0, 0), 0.0, {"items": {}}, false)
	_run(6.0)
	check(_sum(_piece(20).data.items) == on_way and _tidy().loose.is_empty(), "and move into the next chest that stands (%s)" % [_piece(20).data.items])


func _saved() -> void:
	_village()
	_run(4.0)
	var before := _all()
	var on_way := _tidy().shells.size()
	check(on_way > 0, "%d shells on the way" % on_way)
	world.save_world()
	world.load_world()
	check(_tidy().shells.size() == on_way and _all() == before, "a save keeps what is on its way (%d shells, %d of %d)" % [_tidy().shells.size(), _all(), before])
	_run(30.0)
	check(_tidy().lines.size() == 5 and _piece(5).data.items == {"seed_pea": 4} and _all() == before + _dug(), "and it arrives after loading (%s)" % [_piece(5).data.items])


func _asleep() -> void:
	_village()
	var before := _all()
	_tidy().fast_forward(300.0)
	check(_all() == before and _dug() == 0, "a night's sleep: nothing dug, nothing lost (%d of %d)" % [_all(), before])
	check(int(_piece(3).data.items.get("copper_ore", 0)) == 6 and _piece(5).data.items == {"seed_pea": 4}, "and you wake up to tidy chests (%s)" % [_piece(3).data.items])


func _fish() -> void:
	var at := Vector3(-24.0, 0, -52.0)
	at.y = world.terrain.height(at.x, at.z)
	var other := at + Vector3(4, 0, 0)
	other.y = world.terrain.height(other.x, other.z)
	var fish := [{"species": 0, "weight": 0.4}, {"species": 1, "weight": 1.2}, {"species": 0, "weight": 0.3}]
	_load([_row(1, "trap", at, {"fish": fish.duplicate(true), "next": 9999.0}.merged(_links([2]))), _row(2, TidyData.BARREL, other, {"fish": []})])
	_run(25.0)
	check(_piece(2).data.fish == fish and _piece(1).data.fish.is_empty(), "a trap's fish travel to the barrel, each as it was (%s)" % [_piece(2).data.fish])
	check(world.base.why_keep(2) == "Empty it first", "a barrel with fish stays")
	me().teleport(other + Vector3(0, 0.4, 1.8))
	Save.bag.clear()
	world.base.ask(2, "barrel_take", {"n": 2})
	world.base.ask(2, "barrel_take", {"n": -4})
	world.base.ask(2, "barrel_take", {"n": "all"})
	check(Save.bag.size() == 2 and _piece(2).data.fish.size() == 1, "take two and one stays (%d, %d)" % [Save.bag.size(), _piece(2).data.fish.size()])
	var many: Array = []
	for i in Tidy.FISH_ROOM:
		many.append({"species": 0, "weight": 0.2})
	_piece(2).data["fish"] = many
	_piece(1).data["fish"] = fish.duplicate(true)
	_run(20.0)
	check(_piece(1).data.fish.size() == 3 and _piece(2).data.fish.size() == Tidy.FISH_ROOM, "a full barrel makes the trap wait")


## From the first end to the second: a box sends everything on. And where things settle by themselves.
func _ways() -> void:
	Clock.now = Clock.DAY * 9.05
	var at := Vector3(-18.0, 0, 8.0)
	var spots: Array[Vector3] = []
	for i in 5:
		var to := at + Vector3((i % 3) * 3.0, 0, (i / 3) * 3.0)
		to.y = world.terrain.height(to.x, to.z)
		spots.append(to)
	var way := func(ids: Array, there: Array) -> Dictionary:
		var out := {"line_links": PackedInt32Array(ids), "line_ways": {}}
		for i in ids.size():
			out.line_ways[ids[i]] = there[i]
		return out
	_load([_row(1, "chest", spots[0], {"items": {"tomato": 14, "wood": 3}}.merged(way.call([2], [1]))), _row(2, "chest", spots[1], {"items": {}})])
	_run(30.0)
	check(_piece(1).data.items.is_empty() and _piece(2).data.items == {"tomato": 14, "wood": 3}, "a line from a box to a box takes everything along (%s)" % [_piece(2).data.items])
	_load([_row(1, "chest", spots[0], {"items": {"tomato": 14}}.merged(way.call([2], [-1]))), _row(2, "chest", spots[1], {"items": {"wood": 5}})])
	_run(30.0)
	check(_piece(1).data.items == {"tomato": 14, "wood": 5}, "clicked the other way round it goes the other way (%s)" % [_piece(1).data.items])
	_load([_row(1, "chest", spots[0], {"items": {"tomato": 4}}.merged(_links([2]))), _row(2, "chest", spots[1], {"items": {}})])
	_run(30.0)
	check(_piece(1).data.items == {"tomato": 4}, "lines of old worlds carry what they always did (%s)" % [_piece(1).data.items])
	_load([_row(1, "chest", spots[0], {"items": {"tomato": 4}}.merged(way.call([2, 3], [1, -1]))), _row(2, "chest", spots[1], {"items": {}}.merged(way.call([3], [1]))), _row(3, "chest", spots[2], {"items": {}})])
	_run(60.0)
	check(_sum(_piece(1).data.items) + _sum(_piece(2).data.items) + _sum(_piece(3).data.items) == 4 and _tidy().shells.is_empty(), "in a circle nothing runs round for ever")
	# A post with two lines out: whoever has some gets more, anything new goes where there's most room.
	_village({3: {"wants": ""}, 4: {"items": {"copper_ore": 1, "stone": 2}}, 5: {"wants": ""}, 6: {"wants": "", "items": {"glass": 90}}})
	for id: int in [3, 5, 6]:
		_piece(id).data.erase("wants")
	_piece(1).data["out"] = {"copper_ore": 6, "seed_pea": 5}
	_tidy().invalidate()
	_run(40.0)
	check(int(_piece(4).data.items.get("copper_ore", 0)) >= 7, "ore goes to the chest that has some (%s)" % [_piece(4).data.items])
	check(int(_piece(3).data.items.get("seed_pea", 0)) == 5 or int(_piece(5).data.items.get("seed_pea", 0)) == 5, "seeds to an empty one (%s, %s)" % [_piece(3).data.items, _piece(5).data.items])


## A whole bed for a day: snail, mole and crab, one chest for both, and nobody touches a thing.
func _home_farm() -> void:
	Clock.now = Clock.DAY * 10.03
	var at := Vector3(-18.0, 0, 8.0)
	var spot := func(x: float, z: float) -> Vector3: return Vector3(at.x + x, world.terrain.height(at.x + x, at.z + z), at.z + z)
	var plots: Array[Dictionary] = []
	for i in 6:
		plots.append(Garden.plant(["carrot", "radish", "carrot", "radish", "carrot", "radish"][i], 1, 0.3 + 0.1 * i, 0.2))
	_load([
		_row(1, "planter", spot.call(0, 0), {"plots": plots, "moisture": 0.4, "rich": 0}),
		_row(2, TidyData.CRAB, spot.call(0.35, 1.2), {"out": {}, "wound": Toys.until_evening()}.merged({"line_links": PackedInt32Array([5]), "line_ways": {5: 1}}), PI),
		_row(3, TidyData.MOLE, spot.call(-1.4, 0), {"out": {}, "wound": Toys.until_evening(), "seeds": {}}.merged({"line_links": PackedInt32Array([5]), "line_ways": {5: -1}}), PI / 2),
		_row(4, TidyData.SNAIL, spot.call(0, -1.05), {"out": {}, "wound": Toys.until_evening()}, PI / 2),
		_row(5, "chest", spot.call(2.6, 0.6), {"items": {"seed_carrot": 6, "seed_radish": 6}}),
		_row(6, "barrel", spot.call(-2.2, -2.2), {"water": 12})])
	Save.pack = {}
	_tidy().made.clear()
	_tidy().used.clear()
	var began := _all_and_seeds()
	var picked := 0
	while not Clock.is_night():
		Clock.now += 1.0
		_tidy().tick(1.0)
		if int(Clock.now) % 2 == 0:
			world.base._run(2.0, false)
	_run(3.0)
	picked = int(_tidy().made.get("carrot", 0)) + int(_tidy().made.get("radish", 0))
	var chest: Dictionary = _piece(5).data.items
	var moisture: float = _piece(1).data.moisture
	print("NOTE  a day of one bed alone: picked %s, planted %s, in the chest %s, damp %.2f, water left %d" % [_tidy().made, _tidy().used, chest, moisture, int(_piece(6).data.water)])
	check(picked >= 6 and _sum(_tidy().used) >= 3, "by itself it was picked and planted again all day")
	check(int(chest.get("carrot", 0)) + int(chest.get("radish", 0)) >= 6, "and the harvest is in the chest (%s)" % [chest])
	var free: int = 6 - _piece(1).data.plots.filter(func(plot: Dictionary) -> bool: return plot.has("crop")).size()
	check(free <= 1, "every place is planted again, but for what the crab picked last thing (%d free)" % free)
	check(moisture > 0.3, "and damp (%.2f)" % moisture)
	check(_all_and_seeds() == began + _sum(_tidy().made) - _sum(_tidy().used), "nothing lost, nothing doubled (%d of %d)" % [_all_and_seeds(), began + _sum(_tidy().made) - _sum(_tidy().used)])
	for id: int in [2, 3, 4]:
		check(_piece(id).data.pace == Tidy.Pace.ASLEEP, "%s is asleep in the evening" % _piece(id).kind)


## Also what's in a mole's tub and in a mill.
func _all_and_seeds() -> int:
	var n := _all(false)
	for p: Base.Piece in world.base.pieces.values():
		n += _sum(p.data.get("seeds", {}))
		var m: Dictionary = p.data.get("mill", {})
		n += int(m.get("wheat", 0)) + int(m.get("flour", 0))
	return n


func _where() -> String:
	var out := []
	for p: Base.Piece in world.base.pieces.values():
		for part: String in ["items", "out", "seeds"]:
			if not p.data.get(part, {}).is_empty():
				out.append("%d %s %s" % [p.id, part, p.data[part]])
	for s: Tidy.Shell in _tidy().shells.values():
		out.append("shell %s %s" % [s.items, s.path])
	return "%s, waiting %s" % [out, _tidy().loose]


## A line brings wheat to the mill and takes flour home, and never turns the stone. Anything with
## the common face of src/trade/works.gd is served the same way.
class Pot extends Works.Face:
	func accepts(p: Base.Piece, item: String) -> int:
		return 3 - Tidy.held(p.data.get("in", {})) if item == "tomato" else 0

	func put(p: Base.Piece, item: String, n: int) -> int:
		var inside: Dictionary = p.data.get_or_add("in", {})
		inside[item] = int(inside.get(item, 0)) + n
		return n


func _mill() -> void:
	var table := PIER + Vector3(0.0, -0.04, -2.2)
	_load([
		_row(1, "table", table, {}),
		_row(2, SparkMill.KIND, table + Vector3.UP * Base.top_of(_table(table)), {}.merged(_links([3]))),
		_row(3, "chest", PIER + Vector3(2.6, -0.04, -2.2), {"items": {"wheat": 14, "stone": 3}})])
	_run(30.0)
	check(int(BakeRules.mill(_piece(2)).get("wheat", 0)) == SparkMill.HOPPER and int(_piece(3).data.items.get("wheat", 0)) == 4, "a line fills the mill's hopper and no more (%s, %s)" % [BakeRules.mill(_piece(2)), _piece(3).data.items])
	check(int(BakeRules.mill(_piece(2)).get("flour", 0)) == 0 and int(_piece(3).data.items.get("flour", 0)) == 0, "turning the stone is left to paws")
	_piece(2).data.mill["flour"] = 6
	_piece(2).data.mill["wheat"] = 4
	_run(30.0)
	check(int(_piece(3).data.items.get("flour", 0)) == 6 and int(BakeRules.mill(_piece(2)).get("wheat", 0)) == 8, "the flour rides home and wheat comes after it (%s, %s)" % [_piece(3).data.items, BakeRules.mill(_piece(2))])
	Works.join("solder_bench", Pot.new())            # a stand-in for the pots of src/trade
	_load([_row(1, "solder_bench", PIER + Vector3(0, -0.04, -2.2), {"out": {"glass": 2}}.merged(_links([2]))), _row(2, "chest", PIER + Vector3(2.6, -0.04, -2.2), {"items": {"tomato": 9}})])
	_run(30.0)
	check(_piece(1).data.get("in") == {"tomato": 3} and int(_piece(2).data.items.get("tomato", 0)) == 6 and int(_piece(2).data.items.get("glass", 0)) == 2, "any machine with the common face gets what it takes and gives what's done (%s, %s)" % [_piece(1).data, _piece(2).data.items])
	Works._faces.erase("solder_bench")


func _table(at: Vector3) -> Base.Piece:
	var p := Base.Piece.new()
	p.kind = "table"
	p.pos = at
	return p


## Whatever happens in whatever order: lines hung and taken down, chests filled, emptied and removed,
## toys wound up, moles fed, the world saved and loaded. Every single thing is counted each turn.
func _thousand() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	Clock.now = Clock.DAY * 12.02
	var at := Vector3(-18.0, 0, 8.0)
	var rows: Array = []
	var id := 1
	var spot := func(x: float, z: float) -> Vector3: return Vector3(at.x + x, world.terrain.height(at.x + x, at.z + z), at.z + z)
	for i in 3:
		var plots: Array[Dictionary] = []
		for n in 6:
			plots.append(Garden.plant(["carrot", "radish", "tomato", "pea"][(i + n) % 4], 1, rng.randf_range(0.5, 1.0), 0.5))
		rows.append(_row(id, "planter", spot.call(0, i * 3.4), {"plots": plots, "moisture": 0.5, "rich": 0}))
		rows.append(_row(id + 1, TidyData.CRAB, spot.call(0.35, i * 3.4 + 1.2), {"out": {}}, PI))
		rows.append(_row(id + 2, TidyData.MOLE, spot.call(-1.4, i * 3.4), {"out": {}, "seeds": {"seed_carrot": 2}}, PI / 2))
		rows.append(_row(id + 3, "chest", spot.call(3.0, i * 3.4), {"items": {"seed_pea": 4, "seed_tomato": 3, "wood": 6}}))
		rows.append(_row(id + 4, "chest", spot.call(5.0, i * 3.4), {"items": {"stone": 9}}))
		rows.append(_row(id + 5, TidyData.POST, spot.call(4.0, i * 3.4 + 1.6), {}))
		id += 6
	rows.append(_row(id, SparkMill.KIND, spot.call(7.0, 0), {}))
	rows.append(_row(id + 1, "barrel", spot.call(-3.0, -3.0), {"water": 20}))
	_load(rows)
	Save.pack = {}
	me().teleport(spot.call(2.0, 3.4) + Vector3.UP * 0.2)
	_tidy().made.clear()
	_tidy().used.clear()
	var count := _all_and_seeds() + _sum(Save.pack)
	var added := 0
	var next := 100
	var through := 0
	var done := {}
	var wrong := ""
	for turn in 1000:
		var ends := _tidy().ends.keys()
		var any: Base.Piece = _piece(ends[rng.randi() % ends.size()]) if not ends.is_empty() else null
		var what: String = ["run", "run", "run", "run", "line", "line", "add", "take", "wind", "remove", "ripen", "save", "feed", "sleep", "sign"][rng.randi() % 15]
		done[what] = int(done.get(what, 0)) + 1
		match what:
			"run":
				_run(rng.randf_range(1.0, 14.0))
			"line":
				var other: Base.Piece = _piece(ends[rng.randi() % ends.size()])
				if any == null or other == null or any == other or not Tidy.span_ok(any, other):
					continue
				var line := Power.pair(any.id, other.id)
				var first := _piece(line.x)
				var links: PackedInt32Array = first.data.get("line_links", PackedInt32Array())
				if links.has(line.y):
					links.remove_at(links.find(line.y))
				else:
					links.append(line.y)
					first.data.get_or_add("line_ways", {})[line.y] = 1 if rng.randf() < 0.5 else -1
				first.data["line_links"] = links
				_tidy().invalidate()
			"add":
				if any != null and Base.is_store(any.kind):
					var item: String = ["wheat", "seed_carrot", "seed_radish", "tomato", "stone", "wood", "glass"][rng.randi() % 7]
					var n := int(PackOrder.fit(any.data.items, {item: rng.randi_range(1, 400)}, Base.CHEST_SLOTS).get(item, 0))
					any.data.items[item] = int(any.data.items.get(item, 0)) + n
					added += n
			"take":
				if any != null and Base.is_store(any.kind) and not any.data.items.is_empty():
					var item: String = any.data.items.keys()[0]
					added -= int(any.data.items[item])
					any.data.items.erase(item)
			"wind":
				for p: Base.Piece in _tidy().gatherers.values():
					_tidy()._wind(p, me())
			"remove":
				if any != null and any.kind in ["chest", TidyData.POST] and _tidy().ends.size() > 9:
					added -= _sum(any.data.get("items", {}))          # what lies in it goes with whoever takes it down
					world.base._remove(any.id)
				else:
					world.base._add(next, "chest", Vector3i.ZERO, 0, spot.call(rng.randf_range(2.0, 8.0), rng.randf_range(-1.0, 8.0)), 0.0, {"items": {}}, false)
					next += 1
			"ripen":
				for p: Base.Piece in world.base.pieces.values():
					if Garden.bed(p.kind):
						for plot: Dictionary in p.data.plots:
							if plot.has("crop"):
								plot.grown = 1.0
			"save":
				if turn % 5 == 0:
					added += _sum(_tidy().made) - _sum(_tidy().used)      # the counting begins anew
					through += _sum(_tidy().made) + _sum(_tidy().used)
					world.save_world()
					world.load_world()
			"feed":
				for p: Base.Piece in _tidy().gatherers.values():
					if p.kind == TidyData.MOLE and _tidy()._feed(p, {"item": "seed_pea", "n": 2}) == "":
						added += 2
			"sleep":
				if Clock.is_night():
					Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 1.04)
					_tidy().fast_forward(200.0)
			"sign":
				if any != null and Base.is_store(any.kind):
					any.data["wants"] = ["", "kind:2", "kind:3", "stone"][rng.randi() % 4]
					if any.data.wants == "":
						any.data.erase("wants")
					_tidy().invalidate()
		_tidy().fresh()
		var now := _all_and_seeds()
		var should := count + added + _sum(_tidy().made) - _sum(_tidy().used)
		if now != should and wrong.is_empty():
			wrong = "turn %d, %s: %d things, should be %d. %s" % [turn, what, now, should, _where()]
			break
	print("NOTE  a thousand turns: %s, %d things came and went" % [done, through + _sum(_tidy().made) + _sum(_tidy().used)])
	check(through > 200, "with a lot going on (%d)" % through)
	check(wrong.is_empty(), "a thousand turns in any order and every thing is still there once (%s)" % wrong)
	var over := world.base.pieces.values().filter(func(p: Base.Piece) -> bool: return Base.is_store(p.kind) and Save.slots_used(p.data.items) > Base.CHEST_SLOTS or p.kind == TidyData.MOLE and Toys.seeds_in(p) > Toys.SEEDS)
	check(over.is_empty(), "and nothing holds more than it can")


## Kettle and filter take what they need from a chest in reach, like crafting does.
func _from_chests() -> void:
	var at := Vector3(-24.0, 0, -52.0)
	at.y = world.terrain.height(at.x, at.z)
	_load([
		_row(1, "water_filter", at, {"water": 0, "media": 0.0}),
		_row(2, "chest", at + Vector3(3, 0.5, 0), {"items": {"sand": 5, "charcoal": 2, "fibre": 9, "wood": 4}}),
		_row(3, "kettle_still", PIER + Vector3(2, -0.04, 0), {"water": 0, "brine": 9.0}),
		_row(4, "chest", PIER + Vector3(4, -0.04, 0), {"items": {"wood": 4}})])
	_run(11.0)
	check(float(_piece(1).data.media) > 40.0 and _piece(2).data.items == {"sand": 3, "charcoal": 1, "fibre": 7, "wood": 4}, "a filter under water fills itself from a chest (%s)" % [_piece(2).data.items])
	check(int(_piece(3).data.get("wood", 0)) + int(ceilf(float(_piece(3).data.get("charge", 0.0)) / 12.0)) == 1 and _piece(4).data.items == {"wood": 3}, "a kettle takes one log when the fire is out (%s)" % [_piece(4).data.items])
	_piece(1).data["media"] = 0.0
	_piece(2).data["items"] = {"sand": 5}
	_run(11.0)
	check(_piece(2).data.items == {"sand": 5}, "with half of it missing it takes nothing")


## A cold stove and wood in the chest beside it: E brings some, straight into your paws.
func _fetching() -> void:
	_load([
		_row(1, "stove", PIER + Vector3(0.2, -0.04, -2.2), {}),
		_row(2, "chest", PIER + Vector3(-0.8, -0.04, 1.6), {"items": {"wood": 12, "charcoal": 3}})])
	me().teleport(PIER + Vector3(0.2, 0, -0.4))
	Save.pack = {}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	Save.hot = 1
	await wait(0.3)
	var found := false
	for y: float in [0.2, 0.3, 0.4, 0.5, 0.6]:
		for x: float in [-0.7, -0.5, -0.3, 0.0, 0.3, 0.5, 0.7]:
			face(_piece(1).pos + Vector3(x, y, 0.4))
			await wait(0.05)
			if "from the chest" in me().hands.keys:
				found = true
				break
		if found:
			break
	check(found, "looking at the fire door it offers wood (%s)" % me().hands.keys)
	await tap("interact")
	await wait(0.4)
	check(me().held_item == "wood" and Save.count("wood") == 5 and int(_piece(2).data.items.wood) == 7, "E gets five into your paws (%s, %s)" % [me().held_item, _piece(2).data.items])
	check("Add fuel" in me().hands.keys, "ready to feed the fire (%s)" % me().hands.keys)
	await tap("slot1")


func _finding() -> void:
	_load([
		_row(1, "chest", PIER + Vector3(1.2, -0.04, -1.8), {"items": {"plank": 25}}),
		_row(2, "chest", PIER + Vector3(-1.2, -0.04, -1.8), {"items": {"stone": 5}}),
		_row(3, "parts_shelf", PIER + Vector3(0, -0.04, 3.0), {"items": {"plank": 4}})])
	me().teleport(PIER)
	Save.pack = {"plank": 2}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	await wait(0.2)
	me().hold_item("plank")
	await wait(0.6)
	var f := _tidy().finder
	check(f.visible and f._shown == {1: 25, 3: 4}, "holding a plank lights up the chests with planks (%s)" % [f._shown])
	await tap("slot1")
	await wait(1.4)
	check(not f.visible, "and it fades when you hold something else")
	_panels().open("pack")
	await wait(0.2)
	for b: Button in _panels().find_children("*", "Button", true, false):
		if b.has_meta("item") and b.get_meta("item") == "plank":
			b.mouse_entered.emit()
	await wait(0.6)
	check("29 in 2 chests here" in _panels()._info.text, "pointing at it in the pack says how many: %s" % _panels()._info.text)
	_panels().close()
	await wait(0.3)
	check(f.visible and f._shown.size() == 2, "and they're lit when the window closes")
	f.stop()


## Sixty chests, twenty crabs, everything on lines, for a long while: the sum has to stay right
## and the slow tick has to stay cheap.
func _long_run() -> void:
	var rows: Array = []
	var at := Vector3(-60, 0, 20)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var stuff := ["wood", "plank", "stone", "seed_pea", "seed_carrot", "carrot", "tomato", "rope", "glass", "copper", "pot", "sea_glass_blue", "grilled_fish", "compost"]
	for i in 60:
		var pos := at + Vector3((i % 10) * 4.0, 0, (i / 10) * 4.0)
		var items := {}
		for n in rng.randi_range(0, 9):
			items[stuff[rng.randi() % stuff.size()]] = rng.randi_range(1, 60)
		var data := {"items": items}
		if i % 3 == 1:
			data["wants"] = "kind:%d" % (i % 8)
		elif i % 3 == 2:
			data["wants"] = stuff[i % stuff.size()]
		var links: Array = []
		if i % 10 < 9:
			links.append(i + 2)
		if i % 10 == 0 and i < 50:
			links.append(i + 11)
		rows.append(_row(i + 1, "chest", pos, data.merged(_links(links))))
	for i in 20:
		var pos := at + Vector3((i % 10) * 4.0 + 1.6, 0, (i / 10) * 8.0 + 1.6)
		rows.append(_row(100 + i, TidyData.CRAB, pos, {"out": {"stone": i % 7}}))
	_load(rows)
	for i in 20:
		_piece(1 + (i % 10) + (i / 10) * 20).data["line_links"] = PackedInt32Array(_piece(1 + (i % 10) + (i / 10) * 20).data.line_links + PackedInt32Array([100 + i]))
	Save.pack = {}
	_tidy().invalidate()
	_tidy().fresh()
	check(_tidy().lines.size() > 70, "%d lines between sixty chests and twenty crabs" % _tidy().lines.size())
	var before := _all()
	var took := 0
	var worst := 0
	_tidy().invalidate()
	var r0 := Time.get_ticks_usec()
	_tidy().fresh()
	print("NOTE  working out the lines again after building something: %.2f ms" % ((Time.get_ticks_usec() - r0) / 1000.0))
	for minute in 30:
		for p: Base.Piece in _tidy().gatherers.values():
			p.data["wound"] = 9000.0
		for second in 60:
			Clock.now += 1.0
			var t0 := Time.get_ticks_usec()
			_tidy().tick(1.0)
			var t := Time.get_ticks_usec() - t0
			took += t
			worst = maxi(worst, t)
		if minute == 9:
			world.base._remove(33)          # with things in it, that's part of the loss we know of
			before -= 0
		if _all() != before + _dug():
			if minute == 9:
				before = _all() - _dug()
			else:
				check(false, "minute %d: %d things, should be %d" % [minute, _all(), before + _dug()])
				break
	check(_all() == before + _dug(), "half an hour later every thing is there: %d, of which %d dug" % [_all(), _dug()])
	print("NOTE  slow tick with 60 chests and 20 crabs: %.2f ms on average, %.2f ms at worst, once a second" % [took / 1800.0 / 1000.0, worst / 1000.0])
	check(took / 1800.0 < 4000.0, "and the slow tick is cheap")
	var wrong := []
	for p: Base.Piece in world.base.pieces.values():
		if Base.is_store(p.kind) and Save.slots_used(p.data.items) > Base.CHEST_SLOTS:
			wrong.append(p.id)
	check(wrong.is_empty(), "no chest holds more than it can (%s)" % [wrong])
	_load([])


## A server with many homes: a hundred toys at beds, digging and asleep, and two hundred lines. All
## of them together may cost the host next to nothing.
func _many_homes() -> void:
	Clock.now = Clock.DAY * 40.05
	var at := Vector3(-60, 0, 20)
	var rows: Array = []
	var id := 1
	for home in 17:
		var x := (home % 5) * 16.0
		var z := (home / 5) * 12.0
		var ids: Array = []
		for i in 2:
			var plots: Array[Dictionary] = []
			for n in 6:
				plots.append(Garden.plant(["carrot", "radish", "tomato"][(n + home) % 3], 1, 1.0, 0.7))
			rows.append(_row(id, "planter", at + Vector3(x, 0, z + i * 4.0), {"plots": plots, "moisture": 0.5, "rich": 0}))
			rows.append(_row(id + 1, TidyData.CRAB, at + Vector3(x + 0.3, 0, z + i * 4.0 + 1.2), {"out": {}}, PI))
			rows.append(_row(id + 2, TidyData.MOLE, at + Vector3(x - 1.4, 0, z + i * 4.0), {"out": {}, "seeds": {"seed_carrot": 3}}, PI / 2))
			rows.append(_row(id + 3, TidyData.SNAIL, at + Vector3(x, 0, z + i * 4.0 - 1.05), {"out": {}}, PI / 2))
			ids.append_array([id + 1, id + 2])
			id += 4
		var before := id
		for i in 9:
			rows.append(_row(id, "chest", at + Vector3(x + 3.0 + (i % 3) * 1.8, 0, z + (i / 3) * 1.8), {"items": {["seed_carrot", "wood", "stone", "seed_tomato", "glass", "rope", "carrot", "fibre", "plank"][i]: 30}}.merged(_links([id + 1] if i < 8 else []))))
			id += 1
		rows.append(_row(id, "barrel", at + Vector3(x - 3.0, 0, z), {"water": 20}))
		id += 1
		for i in ids.size():
			for row: Array in rows:
				if row[0] == ids[i]:
					row[6].merge(_links([before + i]))
	_load(rows)
	_tidy().fresh()
	var toys := world.base.pieces.values().filter(func(p: Base.Piece) -> bool: return Toys.is_one(p.kind)).size()
	check(toys >= 100 and _tidy().lines.size() >= 190, "%d toys and %d lines in 17 homes" % [toys, _tidy().lines.size()])
	_tidy().made.clear()
	_tidy().used.clear()
	var before := _all_and_seeds()
	var took := 0
	var worst := 0
	for second in 400:
		Clock.now += 1.0
		if second % 80 == 79:
			for p: Base.Piece in world.base.pieces.values():
				if Garden.bed(p.kind):
					p.data["moisture"] = 0.35
					for plot: Dictionary in p.data.plots:
						if plot.has("crop"):
							plot.grown = 1.0
		var t0 := Time.get_ticks_usec()
		_tidy().tick(1.0)
		var t := Time.get_ticks_usec() - t0
		took += t
		worst = maxi(worst, t)
	print("NOTE  slow tick with %d toys and %d lines: %.2f ms on average, %.2f ms at worst, once a second. %d things went through" % [toys, _tidy().lines.size(), took / 400.0 / 1000.0, worst / 1000.0, _sum(_tidy().made) + _sum(_tidy().used)])
	check(took / 400.0 < 6000.0 and _sum(_tidy().made) > 200, "and it stays cheap")
	check(_all_and_seeds() == before + _sum(_tidy().made) - _sum(_tidy().used), "nothing lost in all that (%d)" % _all_and_seeds())
	_load([])


## What a home with all six toys picks on a day somebody only winds them up, at the farm stand's
## prices. None of it sells itself: stands sell a thing a minute or so, all else wants paws.
func _worth() -> void:
	var at := Vector3(-18.0, 0, 8.0)
	var spot := func(x: float, z: float) -> Vector3: return Vector3(at.x + x, world.terrain.height(at.x + x, at.z + z), at.z + z)
	for crop: String in ["tomato", "carrot", "pumpkin"]:
		Clock.now = Clock.DAY * 41.0 + 2.0
		var rows: Array = []
		var id := 1
		for pair in 2:
			var plots: Array[Dictionary] = []
			for n in 6:
				plots.append(Garden.plant(crop, 1, 0.15 * n, 0.1 * n))
			rows.append(_row(id, "planter", spot.call(pair * 7.0, 0), {"plots": plots, "moisture": 0.5, "rich": 0}))
			id += 1
			rows.append(_row(id, TidyData.CRAB, spot.call(pair * 7.0 + 0.35, 1.2), {"out": {}, "line_links": PackedInt32Array([id + 3]), "line_ways": {id + 3: 1}}, PI))
			rows.append(_row(id + 1, TidyData.MOLE, spot.call(pair * 7.0 - 1.4, 0), {"out": {}, "seeds": {Items.seed_of(crop): 8}}, PI / 2))
			rows.append(_row(id + 2, TidyData.SNAIL, spot.call(pair * 7.0, -1.05), {"out": {}}, PI / 2))
			rows.append(_row(id + 3, "chest", spot.call(pair * 7.0 + 3.0, 1.2), {"items": {}}))
			rows.append(_row(id + 4, "barrel", spot.call(pair * 7.0 - 2.4, -2.0), {"water": 20}))
			id += 5
		_load(rows)
		_tidy().made.clear()
		_tidy().used.clear()
		for day in 2:                      # the second day counts, the first one gets it going
			if day == 1:
				_tidy().made.clear()
				_tidy().used.clear()
			for p: Base.Piece in _tidy().gatherers.values():
				p.data["wound"] = Toys.until_evening()
				p.data["out"] = {}
			for second in int(Clock.DAY / 2.0):
				Clock.now += 2.0
				_tidy().tick(1.0)
				_tidy().tick(1.0)
				world.base._run(2.0, false)
		var worth := 0.0
		for item: String in _tidy().made:
			worth += FarmStand.price_of(item) * (int(_tidy().made[item]) - int(_tidy().used.get(item, 0))) if FarmStand.sellable(item) else 0.0
		print("NOTE  six toys, two beds of %s, a whole day: %s, worth $%.0f at a stand, that's $%.1f a minute" % [crop, _tidy().made, worth, worth / (Clock.DAY / 60.0)])
		check(worth > 0.0 and worth / (Clock.DAY / 60.0) <= 20.0, "that's a help and no more, a quarter of what one brings who plays (%s)" % crop)
		var paws := Tidy.held(Garden.loot({"crop": crop, "care": 1.0, "care_time": 1.0, "grown": 1.0}))
		var toys := Tidy.held(Garden.loot({"crop": crop, "care": 1.0, "care_time": 1.0, "grown": 1.0, "toy": true}))
		check(toys < paws, "from one plant paws get %d and a toy %d (%s)" % [paws, toys, crop])
	_load([])


func _windows() -> void:
	Save.pack = {"plank": 30, "stone": 12}
	_load([_row(1, "chest", PIER + Vector3(1.2, -0.04, -1.8), {"items": {"plank": 25}})])
	me().teleport(PIER)
	await wait(0.2)
	for what: String in ["pack", "chest"]:
		_panels().open(what, 1)
		await wait(0.2)
		var card: Control = _panels().get_child(_panels().get_child_count() - 1)
		for c: Node in _panels().find_children("*", "PanelContainer", true, false):
			if c.size.x > 700.0:
				card = c
				break
		check(card.size.x <= 901.0 and card.size.y <= 601.0, "the %s window still fits (%v)" % [what, card.size])
	_panels().open("pack")
	await wait(0.2)
	# Every line these windows say fits on the line under them.
	var said: Array = TidyData.PIECES.values().map(func(p: Dictionary) -> String: return p.about)
	said.append_array(TidyData.IDEAS.values().map(func(i: Dictionary) -> String: return i.about))
	said.append_array(TidyData.IDEAS.values().map(func(i: Dictionary) -> String: return i.get("tip", "")))
	said.append_array([TidyWords.maker_said("figurine", true), "Sends all that has a home to the chests around. Not what's on your hotbar"])
	var line_: Label = _panels()._info
	for text: String in said:
		var wide := line_.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, line_.get_theme_font_size("font_size")).x
		if wide > line_.size.x:
			check(false, "too long for the window by %d: %s" % [wide - line_.size.x, text])
	var button: Button = null
	for b: Button in _panels().find_children("*", "Button", true, false):
		if b.get_meta("small", "") == "Put away":
			button = b
	check(button != null, "the pack has a Put away button near chests")
	if button != null:
		button.pressed.emit()
		await wait(0.3)
		check(_piece(1).data.items == {"plank": 55} and Save.pack == {"stone": 12}, "and it does the same as the key (%s)" % [_piece(1).data.items])
	_panels().close()


# Together

func _mark(what: String) -> void:
	FileAccess.open(sync.path_join(what), FileAccess.WRITE).close()


func _marked(what: String, seconds := 40.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(sync.path_join(what)), seconds)


func _note(what: String, n: int) -> void:
	var f := FileAccess.open(sync.path_join(what + ".tmp"), FileAccess.WRITE)
	f.store_string(str(n))
	f.close()
	DirAccess.rename_absolute(sync.path_join(what + ".tmp"), sync.path_join(what))


func _read(what: String) -> int:
	return FileAccess.get_file_as_string(sync.path_join(what)).to_int()


func _host() -> void:
	check(Net.host({"port": coop_port(PORT)}) == "", "host opens the port")
	Net.set_rule("free_building", true)
	world.lurker.set_physics_process(false)
	me().teleport(PIER + Vector3(-1.5, 0, 0))
	var rock := _node("boulder", Vector3(5.5, 1, -30))
	_load([
		_row(1, "chest", PIER + Vector3(1.8, -0.04, -2.0), {"items": {"plank": 5}}),
		_row(2, "chest", PIER + Vector3(-1.8, -0.04, -2.0), {"items": {}}),
		_row(3, TidyData.CRAB, _beside(rock), {"out": {"stone": 8}})])
	check(await until(func() -> bool: return world.players.size() == 2, 25.0), "guest joins")
	check(await _marked("signed"), "guest is done with signs")
	check(_piece(1).data.get("wants") == "kind:5" and _piece(2).data.get("wants") == "stone", "the guest's signs hang here too (%s, %s)" % [_piece(1).data.get("wants"), _piece(2).data.get("wants")])
	check(await _marked("away"), "guest put things away")
	check(_piece(1).data.items == {"plank": 25, "wood": 12} and _piece(2).data.items == {"stone": 9}, "and they're in the right chests, once (%s, %s)" % [_piece(1).data.items, _piece(2).data.items])
	# Both press at the same moment, and there's only room for some of it.
	_piece(1).data["items"] = {"glass": Items.STACK * Base.CHEST_SLOTS - 50}
	world.base._tell(_piece(1))
	Save.pack = {"rope": 40}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	_mark("race")
	await wait(0.6)
	check(_tidy().put_away() == "", "host puts away too")
	check(await _marked("raced"), "guest raced")
	await wait(0.4)
	var all := Save.count("rope") + int(_piece(1).data.items.get("rope", 0)) + _read("raced")
	check(all == 80 and Save.slots_used(_piece(1).data.items) <= Base.CHEST_SLOTS, "two at once at a nearly full chest: every rope is somewhere, once (%d here, %d there, %d in the chest)" % [Save.count("rope"), _read("raced"), int(_piece(1).data.items.get("rope", 0))])
	# Lines: the guest hung one from the crab to a chest; both see the shells.
	check(await _marked("hung"), "guest hung a line")
	_tidy().fresh()
	check(_tidy().lines.size() == 1, "the line hangs here too (%s)" % [_tidy().lines])
	var id := 0
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == "chest" and p.id > 3:
			id = p.id
	_piece(3).data["out"] = {"stone": 9}
	world.base._tell(_piece(3))
	check(await until(func() -> bool: return not _tidy().shells.is_empty(), 12.0), "a shell leaves the crab")
	_mark("rides")
	check(await until(func() -> bool: return id > 0 and int(_piece(id).data.items.get("stone", 0)) >= 8, 25.0), "and arrives in the guest's chest (%s)" % [_piece(id).data.items if id > 0 else {}])
	_mark("landed")
	await _garden_for_two()
	# The guest leaves in the middle of a press. Nothing is lost, nothing is there twice.
	check(await until(func() -> bool: return world.players.size() == 1, 60.0), "guest leaves")
	check(await until(func() -> bool: return world.players.size() == 2, 30.0), "and comes back")
	check(await _marked("back"), "the guest counted")
	var here := int(_piece(2).data.items.get("stone", 0)) - 9
	check(here + _read("back") == 10, "a press cut off by leaving: %d in the chest and %d with the guest, ten in all" % [here, _read("back")])
	check(await until(func() -> bool: return world.players.size() == 1, 40.0), "guest leaves for good")


const PLOT := Vector3(-18.0, 0, 8.0)


## A bed of the host's with three toys asleep beside it. The guest winds them up and brings seeds.
func _garden_for_two() -> void:
	var at := func(x: float, z: float) -> Vector3: return Vector3(PLOT.x + x, world.terrain.height(PLOT.x + x, PLOT.z + z), PLOT.z + z)
	Clock.now = Clock.DAY * 12.05
	me().teleport(at.call(3.6, 2.5) + Vector3.UP * 0.1)
	var plots: Array[Dictionary] = []
	for i in 6:
		plots.append(Garden.plant("tomato", 1, 0.5, 0.4))
	plots[4] = Garden.plant("carrot", 1, 1.0, 0.6)
	plots[5] = Garden.empty(1)
	plots[5]["was"] = "carrot"
	var rows := [
		[21, "planter", at.call(0, 0), 0.0, {"plots": plots, "moisture": 0.3, "rich": 0}],
		[22, TidyData.CRAB, at.call(0.35, 1.2), PI, {"out": {}, "wound": 0.0}],
		[23, TidyData.MOLE, at.call(-1.4, 0), PI / 2, {"out": {}, "wound": 0.0, "seeds": {}}],
		[24, TidyData.SNAIL, at.call(0, -1.05), PI / 2, {"out": {}, "wound": 0.0, "drops": 4}],
		[25, "barrel", at.call(-2.4, -2.2), 0.0, {"water": 9}]]
	for row: Array in rows:
		world.base._add.rpc(row[0], row[1], Vector3i.ZERO, 0, row[2], row[3], row[4], false)
	_tidy().invalidate()
	_mark("garden")
	await wait(2.0)
	check(_piece(21).data.moisture <= 0.3 and _piece(21).data.plots[4].has("crop") and _tidy().work.jobs.is_empty(), "asleep they do nothing")
	check(await _marked("wound"), "the guest wound them up")
	check([22, 23, 24].all(func(id: int) -> bool: return Toys.wound(_piece(id)) and _piece(id).data.get("by") == "Moss"), "all three, for everybody")
	check(TidyWords.gatherer(_tidy(), _piece(24)).ends_with("Moss wound it up"), TidyWords.gatherer(_tidy(), _piece(24)))
	check(await until(func() -> bool: return int(_piece(23).data.get("seeds", {}).get("seed_carrot", 0)) >= 3, 6.0), "the guest's seeds are in the tub (%s)" % [_piece(23).data.get("seeds")])
	check(await until(func() -> bool: return _piece(21).data.plots[5].get("crop", "") == "carrot", 25.0), "the mole plants one")
	check(await until(func() -> bool: return int(_piece(22).data.out.get("carrot", 0)) > 0, 25.0), "the crab picks one (%s)" % [_piece(22).data.out])
	check(await until(func() -> bool: return float(_piece(21).data.moisture) > 0.35, 25.0), "and the snail waters (%.2f)" % float(_piece(21).data.moisture))
	var seeds: Dictionary = _piece(23).data.seeds
	var in_all := int(seeds.get("seed_carrot", 0)) + int(_piece(22).data.out.get("seed_carrot", 0))
	check(in_all == 3 + 1 - _piece(21).data.plots.slice(4).filter(func(plot: Dictionary) -> bool: return plot.has("crop")).size(), "every seed is somewhere, once (%d over)" % in_all)
	_note("seeds", in_all)
	_mark("garden_done")
	check(await _marked("garden_seen"), "the guest saw it too")


## As TidyHands does it when somebody clicks a mole with seeds.
func _give_seeds(id: int, n: int) -> void:
	check(Save.take({"seed_carrot": n}), "%d out of the pack" % n)
	world.base._send_paid_use(id, "toy_seeds", {"item": "seed_carrot", "n": n}, world.base._hold_payment({"seed_carrot": n}, []))


func _garden_as_guest() -> void:
	check(await _marked("garden"), "the host has a garden")
	var at := Vector3(PLOT.x + 1.5, world.terrain.height(PLOT.x + 1.5, PLOT.z + 0.1) + 0.1, PLOT.z + 0.1)
	me().teleport(at)
	check(await until(func() -> bool: return _piece(24) != null and _piece(25) != null, 6.0), "its toys are here too")
	await wait(1.4)
	check([22, 23, 24].all(func(id: int) -> bool: return Toys.asleep(_piece(id))), "all three asleep")
	for id: int in [22, 23, 24]:
		world.base.ask(id, "gather_wind")
		await wait(0.3)
	check(await until(func() -> bool: return [22, 23, 24].all(func(id: int) -> bool: return not Toys.asleep(_piece(id))), 5.0), "awake once I wound them up")
	_mark("wound")
	# Seeds that don't get there come back: a toy that's gone, two presses at once, somebody far away.
	Save.pack = {"seed_carrot": 5}
	_give_seeds(99, 1)
	check(await until(func() -> bool: return Save.count("seed_carrot") == 5, 5.0), "a seed for a toy that's gone comes back (%d)" % Save.count("seed_carrot"))
	me().teleport(PIER)
	await wait(0.8)
	_give_seeds(23, 1)
	check(await until(func() -> bool: return Save.count("seed_carrot") == 5, 5.0), "and one from too far away (%d)" % Save.count("seed_carrot"))
	me().teleport(at)
	await wait(0.8)
	_give_seeds(23, 3)
	_give_seeds(23, 2)
	check(await until(func() -> bool: return Save.count("seed_carrot") == 2 and int(_piece(23).data.get("seeds", {}).get("seed_carrot", 0)) >= 3, 6.0), "three seeds from my pack into its tub, two too quick ones back (%s, %d)" % [_piece(23).data.get("seeds"), Save.count("seed_carrot")])
	check(await until(func() -> bool: return _piece(21).data.plots[5].get("crop", "") == "carrot", 30.0), "I see the mole plant one")
	check(await until(func() -> bool: return int(_piece(22).data.out.get("carrot", 0)) > 0, 30.0), "and the crab pick one")
	check(await _marked("garden_done"), "and the host is done")
	await wait(0.6)
	var seeds := int(_piece(23).data.seeds.get("seed_carrot", 0)) + int(_piece(22).data.out.get("seed_carrot", 0))
	check(seeds == _read("seeds"), "the seeds are the same here (%d, %d)" % [seeds, _read("seeds")])
	check(float(_piece(21).data.moisture) > 0.35 and _piece(21).data.plots.all(func(plot: Dictionary) -> bool: return not plot.has("crop") or plot.get("snail", false) or plot.get("toy", false)), "and so is the bed: damp, and marked as theirs")
	_mark("garden_seen")


func _guest() -> void:
	await wait(3.0)
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await until(func() -> bool: return Net.active and world.players.size() == 2 and world.base.pieces.size() == 3, 20.0), "guest is in and sees the pieces")
	world.lurker.set_physics_process(false)
	me().teleport(PIER)
	Save.pack = {"plank": 20, "wood": 12, "stone": 9, "seed_pea": 2}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	Save.hot = 0
	await wait(0.8)
	me().hold_item("plank")
	face(_piece(1).pos + Vector3.UP * 0.4)
	await wait(0.3)
	for i in 2:
		await tap("reel")
		await wait(0.4)
	me().hold_item("stone")
	face(_piece(2).pos + Vector3.UP * 0.4)
	await wait(0.3)
	await tap("reel")
	check(await until(func() -> bool: return _piece(1).data.get("wants") == "kind:5" and _piece(2).data.get("wants") == "stone", 5.0), "signs hang by clicking (%s, %s)" % [_piece(1).data.get("wants"), _piece(2).data.get("wants")])
	await tap("slot1")
	_mark("signed")
	await wait(0.4)
	await tap("put_away")
	check(await until(func() -> bool: return Save.tidy_away.is_empty() and Save.pack == {"seed_pea": 2}, 5.0), "P sends it all home (%s)" % [Save.pack])
	# The same press sent again changes nothing.
	var t := _tidy()
	var done := t._seq - 1
	for n in 3:
		t._put_away.rpc_id(1, done, "0123456789abcdef", {"plank": 20})
	t._put_away.rpc_id(1, done + 5, "0123456789abcdef", {"plank": 20})
	t._put_away.rpc_id(1, done + 1, "0123456789abcdef", {"plank": -20})
	await wait(0.6)
	check(Save.pack == {"seed_pea": 2}, "a repeated press gives nothing back twice (%s)" % [Save.pack])
	_mark("away")
	check(await _marked("race"), "host is ready to race")
	t._seq = done + 2                   # the odd one above was answered too
	Save.pack = {"rope": 40}
	await wait(0.6)
	var word := t.put_away()
	check(word == "" or "full" in word, "both press at once (%s)" % word)
	check(await until(func() -> bool: return Save.tidy_away.is_empty(), 5.0), "answered")
	await wait(0.3)
	_note("raced", Save.count("rope"))
	# Hang a line from the crab to a chest of my own.
	var crab := _piece(3)
	var at := crab.pos + Vector3(3.4, 0, 1.0)
	at.y = world.ground_at(at + Vector3.UP * 3.0)
	var stand := (crab.pos + at) * 0.5 + Vector3(-0.4, 0, 2.4)
	stand.y = world.ground_at(stand + Vector3.UP * 3.0) + 0.1
	me().teleport(stand)
	await wait(0.8)
	Save.pack = {}
	world.base.ask(3, "gather_take", {"items": {"stone": 3}})
	check(await until(func() -> bool: return Save.count("stone") == 3 and _sum(crab.data.out) <= 6, 5.0), "a guest empties the crab's basket")
	crab.data["by"] = ""
	world.base.ask(3, "gather_wind")
	check(await until(func() -> bool: return crab.data.get("by", "") == "Moss", 5.0), "a guest winds it up for everybody (%s)" % crab.data.get("by", ""))
	world.base.ask(3, "toy_pet")
	check(world.base.build("chest", Vector3i.ZERO, 0, at, 0.0) == "", "a chest beside it")
	check(await until(func() -> bool: return world.base.pieces.size() == 4, 5.0), "stands")
	var chest := 0
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == "chest" and p.id > 3:
			chest = p.id
	t.fresh()
	check(t.hang(3, chest) == "", "and a line to it (%s)" % t.line_why(3, chest))
	check(await until(func() -> bool:
		t.fresh()
		return t.lines.size() == 1, 5.0), "hangs")
	_mark("hung")
	check(await _marked("rides"), "a shell is on its way")
	check(not t.shells.is_empty() or int(_piece(chest).data.items.get("stone", 0)) > 0, "seen here too (%d)" % t.shells.size())
	check(await _marked("landed"), "it landed")
	check(await until(func() -> bool: return t.shells.is_empty(), 5.0) and int(_piece(chest).data.items.get("stone", 0)) >= 8, "and is in the chest here too (%s)" % [_piece(chest).data.items])
	await _garden_as_guest()
	# From far away nothing works.
	me().teleport(PIER + Vector3(30, 3, 30))
	await wait(0.6)
	Save.pack = {"stone": 4}
	world.base.ask(1, "chest_sign", {"wants": "wood"})
	world.base.ask(3, "gather_take", {"items": {"stone": 1}})
	check(t.hang(3, chest) != "", "no line from far away")
	await wait(0.6)
	check(_piece(1).data.get("wants") == "kind:5" and Save.count("stone") == 4, "no signs or baskets from far away")
	# Gone in the middle of a press.
	me().teleport(PIER)
	await wait(0.8)
	Save.pack = {"stone": 10}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	check(t.put_away() == "", "a last press")
	Net.leave()
	check(Save.count("stone") == 0 and not Save.tidy_away.is_empty(), "gone before the answer: the ten are written down")
	await wait(1.5)
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await until(func() -> bool: return Net.active and world.players.size() == 2 and world.base.pieces.size() == 9, 20.0), "back again")
	check(await until(func() -> bool: return Save.tidy_away.is_empty(), 8.0), "and it's settled")
	await wait(0.4)
	_note("back", Save.count("stone"))
	await wait(0.6)
	Net.leave()
	await wait(0.3)
