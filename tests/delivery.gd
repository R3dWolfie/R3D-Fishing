extends Bot
## The delivery boat: fetched in the morning, paid towards evening, and nothing lost or paid twice.
## Alone, part by part, then a host and a guest who takes the money: tools/test.sh delivery [--solo|--coop]

const Fixture := preload("res://tests/neighbour_fixture.gd")

var _role := "solo"
var _sync := ""
var _part := ""
var d: Delivery
var crate := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
		if arg.begins_with("--part="):
			_part = arg.trim_prefix("--part=")
	Engine.max_fps = 0 if _role == "solo" else 90
	await start()
	d = world.delivery
	Settings.now.pause = 0
	world.lurker.set_physics_process(false)
	if _role == "guest":
		await _guest()
	else:
		await _host()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _write(what: String, words: String) -> void:
	var f := FileAccess.open(_sync.path_join(what), FileAccess.WRITE)
	f.store_string(words)


func _read(what: String, seconds := 60.0) -> String:
	await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)
	await wait(0.1)
	return FileAccess.get_file_as_string(_sync.path_join(what))


func _p() -> Base.Piece:
	return world.base.pieces.get(crate)



## A deck beside the pier with the crate on it.
func _deck(items := {}, part := 1.03) -> void:
	d.reset()
	var f := Fixture.new()
	for z in range(-14, -10):
		for x in [1, 2, 3]:
			f.put("floor", Vector3i(x, 0, z))
	crate = f.prop(DeliveryData.CRATE, Vector3(6.4, 1.3, -36.0), 0.0, {"items": items})
	Clock.now = Clock.DAY * part
	world.base.load_state(f.rows)
	world.neighbours.rooms.index()
	world.neighbours.layout_changed()
	me().teleport(Vector3(6.4, 1.5, -34.4))
	await wait(0.4)


func _host() -> void:
	Save.world_rules[0] = {"rain": 0, "free_building": true, "hunger": 0.0, "thirst": 0.0}
	if _role == "solo":
		Net.play_solo()
	else:
		Net.profile_folder = _sync.path_join("packs")
		DirAccess.make_dir_recursive_absolute(Net.profile_folder)
		var port := coop_port(18996)
		check(Net.host({"port": port, "keep_packs": "server"}).is_empty(), "host opened")
		_write("port", str(port))
		await _with_guest()
		return
	if _part in ["", "prices"]:
		_prices()
	if _part in ["", "day"]:
		await _day()
	if _part in ["", "kept"]:
		await _kept()
	if _part in ["", "places"]:
		await _places()


# ------------------------------------------------------------------ what it pays

