class_name StockMarket
extends RefCounted
## Basil and the market boat, on the host. Most mornings it rows over at dawn to a place that is
## open, ties up where guests do, rings a small bell and stays until noon. What lies on the boat is
## for sale: things today's menu lacks first, always lemons, something of the season, and a jar of spice
## nobody else has. One stock for everybody. The dearest fish aren't hers to sell.
##
##   boat   {day, place, phase, plan, dock, along, goods, munch}      phase: in, moored, out
##   goods  [{id, item, n, price}]            item: what goes in the pack. Fish come cleaned

const LOOK := 1.0
const OWN_REACH := 40.0            # its own place at the pier is for restaurants no further than this

var stock: CafeStock
var boat := {}
var day := 0                       # the last morning the boat came, or could have
var times := 0                     # how often it has been in this world
var _hellos := 0
var _left := 0.0
var _rng := RandomNumberGenerator.new()


func reset() -> void:
	boat = {}
	day = 0
	times = 0
	_left = 0.0
	_rng.randomize()


## Does the boat lie at this bit of water, or is it about to?
func lies_at(at: Vector3, gap: float) -> bool:
	if boat.is_empty() or boat.phase == "out":
		return false
	return StockSpots._flat(at, boat.dock) < gap or StockSpots._flat(at, boat.dock + boat.along * 1.5) < gap or StockSpots._flat(at, boat.dock - boat.along * 1.5) < gap


func save_state() -> Dictionary:
	return {"day": day, "times": times, "boat": boat if not boat.is_empty() and boat.phase != "out" else {}}


func load_state(data: Dictionary) -> void:
	day = int(data.get("day", 0))
	times = int(data.get("times", 0))
	boat = data.get("boat", {})
	if not boat.is_empty():
		boat.phase = "moored"
		boat["since"] = Clock.now
		boat.goods = boat.goods.filter(func(row: Dictionary) -> bool: return Items.LIST.has(row.item))


# ------------------------------------------------------------------ the morning

