extends "res://tests/cafe_stage.gd"
## Pictures of how a restaurant gets its food: tools/shots.sh /folder stock[:pier,rain,...]

var stock: CafeStock


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",", false)
	if _out.is_empty():
		get_tree().quit(1)
		return
	seed(4179)
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.tips = false
	Settings.now.pixels = 0
	Settings.now.shadows = 2
	Settings.now.bubbles = true
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true}
	Net.play_solo()
	cafe = world.cafe
	stock = cafe.stock
	base = world.base
	Save.player_name = "Hazel"
	world.lurker.set_physics_process(false)
	world.add_child(_cam)
	_cam.far = 610.0
	_fill.omni_range = 7.0
	_fill.light_color = Color("ffe1bc")
	_fill.light_energy = 0.35
	world.add_child(_fill)
	Controls.clean = false
	for scene: String in ["pier", "nap", "rain", "proud", "bucket", "walk", "two", "dusk", "chair", "jetty", "pool", "boat", "goods", "seller", "coming", "beach", "board", "friend", "busy", "things", "spice",
			"play_buy", "play_spice", "play_board", "play_bring", "play_hire", "play_look", "play_sign", "ideas", "log"]:
		if _only.is_empty() or scene in _only:
			await call("_p_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


# ------------------------------------------------------------------ setting the scene

func _place_(part := 0.14, day := 9.0) -> void:
	await _hut(part, day)
	stock.market.day = 9999
	var rec := _rec()
	rec.menu = [{"dish": "honey_butterbelly", "name": "", "price": 1}, {"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "lemon_sprat", "name": "", "price": 1}, {"dish": "tide_skewers", "name": "", "price": 1}]
	rec.served = 40
	base.pieces[at.icebox].data.items = {"egg": 9, "honey": 4, "tomato": 4}
	cafe.tell(at.sign)


func _with_board() -> void:
	at.wanted = 9101
	base._add(9101, StockData.BOARD, Vector3i.ZERO, 0, Vector3(7.0, 1.3, -37.05), 0.0, {}, false)
	await get_tree().physics_frame
	await get_tree().physics_frame


## Somebody at the water, `age` seconds into a cast that bites after `gap`.
func _fisher(n: int, who: String, spot_n: int, age: float, gap := 80.0, kind := 1, rod := StockData.ROD, bucket := []) -> int:
	var home := _live_in(n, who, StockData.JOB, rod)
	_rec().staff[home].bucket = bucket
	var spot: Dictionary = stock.fisher.spots.look(cafe.site(at.sign))[spot_n]
	return _seat(home, spot, age, gap, kind, rod, bucket)


func _seat(home: int, spot: Dictionary, age: float, gap: float, kind: int, rod: String, bucket: Array) -> int:
	var c := {"home": home, "place": at.sign, "who": world.neighbours.homes[home].who, "job": StockData.JOB, "step": "fish", "t": 0.0, "carry": [], "visit": 0, "task": {}, "act": "", "spot": spot}
	cafe.staff.crew[home] = c
	stock.fisher._sit(c)
	var from := Clock.now - age
	stock.fisher._tell(c, {"spot": spot.at, "face": spot.face, "float": spot.float, "seat": spot.seat, "pool": spot.kind == "pool", "back": spot.get("back", false), "cast": from, "bite": from + gap, "up": from + gap + StockFisher.PULL,
		"done": from + gap + StockFisher.PULL + StockFisher.PROUD, "fish": kind, "kilos": 1.4, "bucket": bucket, "rod": rod})
	return home


func _hold_still() -> void:
	_freeze()
	world.neighbours.set_process(false)


func _go_on() -> void:
	_freeze(false)
	world.neighbours.set_process(true)
	main.hud._root.visible = true


func _boat_in(place := 0) -> void:
	stock.market.set_out(at.sign, stock.market._berth(cafe.site(at.sign)))
	stock.market.boat.phase = "moored"
	stock.market.boat.since = Clock.now
	stock.market.boat.plan = stock.market._row(stock.market.boat.dock, stock.market.boat.dock)
	stock.market._publish()
	await _settle(4)


# ------------------------------------------------------------------ fishers

func _p_pier() -> void:
	await _place_(0.10)
	main.hud._root.visible = false
	world.me.teleport(Vector3(1.0, 1.35, -54.0))
	_fisher(0, "tansy", 0, 20.0, 80.0, 1, StockData.ROD, ["sprat", "lampion"])
	_hold_still()
	await _settle(40)
	_look(Vector3(3.9, 2.55, -59.6), Vector3(0.2, 1.75, -61.9), 52.0, 0.4)
	await _settle(6)
	await _snap("pier")
	_look(Vector3(-2.6, 2.3, -64.4), Vector3(0.35, 1.8, -61.2), 48.0, 0.4)
	await _settle(6)
	await _snap("pier_front")
	_look(Vector3(1.7, 3.3, -57.4), Vector3(0.2, 1.2, -63.6), 58.0, 0.2)
	await _settle(6)
	await _snap("pier_back")
	_go_on()


func _p_nap() -> void:
	await _place_(0.24)
	main.hud._root.visible = false
	_fisher(0, "pike", 0, 50.0, 80.0, 1, StockData.LONG_ROD, ["sprat", "sprat", "butterbelly"])
	_hold_still()
	await _settle(40)
	_look(Vector3(-1.7, 2.35, -63.4), Vector3(0.35, 1.95, -61.2), 48.0, 0.4)
	await _settle(6)
	await _snap("nap")
	_go_on()


func _rainy(part: float) -> float:
	Save.world_rules[0].rain = 1.0
	Net.set_rule("rain", 1.0)
	for day in range(3, 60):
		var t := Clock.DAY * (day + part)
		if Weather.intensity(t) > 0.7 and Seasons.of(day + 1) != 3:
			return t
	print("  no rain found")
	return Clock.DAY * (9.0 + part)


func _p_rain() -> void:
	await _place_(0.24)
	main.hud._root.visible = false
	Clock.now = _rainy(0.24)
	_fisher(0, "dew", 0, 50.0, 80.0, 1, StockData.ROD, ["sprat", "lampion", "sprat"])
	_hold_still()
	await _settle(50)
	_look(Vector3(-2.2, 2.6, -63.7), Vector3(0.3, 1.95, -61.2), 48.0, 0.3)
	await _settle(8)
	await _snap("rain")
	_look(Vector3(3.2, 2.9, -58.9), Vector3(0.3, 1.9, -61.4), 48.0, 0.3)
	await _settle(8)
	await _snap("rain_back")
	Net.set_rule("rain", 0)
	Save.world_rules[0].rain = 0
	_go_on()


func _p_proud() -> void:
	await _place_(0.20)
	main.hud._root.visible = false
	world.me.teleport(Vector3(1.0, 1.35, -58.6))
	_fisher(0, "fig", 0, 80.0 + StockFisher.PULL + 1.5, 80.0, 1, StockData.ROD, ["sprat", "lampion"])
	await _settle(4)
	_hold_still()
	await _settle(30)
	_look(Vector3(2.3, 2.45, -59.0), Vector3(0.3, 2.0, -61.2), 48.0, 0.4)
	await _settle(6)
	await _snap("proud")
	_look(Vector3(-2.2, 2.5, -63.2), Vector3(0.3, 2.0, -61.2), 48.0, 0.4)
	await _settle(6)
	await _snap("proud_front")
	Clock.now -= 2.3
	await _settle(10)
	_look(Vector3(4.6, 2.7, -60.0), Vector3(0.4, 1.8, -62.8), 52.0, 0.4)
	await _settle(6)
	await _snap("pull")
	_go_on()


func _carry(home: int, pos: Vector3, look: Vector3, act: String, line: Dictionary) -> void:
	_work(home, pos, look, act)
	cafe.staff.crew[home].line = line
	cafe.staff._tell(cafe.staff.crew[home])


func _p_bucket() -> void:
	await _place_(0.3)
	main.hud._root.visible = false
	var home := _live_in(0, "reed", StockData.JOB, StockData.ROD)
	_hold_still()
	_carry(home, Vector3(8.3, 1.3, -47.4), Vector3(0.1, 0, -1), "carry", {"bucket": ["sprat", "lampion", "butterbelly", "sprat"], "rod": StockData.ROD, "trouble": ""})
	await _settle(40)
	_look(Vector3(6.2, 2.9, -45.7), Vector3(8.5, 1.9, -48.1), 50.0, 0.5)
	await _settle(6)
	await _snap("bucket")
	_go_on()


func _p_walk() -> void:
	await _place_(0.12)
	main.hud._root.visible = false
	var home := _live_in(0, "kip", StockData.JOB, StockData.LONG_ROD)
	_hold_still()
	_carry(home, Vector3(0.2, 1.3, -52.0), Vector3(0.0, 0, -1), "", {"bucket": [], "rod": StockData.LONG_ROD, "trouble": ""})
	await _settle(40)
	_look(Vector3(-2.0, 2.3, -54.6), Vector3(0.2, 1.95, -52.0), 48.0, 0.4)
	await _settle(6)
	await _snap("walk")
	_go_on()


func _p_two() -> void:
	await _place_(0.17)
	main.hud._root.visible = false
	_fisher(0, "nell", 0, 20.0, 80.0, 1, StockData.LONG_ROD, ["sprat", "butterbelly"])
	_fisher(1, "stamp", 1, 48.0, 80.0, 0, StockData.ROD, ["lampion"])
	_hold_still()
	await _settle(40)
	_look(Vector3(-3.3, 2.6, -64.0), Vector3(-0.2, 1.75, -61.3), 50.0, 0.4)
	await _settle(6)
	await _snap("two")
	_look(Vector3(-0.2, 3.1, -57.6), Vector3(-0.2, 1.5, -62.6), 56.0, 0.2)
	await _settle(6)
	await _snap("two_back")
	_go_on()


func _p_dusk() -> void:
	await _place_(0.71)
	main.hud._root.visible = false
	_fisher(0, "wisp", 0, 50.0, 80.0, 1, StockData.ROD, ["sprat", "lampion", "sprat"])
	_hold_still()
	await _settle(40)
	_look(Vector3(-1.9, 2.4, -63.7), Vector3(0.45, 1.8, -61.2), 50.0, 0.1)
	await _settle(6)
	await _snap("dusk")
	_look(Vector3(1.9, 3.0, -57.9), Vector3(0.4, 1.7, -61.6), 52.0, 0.0)
	await _settle(6)
	await _snap("dusk_back")
	_go_on()


func _p_chair() -> void:
	await _place_(0.2)
	main.hud._root.visible = false
	base._add(9201, "rod_holder", Vector3i.ZERO, 0, Vector3(13.2, 1.3, -36.0), PI / 2, {}, false)
	base._add(9202, "cove_chair", Vector3i.ZERO, 0, Vector3(12.1, 1.3, -35.9), -PI / 2, {}, false)
	await _settle(4)
	_fisher(0, "sol", 0, 20.0, 80.0, 1, StockData.ROD, ["sprat"])
	await _settle(30)
	_hold_still()
	await _settle(30)
	_look(Vector3(15.2, 2.6, -38.2), Vector3(12.4, 1.9, -35.9), 50.0, 0.4)
	await _settle(6)
	await _snap("chair")
	_go_on()


## Behind a rail, and in the middle of a narrow walkway behind its ropes.
func _p_jetty() -> void:
	await _place_(0.2)
	main.hud._root.visible = false
	for x in range(1, 5):
		base._add(9300 + x, "walkway", Vector3i(-x, 0, -19), 0, Vector3.ZERO, 0.0, {}, false)
	base._add(9310, "floor", Vector3i(1, 0, -20), 0, Vector3.ZERO, 0.0, {}, false)
	base._add(9311, "rail", Vector3i(1, 0, -20), 0, Vector3.ZERO, 0.0, {}, false)
	await _settle(6)
	var spots := stock.fisher.spots.look(cafe.site(at.sign))
	var home := _live_in(0, "dune", StockData.JOB, StockData.ROD)
	var pal := _live_in(1, "kip", StockData.JOB, StockData.LONG_ROD)
	var one := {}
	var two := {}
	for spot: Dictionary in spots:
		var kind := base.kind_in(Base.key(NeighbourRoom.cell_at(spot.at), 0))
		if kind == "walkway" and (one.is_empty() or spot.at.x < one.at.x):
			one = spot
		elif kind == "floor" and spot.get("back", false) and two.is_empty():
			two = spot
	print("  jetty ", one, " rail ", two)
	if one.is_empty() or two.is_empty():
		return
	_seat(home, one, 20.0, 80.0, 1, StockData.ROD, ["sprat"])
	_seat(pal, two, 20.0, 80.0, 1, StockData.LONG_ROD, ["sprat"])
	_hold_still()
	await _settle(40)
	for row: Array in [[one, "jetty"], [two, "rail"]]:
		var spot: Dictionary = row[0]
		var side: Vector3 = (spot.face as Vector3).rotated(Vector3.UP, 0.75)
		_look(spot.at + side * 3.0 + Vector3.UP * 1.5, spot.at + Vector3.UP * 0.6, 50.0, 0.3)
		await _settle(6)
		await _snap(row[1])
	_go_on()


func _p_pool() -> void:
	cafe.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * 9.2
	var f := Fixture.new()
	at = f.reef()
	base.load_state(f.rows)
	await get_tree().physics_frame
	cafe._mind_signs()
	var rec := _rec()
	rec.menu = [{"dish": "salt_sprat", "name": "", "price": 1}]
	rec.open = true
	rec.wait = 9999.0
	main.hud._root.visible = false
	var y := Pieces.level_y(-3)
	world.me.teleport(Vector3(19.6, y + 0.1, -60.2))
	var nb := world.neighbours
	var spot: Dictionary = {}
	for one: Dictionary in stock.fisher.spots.look(cafe.site(at.sign)):
		if one.kind == "pool" and one.face.z < -0.5:
			spot = one
	if spot.is_empty():
		spot = stock.fisher.spots.look(cafe.site(at.sign))[0]
	nb.homes[7001] = {"who": "brine", "mat": 0, "at": spot.at, "plan": NeighbourPose.still(spot.at, NeighbourPose.WAIT), "phase": "seat", "day": Clock.day(), "watered": [], "lights": [], "leaving": false, "parcel": "", "landing": spot.at, "layout": nb._layout, "welcome": ""}
	nb.publish(7001)
	rec.staff[7001] = {"who": "brine", "job": StockData.JOB, "tool": StockData.ROD, "xp": {}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}
	_seat(7001, spot, 20.0, 80.0, 1, StockData.ROD, ["sprat", "lampion"])
	_hold_still()
	await _settle(40)
	_look(spot.at + Vector3(3.0, 1.55, -1.2), spot.at + Vector3(0.0, 0.55, -0.5), 54.0, 0.6)
	await _settle(6)
	await _snap("pool")
	_go_on()


# ------------------------------------------------------------------ the market boat

func _p_boat() -> void:
	await _place_(0.10)
	main.hud._root.visible = false
	await _boat_in()
	var dock: Vector3 = stock.boat.dock
	var s := signf(dock.x)
	world.me.teleport(Vector3(-s * 0.6, 1.35, dock.z + 1.0))
	await _settle(40)
	_look(Vector3(-s * 1.0, 3.7, dock.z + 3.4), dock + Vector3(0, 1.35, 0.1), 56.0, 0.3)
	await _settle(6)
	await _snap("boat")
	_look(dock + Vector3(s * 5.0, 2.6, 3.6), dock + Vector3(0, 1.35, 0), 50.0, 0.3)
	await _settle(6)
	await _snap("boat_side")
	_go_on()


func _p_goods() -> void:
	await _place_(0.10)
	main.hud._root.visible = false
	await _boat_in()
	var dock: Vector3 = stock.boat.dock
	var s := signf(dock.x)
	await _settle(40)
	_look(Vector3(dock.x - s * 2.0, 2.75, dock.z - 0.1), dock + Vector3(-s * 0.45, 1.12, 0.0), 58.0, 0.3)
	await _settle(6)
	await _snap("goods")
	_go_on()


func _p_seller() -> void:
	await _place_(0.10)
	main.hud._root.visible = false
	await _boat_in()
	var dock: Vector3 = stock.boat.dock
	var s := signf(dock.x)
	world.me.teleport(Vector3(s * 0.9, 1.35, dock.z + 1.2))
	stock.market.boat["munch"] = ["tomato", Clock.now - 1.5]
	stock.market._publish()
	stock.view.seller_says(StockBasil.ONE_MORE)
	await _settle(30)
	_look(Vector3(dock.x - s * 1.7, 2.6, dock.z + 1.0), dock + Vector3(s * 0.3, 1.95, 0.0), 50.0, 0.4)
	await _settle(4)
	await _snap("seller")
	_go_on()


func _p_coming() -> void:
	await _place_(0.055)
	main.hud._root.visible = false
	stock.market.set_out(at.sign, stock.market._berth(cafe.site(at.sign)))
	Clock.now += 9.0
	await _settle(30)
	var where: Vector3 = NeighbourPose.read(stock.boat.plan).at
	var way: Vector3 = stock.boat.out
	var along: Vector3 = stock.boat.along
	_look(where - way * 5.6 + along * 3.0 + Vector3.UP * 2.0, where + Vector3.UP * 1.3, 52.0, 0.3)
	await _settle(4)
	await _snap("coming")
	_go_on()


## A table on an island's sand: the market boat ties up in the shallows, and somebody fishes with their feet nearly wet.
func _p_beach() -> void:
	await _place_(0.13)
	main.hud._root.visible = false
	cafe.reset()
	var near: Vector3 = world.isles.sites.values()[0].home + Vector3(6, 0, 5)
	var mid := near
	for ring in 90:
		var spot := near + Vector3(ring * 0.25, 0, 0).rotated(Vector3.UP, ring * 0.9)
		var y := world.terrain.height(spot.x, spot.z)
		var flat := y > 0.6
		for x: float in [-3.5, 0.0, 3.5]:
			for z: float in [-3.5, 0.0, 3.5]:
				flat = flat and absf(world.terrain.height(spot.x + x, spot.z + z) - y) < 0.6
		if flat:
			mid = spot
			break
	var down := func(x: float, z: float) -> Vector3: return Vector3(mid.x + x, world.terrain.height(mid.x + x, mid.z + z), mid.z + z)
	world.me.teleport(down.call(1.0, 3.4) + Vector3.UP * 0.1)
	await _settle(30)
	var f := Fixture.new()
	at = {"sign": f.prop("cafe_sign", down.call(-2.0, -1.6))}
	f.prop("table", down.call(0.2, 0.6))
	f.prop("stool", down.call(0.0, 1.62))
	f.prop("campfire", down.call(3.0, 0.2))
	base.load_state(f.rows)
	await _settle(6)
	cafe._mind_signs()
	var rec := _rec()
	rec.menu = [{"dish": "grilled_fish", "name": "", "price": 1}]
	rec.open = true
	rec.wait = 9999.0
	stock.market.day = 9999
	var spots := stock.fisher.spots.look(cafe.site(at.sign))
	print("  beach spots ", spots.map(func(r: Dictionary) -> String: return r.kind), " way ", stock.market._berth(cafe.site(at.sign)))
	if spots.is_empty() or stock.market._berth(cafe.site(at.sign)).is_empty():
		return
	await _boat_in()
	var spot: Dictionary = spots[0]
	var nb := world.neighbours
	nb.homes[7001] = {"who": "dune", "mat": 0, "at": spot.at, "plan": NeighbourPose.still(spot.at, NeighbourPose.WAIT), "phase": "seat", "day": Clock.day(), "watered": [], "lights": [], "leaving": false, "parcel": "", "landing": spot.at, "layout": nb._layout, "welcome": ""}
	nb.publish(7001)
	rec.staff[7001] = {"who": "dune", "job": StockData.JOB, "tool": StockData.ROD, "xp": {}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}
	_seat(7001, spot, 20.0, 80.0, 0, StockData.ROD, ["sprat"])
	_hold_still()
	await _settle(40)
	var side: Vector3 = (spot.face as Vector3).rotated(Vector3.UP, 1.1)
	_look(spot.at + side * 2.9 + Vector3.UP * 1.2, spot.at + Vector3.UP * 0.6, 52.0, 0.3)
	await _settle(6)
	await _snap("beach")
	var dock: Vector3 = stock.boat.dock
	_look(dock - (stock.boat.out as Vector3) * 5.4 + (stock.boat.along as Vector3) * 2.4 + Vector3.UP * 2.4, dock + Vector3.UP * 0.9, 54.0, 0.2)
	await _settle(6)
	await _snap("beach_boat")
	_go_on()


# ------------------------------------------------------------------ the board

func _p_board() -> void:
	await _place_(0.3)
	main.hud._root.visible = false
	await _with_board()
	_rec().wanted = [{"id": "catch:butterbelly", "n": 3, "by": "", "name": ""}, {"id": "crab", "n": 4, "by": "", "name": ""}, {"id": "lemon", "n": 2, "by": "", "name": ""}, {"id": "pumpkin", "n": 3, "by": "x", "name": "Moss"}]
	await _settle(24)
	_look(Vector3(7.1, 2.55, -35.1), Vector3(7.0, 2.35, -37.05), 50.0, 0.3)
	await _settle(6)
	await _snap("board")
	_look(Vector3(9.4, 3.0, -33.6), Vector3(6.0, 2.2, -37.0), 52.0, 0.3)
	await _settle(6)
	await _snap("board_porch")
	_rec().wanted = []
	await _settle(24)
	_look(Vector3(7.1, 2.55, -35.1), Vector3(7.0, 2.35, -37.05), 50.0, 0.3)
	await _settle(6)
	await _snap("board_empty")
	_go_on()


func _p_friend() -> void:
	await _place_(0.3)
	main.hud._root.visible = false
	await _with_board()
	_rec().wanted = [{"id": "catch:butterbelly", "n": 3, "by": "", "name": ""}, {"id": "crab", "n": 4, "by": "", "name": ""}, {"id": "lemon", "n": 2, "by": "", "name": ""}]
	# A friend with a crab in paw.
	var pal := Critter.new()
	var look := Wardrobe.of_animal("fox")
	look.wear = {"top": ["striped_shirt", 13], "bottom": ["shorts", 12]}
	pal.look = look
	pal.world_animation = true
	world.add_child(pal)
	pal.position = Vector3(8.0, 1.3, -36.05)
	pal.rotation.y = 0.75
	for p: Base.Piece in base.pieces.values():
		if p.kind == "cafe_lantern" and p.pos.distance_to(Vector3(7.4, 1.3, -35.2)) < 0.5:
			base._remove(p.id)
			break
	pal.scale = Vector3.ONE * 0.95
	pal.wave = Vector2(-0.95, 0.15)
	var crab := MeshInstance3D.new()
	crab.mesh = Items.mesh_of("crab")
	crab.material_override = Scenery.material()
	crab.scale = Vector3.ONE * 0.36
	crab.position = Vector3(-0.44, 0.84, -0.30)
	pal.add_child(crab)
	await _settle(30)
	_look(Vector3(5.6, 2.85, -34.2), Vector3(7.35, 2.1, -36.8), 52.0, 0.3)
	await _settle(6)
	await _snap("friend")
	pal.queue_free()
	_go_on()


## A busy morning: the boat at the pier, two at the end of it with their rods.
func _p_busy() -> void:
	await _hut(0.13, 9.0, false)
	stock.market.day = 9999
	_rec().menu = [{"dish": "honey_butterbelly", "name": "", "price": 1}, {"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "lemon_sprat", "name": "", "price": 1}]
	_rec().served = 40
	main.hud._root.visible = false
	await _boat_in()
	print("  boat at ", stock.boat.dock)
	var spots := stock.fisher.spots.look(cafe.site(at.sign))
	for n in 2:
		var who: String = ["nell", "stamp"][n]
		var spot: Dictionary = spots[n]
		var nb := world.neighbours
		nb.homes[7001 + n] = {"who": who, "mat": 0, "at": spot.at, "plan": NeighbourPose.still(spot.at, NeighbourPose.WAIT), "phase": "seat", "day": Clock.day(), "watered": [], "lights": [], "leaving": false, "parcel": "", "landing": spot.at, "layout": nb._layout, "welcome": ""}
		nb.publish(7001 + n)
		_rec().staff[7001 + n] = {"who": who, "job": StockData.JOB, "tool": StockData.ROD, "xp": {}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}
		_seat(7001 + n, spot, 20.0 + 26.0 * n, 80.0, 1, StockData.RODS[n], ["sprat", "lampion"])
	_company()
	_stand("pip", Vector3(-0.4, 1.3, stock.boat.dock.z + 0.4), Vector3(-1, 0, 0), "walking")
	await _settle(30)
	_hold_still()
	await _settle(20)
	var dock: Vector3 = stock.boat.dock
	var s := signf(dock.x)
	_look(dock + Vector3(s * 5.6, 4.2, 6.6), Vector3(s * 0.2, 1.0, dock.z - 6.0), 60.0, 0.0)
	await _settle(6)
	await _snap("busy")
	_look(Vector3(s * 7.4, 3.4, -65.5), Vector3(s * 0.6, 1.4, -56.0), 60.0, 0.0)
	await _settle(6)
	await _snap("busy_sea")
	_go_on()


# ------------------------------------------------------------------ the things alone

func _p_things() -> void:
	await _hut(0.3)
	_freeze()
	main.hud._root.visible = false
	var root := Node3D.new()
	root.position = Vector3(30, 40, -60)
	world.add_child(root)
	var x := 0.0
	for mesh: Mesh in [Pieces.sample(StockData.BOARD), Items.mesh_of(StockData.ROD), Items.mesh_of(StockData.LONG_ROD), Items.mesh_of(StockData.SPICE), StockLooks.bucket(), StockLooks.leaf(), StockLooks.lantern(), StockLooks.float_mesh()]:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = Scenery.material()
		m.position = Vector3(x, 0.0 if x < 0.5 else 0.8, 0)
		root.add_child(m)
		x += 1.25
	_look(root.position + Vector3(2.0, 1.6, 4.4), root.position + Vector3(2.0, 0.9, 0), 50.0, 0.0)
	await _settle()
	await _snap("things_a")
	_look(root.position + Vector3(6.6, 1.9, 3.4), root.position + Vector3(6.6, 0.85, 0), 52.0, 0.0)
	await _snap("things_b")
	root.queue_free()
	_go_on()


func _p_spice() -> void:
	await _hut(0.5)
	main.hud._root.visible = false
	var p: Base.Piece = base.pieces[at.pass_]
	p.data.hot = []
	_put_on_pass("crab_cakes", 3, 1, StockData.SPICE)
	_put_on_pass("honey_custard", 3, 1, StockData.SPICE)
	_put_on_pass("tide_skewers", 3, 1)
	base._tell(p)
	await _settle(20)
	_look(p.node.to_global(Vector3(-0.2, 1.75, 0.85)), p.node.to_global(Vector3(-0.2, 0.97, 0.0)), 46.0, 0.5)
	await _settle(6)
	await _snap("spice")
	_go_on()


# ------------------------------------------------------------------ as a player sees it

func _p_play_buy() -> void:
	await _place_(0.10)
	await _boat_in()
	Save.money = 86
	Save.touch()
	var b := stock.boat
	var to := StockLooks.good_at(b, 1)
	await _mine(Vector3(signf(b.dock.x) * 1.2, 1.35, to.z + 0.1), to)
	await _settle(10)
	await _snap("play_buy")


func _p_play_spice() -> void:
	await _place_(0.10)
	await _boat_in()
	Save.money = 86
	Save.touch()
	var b := stock.boat
	var to := StockLooks.good_at(b, 5)
	await _mine(Vector3(signf(b.dock.x) * 1.2, 1.35, to.z + 0.5), to)
	await _settle(10)
	await _snap("play_spice")


func _wanted_scene() -> void:
	await _place_(0.3)
	await _with_board()
	_rec().share = {"x": 90}
	_rec().wanted = [{"id": "catch:butterbelly", "n": 3, "by": "", "name": ""}, {"id": "crab", "n": 4, "by": "", "name": ""}, {"id": "lemon", "n": 2, "by": "", "name": ""}, {"id": "pumpkin", "n": 3, "by": "x", "name": "Moss"}]
	stock.board._left = 99.0
	await _settle(10)


func _p_play_board() -> void:
	await _wanted_scene()
	Save.pack.clear()
	Save.bag.clear()
	var p: Base.Piece = base.pieces[at.wanted]
	await _mine(p.pos + Vector3(0.1, 0.05, 1.5), p.node.to_global(StockLooks.NOTES[3]))
	await _snap("play_board")


func _p_play_bring() -> void:
	await _wanted_scene()
	Save.bag.clear()
	_dish_in_paw("crab")
	Save.give({"crab": 2})
	var p: Base.Piece = base.pieces[at.wanted]
	await _mine(p.pos + Vector3(0.1, 0.05, 1.5), p.node.to_global(StockLooks.NOTES[1]))
	await _snap("play_bring")


func _p_play_hire() -> void:
	await _place_(0.3)
	var nb := world.neighbours
	var mat: int = at.homes[0].mat
	nb.rooms.index()
	nb._arrive(mat, "pike", nb.rooms.inspect(base.pieces[mat], true))
	nb.homes[mat].phase = "seat"
	nb.homes[mat].plan = NeighbourPose.still(Vector3(-0.6, 1.3, -40.0), NeighbourPose.WAIT, 0, Vector3(0, 0, 1))
	nb.publish(mat)
	_dish_in_paw(StockData.ROD)
	await _settle(10)
	await _mine(Vector3(-0.4, 1.35, -37.9), Vector3(-0.6, 2.05, -40.0))
	await _snap("play_hire")


func _p_play_look() -> void:
	await _place_(0.2)
	var home := _fisher(0, "fig", 0, 80.0 + StockFisher.PULL + 0.6, 80.0, 1, StockData.ROD, ["sprat", "lampion"])
	var spot: Vector3 = cafe.staff.crew[home].spot.at
	await _settle(12)
	_hold_still()
	world.me.hold("rod")
	await _mine(Vector3(1.0, 1.35, -58.9), spot + Vector3.UP * 0.85)
	await _settle(12)
	await _snap("play_look")
	_go_on()


func _p_play_sign() -> void:
	await _place_(0.3)
	var p: Base.Piece = base.pieces[at.sign]
	world.me.hold("rod")
	await _mine(p.pos + Vector3(0.2, 0.05, 1.9), p.node.to_global(CafeLooks.SIGN_FACE))
	await _snap("play_sign")


func _p_ideas() -> void:
	await _place_(0.4)
	Net.set_rule("free_ideas", false)
	Ideas.grant("cafe")
	Save.money = 400
	main.hud.panels._ideas_tab = "Ideas"
	main.hud.panels.open_idea("cafe_help")
	await _settle(20)
	await _snap("ideas")
	main.hud.panels.close()
	Net.set_rule("free_ideas", true)


func _p_log() -> void:
	await _place_(0.4)
	_rec().wanted = [{"id": "catch:sprat", "n": 3, "by": "", "name": ""}]
	stock.board._left = 999.0
	Save.log_book["0"] = {"count": 12, "best": 0.4}
	Save.log_book["1"] = {"count": 3, "best": 1.9}
	main.hud.panels.open("log", 0)
	await _settle(20)
	await _snap("log")
	main.hud.panels.close()