func _prices() -> void:
	var takes := Items.LIST.keys().filter(func(id: String) -> bool: return DeliveryData.takes(id))
	print("NOTE  %s" % [takes.map(func(id: String) -> String: return "%s %d" % [id, DeliveryData.price(id)])])
	check(takes.size() > 40, "it takes %d kinds of things" % takes.size())
	# What anything can be bought for.
	var buy := {}
	for id: String in Items.SEED_PRICES:
		buy[id] = float(Items.SEED_PRICES[id])
	for id: String in Cookbook.FOODS.keys():
		if StockMarket.sells(id):
			var item := StockMarket.item_of(id)
			buy[item] = minf(buy.get(item, INF), StockData.market_price(id))
	var odd := []
	for id: String in buy:
		if DeliveryData.price(id) >= buy[id]:
			odd.append(id)
	check(odd.is_empty() and buy.size() > 20, "nothing from the shop or the market boat brings what it cost: %d looked at %s" % [buy.size(), odd])
	# And nothing made from bought things, however many steps.
	for pass_ in 4:
		for r: Dictionary in Items.RECIPES:
			var sum := 0.0
			for id: String in r.cost:
				sum += float(buy.get(id, INF)) * int(r.cost[id])
			if sum > 0.0 and sum < INF:
				var each := sum / int(r.get("count", 1))
				if each < float(buy.get(r.gives, INF)):
					buy[r.gives] = each
	odd = buy.keys().filter(func(id: String) -> bool: return DeliveryData.price(id) > 0 and DeliveryData.price(id) >= buy[id])
	check(odd.is_empty(), "nor does anything made from them, %d in all %s" % [buy.size(), odd])
	odd = takes.filter(func(id: String) -> bool: return FarmStand.sellable(id) and DeliveryData.price(id) >= FarmStand.price_of(id))
	check(odd.is_empty(), "always less than a farm stand %s" % [odd])
	# Made from other things it takes: a little for the work at most.
	for r: Dictionary in Items.RECIPES:
		if DeliveryData.takes(r.gives) and not r.cost.is_empty():
			var sum := 0
			for id: String in r.cost:
				sum += DeliveryData.price(id) * int(r.cost[id])
			if DeliveryData.price(r.gives) * int(r.get("count", 1)) > sum + 2:
				odd.append(r.gives)
	check(odd.is_empty(), "making things for it is no trick %s" % [odd])
	for id: String in ["grilled_fish", "chopped_carrot", "chopped_" + str(FishDB.get_species(0).id), "helper_rod", "cafe_tray", "sea_chart_1", "gift_box", "pot", "seed_carrot", "wish_pearl", "weed", "air_bottle"]:
		check(not DeliveryData.takes(id), "no %s" % id)
	for id: String in Items.LIST:
		var info: Dictionary = Items.LIST[id]
		if DeliveryData.takes(id) and (info.has("dish") or info.has("goods") or info.has("place") or info.has("ingredient") or info.has("charm") or PieceItems.is_one(id) or id.begins_with("fish") or id.begins_with("chopped")):
			odd.append(id)
	check(odd.is_empty(), "no plates, no cleaned fish, no furniture %s" % [odd])
	var big := DeliveryData.cargo({"circuit": 400, "wood": 400})
	check(int(big.sum) <= DeliveryData.CAP and int(big.sum) > DeliveryData.CAP - 12, "a trip brings $%d at most" % big.sum)
	big = DeliveryData.cargo({"wood": 4000})
	check(int(big.n) == DeliveryData.MOST and int(big.sum) == DeliveryData.MOST, "and takes %d things" % big.n)


# ------------------------------------------------------------------ a day

func _day() -> void:
	await _deck()
	check(DeliveryData.words(_p()).begins_with("Empty"), "it says when the boat comes: %s" % DeliveryData.words(_p()))
	Save.pack = {"wood": 40, "tomato": 10, "grilled_fish": 2, "copper_ore": 20}
	main.hud.panels.open("chest", crate)
	await wait(0.2)
	main.hud.panels._pw.put({"wood": 40})
	main.hud.panels._pw.put({"grilled_fish": 2, "tomato": 10})
	main.hud.panels._pw.put({"copper_ore": 20})
	await wait(0.4)
	check(_p().data.items == {"wood": 40, "tomato": 10, "copper_ore": 20} and Save.count("grilled_fish") == 2, "all but the fish goes in: %s" % [_p().data.items])
	check(Save.count("wood") == 0, "out of the pack")
	world.base.ask(crate, "put", {"paid": {"grilled_fish": 2}})
	await wait(0.3)
	check(not _p().data.items.has("grilled_fish") and Save.count("grilled_fish") == 4, "sent anyway it comes back")
	var words := DeliveryData.words(_p())
	check(words == "Today the boat takes 70 things for $130", words)
	main.hud.panels.close()
	check(world.base.stock_near(_p().pos).is_empty(), "building and kitchens leave it alone")
	check(world.base.why_not(DeliveryData.CRATE, Vector3i.ZERO, 0, Vector3(9.4, 1.3, -34.0)).begins_with("You have one"), "one boat, one crate")
	Clock.now = Clock.DAY * 1.06
	check(await until(func() -> bool: return not d.boat.is_empty(), 20.0), "a boat in the morning")
	check(d.boat.dock.distance_to(_p().pos) < 14.0, "to the water by the crate, %.1f m" % d.boat.dock.distance_to(_p().pos))
	check(await until(func() -> bool: return d.boat.get("phase", "") == "moored", 40.0), "it ties up")
	check(not world.cafe.guests._berth_free(d.boat.dock), "nobody else ties up there")
	check(d.view._boat != null, "and it's there to see")
	check(await until(func() -> bool: return _p().data.has("trip"), 10.0), "takes the things")
	check(_p().data.items.is_empty() and int(_p().data.trip.sum) == 130, "all of them, for $%d" % _p().data.trip.sum)
	check(world.base.why_keep(crate) == "The boat is still out with your things", "the crate has to stay: %s" % world.base.why_keep(crate))
	check(await until(func() -> bool: return d.boat.is_empty(), 60.0), "and rows off")
	_p().data.items = {"wood": 5}
	await wait(6.0)
	check(d.boat.is_empty() and DeliveryData.words(_p()).begins_with("The boat is out"), "once a day: %s" % DeliveryData.words(_p()))
	Clock.now = Clock.DAY * 1.53
	check(await until(func() -> bool: return d.boat.get("phase", "") == "moored", 60.0), "back towards evening")
	check(await until(func() -> bool: return DeliveryData.till(_p()) == 130, 10.0), "with the money")
	check(not _p().data.has("trip") and world.base.why_keep(crate) == "Empty it first", "the trip is over")
	check(await until(func() -> bool: return d.boat.is_empty(), 60.0), "and home")
	var had := Save.money
	face(_p().pos + Vector3.UP * 0.5)
	await wait(0.3)
	check(me().hands.prompt.begins_with("E  Take $130"), "the crate offers it: %s" % me().hands.prompt.replace("\n", " / "))
	d.take()
	d.take()
	await wait(0.3)
	check(Save.money == had + 130 and DeliveryData.till(_p()) == 0, "taken once, not twice")
	world.cafe.pay_out(1)
	await wait(0.2)
	check(Save.money == had + 130, "nor when it's sent again")
	_p().data.items = {}
	check(world.base.why_keep(crate).is_empty(), "now it can be taken down")
	d.boat = {}
	world.base._request_remove(crate)
	await wait(0.3)
	check(_p() == null and world.base.why_not(DeliveryData.CRATE, Vector3i.ZERO, 0, Vector3(9.4, 1.3, -34.0)).is_empty(), "and put up again")