func tick(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = LOOK
	if boat.is_empty():
		if not _for_crates():
			_morning()
		return
	var done := NeighbourPose.finished(boat.plan)
	match String(boat.phase):
		"in":
			if done:
				boat.phase = "moored"
				boat["since"] = Clock.now
				_publish()
				stock._bell.rpc()
		"moored":
			if Clock.now > float(boat.since) + 2.5 and stock.cafe.world.trade.orders.take_along():
				boat["crates"] = Clock.now + Orders.LOADS * maxi(0, stock.cafe.world.trade.orders.list.filter(func(r: Dictionary) -> bool: return r.state == "aboard" and float(r.at) > Clock.now).size())
				boat["heavy"] = Clock.now + 0.9
			if boat.has("heavy") and Clock.now > float(boat.heavy):
				boat.erase("heavy")
				stock._seller_says.rpc(StockBasil.CRATE)
			if boat.has("fetches") and _floats():
				if boat.has("crates") and Clock.now > float(boat.crates) + 9.0 and Clock.part() > StockData.NOON or Clock.now > float(boat.since) + 60.0:
					_row_home()
				return
			var rec: Dictionary = stock.cafe.places.get(boat.place, {})
			if Clock.day() != int(boat.day) or Clock.part() > StockData.NOON or rec.is_empty() and int(boat.place) != 0 or not _floats():
				_row_home()
			elif boat.goods.any(func(row: Dictionary) -> bool: return int(row.n) > 0) and Clock.now > float(boat.get("munched", boat.since)) + 70.0:
				_munch()
		"out":
			if done:
				boat = {}
				_publish()


## A morning like this one, for this place? Somebody has to have eaten there first.
func comes_to(rec: Dictionary) -> bool:
	return rec.open and int(rec.served) >= StockData.AFTER and not rec.menu.is_empty()


func _morning() -> void:
	if day == Clock.day() or Clock.part() < StockData.COMES or Clock.part() > StockData.NOON - 0.10:
		return
	var able: Array = []
	for id: int in stock.cafe.places:
		if comes_to(stock.cafe.places[id]) and not stock.aboard(id) and stock.cafe.guests._minded(id, stock.cafe.site(id)):
			able.append(id)
	if able.is_empty():
		_to_the_pier()
		return
	day = Clock.day()
	if (day * 7 + 3) % StockData.DAY_OFF == 0 and times > 0:
		return                                 # some mornings there's no market
	able.sort()
	var id: int = able[day % able.size()]
	var s := stock.cafe.site(id)
	var way := _own_berth() if s.sign_piece.pos.distance_to(Bay.MARKET.dock) < OWN_REACH else {}
	if way.is_empty():
		way = _berth(s)
	if way.is_empty():
		return
	set_out(id, way)


## A full crate of somebody's company stands on the pier (src/trade): Basil comes for it, whatever time of
## day it is, to the place the crates stand by.
func _for_crates() -> bool:
	var world := stock.cafe.world
	if Clock.is_night() or world.trade.orders.waiting().is_empty() or not world.bay.somebody_near():
		return false
	var way := {"kind": "pier", "dock": Bay.MARKET.dock, "land": Bay.MARKET.land, "out": Vector3.RIGHT}
	way["sea"] = stock.cafe.ways._from_sea(way.dock, way.out, 1.0)
	if not way.sea.is_finite():
		return false
	set_out(0, way)
	boat["fetches"] = true
	_publish()
	return true


## No restaurant for it, but a place of its own at the pier: then it comes for whoever is there.
func _to_the_pier() -> void:
	var world := stock.cafe.world
	if stock.cafe.places.values().any(comes_to) or world.base.pieces.is_empty() or not world.bay.somebody_near():
		return
	var way := _own_berth()
	if way.is_empty():
		return
	day = Clock.day()
	if (day * 7 + 3) % StockData.DAY_OFF != 0 or times == 0:
		set_out(0, way)


func set_out(id: int, way: Dictionary) -> void:
	times += 1
	var out: Vector3 = ((way.sea as Vector3) - way.dock).slide(Vector3.UP).normalized()
	if way.has("out"):
		out = way.out
	var dock: Vector3 = way.dock + out * float(way.get("room", 0.45))
	boat = {"day": Clock.day(), "place": id, "phase": "in", "dock": dock, "out": out, "along": out.rotated(Vector3.UP, PI * 0.5), "sea": way.sea,
		"goods": goods(id), "plan": _row(way.sea, dock), "kind": way.kind}
	_publish()


func _row(from: Vector3, to: Vector3) -> Dictionary:
	return NeighbourPose.make({"points": PackedVector3Array([from, to]), "doors": {}}, NeighbourPose.BOAT, 0, Vector3.FORWARD, StockData.ROW)


## Its own place at the pier, once the bay has come that far: src/bay/bay.gd.
func _own_berth() -> Dictionary:
	var out := stock.cafe.world.bay.market_berth()
	if out.is_empty() or not stock.cafe.guests._berth_free(out.dock, true):
		return {}
	out["sea"] = stock.cafe.ways._from_sea(out.dock, out.out, 1.0)
	return out if out.sea.is_finite() and _room(out, true) else {}


## Where guests tie up, with room for a bigger boat: along the pier when they come over it, else one
## of their own ways in. The side of the planks says which way it lies.
func _berth(s: CafeSite) -> Dictionary:
	if s == null or s.places.is_empty():
		return {}
	var ways: Array = stock.cafe.ways.of(s, stock.cafe.world.base.pieces.get(s.places[0].seat), s.layout).filter(func(w: Dictionary) -> bool: return w.kind != "foot")
	var able: Array = ways.filter(func(w: Dictionary) -> bool: return w.kind != "pier")
	if able.size() < ways.size():
		for i in 22:
			for side: float in [1.0, -1.0]:
				var land := Vector3(0, Scenery.DECK, Scenery.PIER_START - 3.4 - i * 1.3)
				able.append({"kind": "pier", "dock": land + Vector3(side * 2.36, -1.02, 0), "land": land})
	var home := s.sign_piece.pos
	able.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.dock.distance_to(home) + 12.0 * float(a.kind == "swim") < b.dock.distance_to(home) + 12.0 * float(b.kind == "swim"))
	for way: Dictionary in able:
		if not stock.cafe.guests._berth_free(way.dock):
			continue
		var out := way.duplicate()
		if way.kind in ["pier", "deck"]:
			var off: Vector3 = (way.dock - way.land).slide(Vector3.UP)
			out["out"] = Vector3(signf(off.x), 0, 0) if absf(off.x) > absf(off.z) else Vector3(0, 0, signf(off.z))
		if not out.has("sea"):
			out["sea"] = stock.cafe.ways._from_sea(way.dock, out.out, 1.0)
		if out.sea.is_finite() and _room(out):
			if way.kind == "swim":
				out["room"] = 1.2
			return out
	return {}