# ------------------------------------------------------------------ closing the game

func _kept() -> void:
	await _deck({"copper": 30}, 1.06)
	check(await until(func() -> bool: return _p().data.has("trip"), 80.0), "out with 30 copper")
	# Closed while it's out, opened again on the same day.
	var rows := world.base.save_state().duplicate(true)
	d.reset()
	world.base.load_state(rows)
	world.neighbours.layout_changed()
	await wait(1.0)
	check(_p().data.has("trip") and int(_p().data.trip.sum) == 210 and _p().data.items.is_empty(), "still out after loading")
	await wait(8.0)
	check(d.boat.is_empty() and DeliveryData.till(_p()) == 0, "and not back early")
	Clock.now = Clock.DAY * 1.53
	check(await until(func() -> bool: return d.boat.get("phase", "") == "in", 20.0), "it comes in the evening")
	# Closed just before it's paid.
	rows = world.base.save_state().duplicate(true)
	d.reset()
	world.base.load_state(rows)
	world.neighbours.layout_changed()
	check(await until(func() -> bool: return DeliveryData.till(_p()) == 210, 90.0), "paid once after loading in the middle of it")
	await until(func() -> bool: return d.boat.is_empty(), 60.0)
	await wait(10.0)
	check(DeliveryData.till(_p()) == 210 and not _p().data.has("trip"), "and only once")
	# The night went by.
	_p().data.erase("till")
	_p().data["trip"] = {"day": Clock.day(), "n": 5, "sum": 35}
	Clock.now = Clock.DAY * 2.01
	await wait(2.0)
	check(DeliveryData.till(_p()) == 35 and d.boat.is_empty(), "after a night the money is just there")
	# Built over where it lies.
	_p().data.erase("till")
	_p().data["trip"] = {"day": Clock.day(), "n": 5, "sum": 35}
	d._looked.clear()
	Clock.now = Clock.DAY * 2.66
	await wait(2.0)
	check(DeliveryData.till(_p()) + int(_p().data.get("trip", {}).get("sum", 0)) == 35, "late in the day nothing is lost either")
	# A crate that goes while the boat is on its way.
	await _deck({"wood": 10}, 1.06)
	await until(func() -> bool: return d.boat.get("phase", "") == "in", 30.0)
	world.base._remove.rpc(crate)
	check(await until(func() -> bool: return d.boat.is_empty(), 90.0), "no crate any more: it turns round and goes")


# ------------------------------------------------------------------ where it can come

func _places() -> void:
	# Up in the middle of the island, far from any water.
	var f := Fixture.new()
	var high := Vector3.ZERO
	for x in range(-60, 61, 4):
		for z in range(-10, 70, 4):
			var worst := INF
			for i in 12:
				for r: float in [14.0, 28.0]:
					var at := Vector3(x, 0, z) + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * i / 12.0)
					worst = minf(worst, world.terrain.height(at.x, at.z))
			if worst > high.y:
				high = Vector3(x, worst, z)
	print("NOTE  inland at %s" % high)
	if high.y > 0.3:
		high.y = world.terrain.height(high.x, high.z)
		d.reset()
		crate = f.prop(DeliveryData.CRATE, high, 0.0, {"items": {"wood": 10}})
		Clock.now = Clock.DAY * 1.1
		world.base.load_state(f.rows)
		world.neighbours.layout_changed()
		check(await until(func() -> bool: return _p().data.get("no_way", false), 20.0), "inland: %s" % DeliveryData.words(_p()))
		await wait(4.0)
		check(d.boat.is_empty() and int(_p().data.items.wood) == 10, "and nothing is taken")
	# On the beach, with nothing built.
	var beach := Neighbours.BEACH
	beach.y = world.terrain.height(beach.x, beach.z)
	d.reset()
	f = Fixture.new()
	crate = f.prop(DeliveryData.CRATE, beach, 0.0, {"items": {"wood": 10}})
	Clock.now = Clock.DAY * 1.1
	world.base.load_state(f.rows)
	world.neighbours.layout_changed()
	check(await until(func() -> bool: return _p().data.has("trip"), 80.0), "from the sand: %s" % DeliveryData.words(_p()))
	# A home on the sea floor.
	d.reset()
	var g := preload("res://tests/cafe_fixture.gd").new()
	g.reef()
	crate = g.prop(DeliveryData.CRATE, Vector3(16.6, Pieces.level_y(-3), -63.2), 0.0, {"items": {"crystal": 10}})
	Clock.now = Clock.DAY * 1.1
	world.base.load_state(g.rows)
	world.neighbours.rooms.index()
	world.neighbours.layout_changed()
	check(await until(func() -> bool: return _p().data.has("trip"), 80.0), "from under the sea: %s" % DeliveryData.words(_p()))


# ------------------------------------------------------------------ two of us

func _with_guest() -> void:
	show_home()
	await _deck({"wood": 30}, 1.0)
	_write("crate", str(crate))
	check(await until(func() -> bool: return int(_p().data.items.get("sand", 0)) == 12, 60.0), "the guest put sand in")
	Clock.now = Clock.DAY * 1.06
	check(await until(func() -> bool: return _p().data.has("trip"), 90.0), "the boat took it")
	await until(func() -> bool: return d.boat.is_empty(), 60.0)
	Clock.now = Clock.DAY * 1.53
	check(await until(func() -> bool: return DeliveryData.till(_p()) == 42, 90.0), "and brought $42")
	_write("paid", "1")
	await _read("done", 60.0)
	check(DeliveryData.till(_p()) == 0, "the guest has it")


func _guest() -> void:
	var port := await _read("port")
	Net.join("127.0.0.1:%s" % port)
	await until(func() -> bool: return Net.active and world.me != null, 30.0)
	crate = (await _read("crate")).to_int()
	await until(func() -> bool: return world.base.pieces.has(crate), 20.0)
	me().teleport(Vector3(6.4, 1.5, -34.4))
	await wait(1.0)
	Save.pack = {"sand": 12, "grilled_fish": 1}
	Save.money = 10
	world.base.ask(crate, "put", {"paid": {"grilled_fish": 1}})
	Save.take({"grilled_fish": 1})
	check(await until(func() -> bool: return Save.count("grilled_fish") == 1, 10.0), "a guest's plate comes back")
	Save.take({"sand": 12})
	world.base.ask(crate, "put", {"paid": {"sand": 12}})
	check(await until(func() -> bool: return not d.boat.is_empty(), 90.0), "a guest sees the boat")
	check(await until(func() -> bool: return d.boat.get("full", false), 60.0) and d.view._boat != null, "and what's on it")
	await _read("paid", 120.0)
	check(await until(func() -> bool: return DeliveryData.till(_p()) == 42, 10.0), "and the money in the tin")
	me().teleport(Vector3(6.4, 1.5, -34.4))
	await wait(0.6)
	d.take()
	d.take()
	check(await until(func() -> bool: return Save.money == 52, 10.0), "takes it: $%d" % Save.money)
	await wait(1.0)
	check(Save.money == 52 and DeliveryData.till(_p()) == 0, "once")
	_write("done", "1")
	await wait(0.5)