## Open water along the whole boat.
func _room(way: Dictionary, own := false) -> bool:
	var out: Vector3 = way.get("out", ((way.sea as Vector3) - way.dock).slide(Vector3.UP).normalized())
	for ladder: Array in Scenery.LADDERS:
		if Vector2(way.dock.x, way.dock.z).distance_to(ladder[0]) < 2.9:
			return false                       # nobody should have to climb out of the sea into the lemons
	var along := out.rotated(Vector3.UP, PI * 0.5)
	for shift: float in [-2.2, 2.2]:
		var at: Vector3 = way.dock + along * shift + out * 0.6
		var c := NeighbourRoom.cell_at(Vector3(at.x, 0.8, at.z))
		if stock.cafe.world.terrain.height(at.x, at.z) > -0.5 or stock.cafe.world.base.slots.has(Base.key(c, 0)) or stock.cafe.world.base.slots.has(Base.key(c, 1)) or not stock.cafe.guests._berth_free(at, own):
			return false
	return true


## Somebody built where the boat lies: time to go.
func _floats() -> bool:
	var at: Vector3 = boat.dock
	var c := NeighbourRoom.cell_at(Vector3(at.x, 0.8, at.z))
	return not stock.cafe.world.base.slots.has(Base.key(c, 0)) and not stock.cafe.world.base.slots.has(Base.key(c, 1))


func _row_home() -> void:
	stock._seller_says.rpc(StockBasil.NOON)
	boat.phase = "out"
	boat.plan = _row(boat.dock, boat.sea)
	_publish()


## Basil eats from the crates now and then. Never the last one.
func _munch() -> void:
	boat["munched"] = Clock.now
	var able: Array = range(boat.goods.size()).filter(func(i: int) -> bool: return int(boat.goods[i].n) > 1 and boat.goods[i].id != StockData.SPICE and not String(boat.goods[i].id).begins_with("catch:") and Items.LIST[boat.goods[i].item].get("food", 0) > 0)
	if able.is_empty():
		return
	var i: int = able[_rng.randi() % able.size()]
	boat.goods[i].n = int(boat.goods[i].n) - 1
	boat["munch"] = [boat.goods[i].item, Clock.now]
	_publish()


func _publish() -> void:
	stock._boat.rpc(public())


func public() -> Dictionary:
	var out := {}
	for key: String in ["day", "place", "phase", "plan", "dock", "out", "along", "goods", "munch", "kind", "fetches"]:
		if boat.has(key):
			out[key] = boat[key]
	return out


# ------------------------------------------------------------------ what's on it

static func sells(id: String) -> bool:
	if id == Baking.ANY_FISH or not StockBoard.pinnable(id) or Cookbook.FUEL.has(id):
		return false
	if id.begins_with("catch:"):
		var n := Cookbook.fish_index(id)
		if n < 0:
			return false
		var f := FishDB.get_species(n)
		if f.has("isle") or f.has("zone") or f.get("festival", false) or f.get("glow", false) or f.get("cave", false):
			return false
	return CafeMenu.value_of(id) <= StockData.MARKET_TOP


static func item_of(id: String) -> String:
	return Cookbook.chopped(id) if id.begins_with("catch:") else id


## Six kinds: up to four the menu lacks, lemons whatever happens, the season's own, and the spice.
func goods(place: int) -> Array:
	var rec: Dictionary = stock.cafe.places.get(place, {"menu": []})
	var s := stock.cafe.site(place) if place != 0 else null
	var have := StockNeeds.stock(s) if s != null else {}
	var lacks: Array = StockNeeds.short(rec.menu, have).map(func(row: Dictionary) -> String: return row.id).filter(sells)
	var ids: Array = lacks.slice(0, 4)
	if not "lemon" in ids:
		ids = lacks.slice(0, 3) + ["lemon"]
	var season: Array = []
	for crop: String in FieldCrops.LOVES:
		if int(FieldCrops.LOVES[crop]) == Seasons.now() and sells(crop) and not crop in ids:
			season.append(crop)
	for id: String in Seasons.FISH[Seasons.now()]:
		if sells("catch:" + id) and not "catch:" + id in ids:
			season.append("catch:" + id)
	_mix(season)
	ids.append_array(season.slice(0, 2 if ids.size() <= 3 else 1))
	# The rest is what any kitchen can use.
	var plain: Array = ["egg", "sea_salt", "tomato", "carrot", "potato", "shrimp", "mussel", "crab", "catch:sprat", "catch:butterbelly", "apple"]
	_mix(plain)
	for id: String in plain:
		if ids.size() < StockData.GOODS - 1 and not id in ids and sells(id):
			ids.append(id)
	ids.append(StockData.SPICE)
	var out: Array = []
	for id: String in ids:
		out.append({"id": id, "item": item_of(id), "n": 3 if id == StockData.SPICE else _rng.randi_range(3, 5), "price": StockData.market_price(id)})
	return out


func _mix(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var was: Variant = list[i]
		list[i] = list[j]
		list[j] = was


## One thing off the boat, through the kitchen's receipt: the coins leave the purse in the same
## moment the thing goes in the pack, so neither can get lost on the way.
func buy(item: String, spot: int, reply: Dictionary) -> String:
	if boat.is_empty() or boat.phase != "moored":
		return "The market boat has left"
	if spot < 0 or spot >= boat.goods.size() or boat.goods[spot].item != item:
		return "Look again"
	var row: Dictionary = boat.goods[spot]
	if int(row.n) <= 0:
		return "Sold out"
	row.n = int(row.n) - 1
	reply.give = item
	reply.cost = int(row.price)
	reply.board = "Bought %s for $%d" % [StockData.count_words(row.id, 1) if row.id != StockData.SPICE else "a jar of sunset spice", row.price]
	if int(row.n) == 0:
		stock._seller_says.rpc(StockBasil.LAST)
	elif _rng.randf() < 0.35 and boat.goods.any(func(g: Dictionary) -> bool: return g.id == "lemon" and int(g.n) > 0):
		stock._seller_says.rpc(StockBasil.ONE_MORE)
	_publish()
	return ""


func hello() -> String:
	_hellos += 1
	if _hellos % 4 == 2 and stock.cafe.world.weather.is_raining():
		return StockBasil.RAIN
	if _hellos % 4 == 0:
		# One look over your shoulder into the kitchen.
		var s := stock.cafe.site(boat.place) if stock.cafe.places.has(boat.place) else null
		for row: Dictionary in StockNeeds.short(stock.cafe.places[boat.place].menu, StockNeeds.stock(s)) if s != null else []:
			if int(row.have) == 0:
				return StockBasil.OUT_OF % StockData.name_of(row.id)
	return StockBasil.HELLO[_hellos % StockBasil.HELLO.size()]
