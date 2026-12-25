class_name OwnGarden
extends Node
## What the world knows about the plants people grew themselves. In the first light every bed with
## two ripe neighbours and a free loose place gets one new seedling (night). The first ripe one has
## a sign beside it: whoever names it is in the plant book, and from then on it's a seed like any
## other. The host keeps the book, sixty kinds at most.

signal changed

const MOST := 60
const REACH := 6.0
const ASK_GAP := 0.25
const SUNRISE := 8                   # garden turns in a day: the new one comes up with the first of them
const TOUCH := {0: [1, 3], 1: [0, 2, 4], 2: [1, 5], 3: [0, 4], 4: [1, 3, 5], 5: [2, 4]}

var base: Base
var abroad := OwnAbroad.new()        # the islanders' own beds, where your seeds end up
var page := ""                       # what this player looks at in the plant book
var _next := 1
var _asked := {}


func _ready() -> void:
	abroad.name = "Abroad"
	abroad.garden = self
	add_child(abroad)


func reset() -> void:
	var old := OwnPlants.known.keys()
	OwnPlants.known.clear()
	for id: String in old:
		OwnPlants.rename(id)
	_next = 1
	_asked.clear()
	page = ""
	abroad.reset()


## The newest first.
static func kinds() -> Array:
	var out := OwnPlants.known.keys()
	out.sort_custom(func(a: String, b: String) -> bool: return int(OwnPlants.known[a].n) > int(OwnPlants.known[b].n))
	return out


## Nobody has named it yet, and there's a page left for it.
static func wants_name(crop: Variant) -> bool:
	return OwnPlants.is_own(crop) and not OwnPlants.known.has(crop) and OwnPlants.known.size() < MOST


static func ripe(plot: Dictionary) -> bool:
	return float(plot.get("grown", 0.0)) >= 1.0 and not plot.has("giant")


# ------------------------------------------------------------------ in the night

## Host, once every sunrise for each bed, slept through or not. One new seedling at most.
func night(p: Base.Piece, turn: int) -> void:
	if turn % SUNRISE != 0 or p.kind == SeaCrops.BED:
		return
	var plots: Array = p.data.plots
	var ways := couples(plots)
	if ways.is_empty():
		return
	var way: Array = ways[int(Garden.roll(p.id, 0, turn, 61) * ways.size()) % ways.size()]
	var rolls: Array = []
	for i in 8:
		rolls.append(Garden.roll(p.id, way[0] * 6 + way[1], turn, 71 + i))
	var id := OwnPlants.child(plots[way[0]].crop, plots[way[1]].crop, beside(p), rolls)
	if id.is_empty() or OwnPlants.known.size() >= MOST and not OwnPlants.known.has(id):
		return
	OwnPlants.learn(id)
	plots[way[2]] = Garden.plant(id, int(plots[way[2]].get("rev", 0)) + 1)
	plots[way[2]]["born"] = [plots[way[0]].crop, plots[way[1]].crop]


## [one, other, free place] for every pair in a bed that could have something new tonight.
static func couples(plots: Array) -> Array:
	var out: Array = []
	var many := mini(Garden.PLACES, plots.size())
	for free in many:
		if not _is_free(plots[free]):
			continue
		for a in many:
			for b in range(a + 1, many):
				if _ready_for(plots[a]) and _ready_for(plots[b]) and OwnPlants.pair(plots[a].crop, plots[b].crop) and _meet(a, b, free):
					out.append([a, b, free])
	return out


## The places where something new may come up. No weed gets in there first, so it's never bad luck.
static func waiting(plots: Array) -> Array:
	return couples(plots).map(func(way: Array) -> int: return way[2])


static func _is_free(plot: Dictionary) -> bool:
	return not plot.has("crop") and not plot.get("firm", false) and not plot.get("weed", false)


## Ripe, and looked after by paw: what a toy tends stays what it is.
static func _ready_for(plot: Dictionary) -> bool:
	return plot.has("crop") and ripe(plot) and not plot.get("toy", false)


## The free place lies between them, or they touch each other and it lies beside one.
static func _meet(a: int, b: int, free: int) -> bool:
	var near: Array = TOUCH[free]
	return a in near and b in near or b in TOUCH[a] and (a in near or b in near)


## The quirks of what stands beside the bed: a lamp, a hive, a scarecrow. At most one of each.
func beside(p: Base.Piece) -> Array:
	var out: Array = []
	for other: Base.Piece in base.pieces.values():
		if other.id == p.id or other.pos.distance_squared_to(p.pos) > OwnPlants.BESIDE * OwnPlants.BESIDE:
			continue
		for quirk: int in OwnPlants.THINGS:
			if other.kind in OwnPlants.THINGS[quirk] and not out.has(quirk):
				out.append(quirk)
	out.sort()
	return out


## The first few times somebody looks at two that go together, and never again after that.
const TOLD_MOST := 3


func hint(p: Base.Piece, i: int) -> bool:
	return p.kind != SeaCrops.BED and OwnPlants.known.size() < MOST and int(Save.tally.get("told_cross", 0)) < TOLD_MOST \
		and couples(p.data.plots).any(func(way: Array) -> bool: return i == way[0] or i == way[1])


# ------------------------------------------------------------------ keeping it

func save_state() -> Dictionary:
	return {"kinds": OwnPlants.known.duplicate(true), "abroad": abroad.save_state()}


func load_state(data: Variant) -> void:
	reset()
	if data is not Dictionary:
		return
	_read_book(data.get("kinds"))
	abroad.load_state(data.get("abroad"))


func _read_book(rows: Variant) -> void:
	if rows is not Dictionary:
		return
	for id: Variant in rows:
		var row: Variant = rows[id]
		if OwnPlants.known.size() < MOST and OwnPlants.is_own(id) and row is Dictionary:
			OwnPlants.known[id] = _clean(row)
			_next = maxi(_next, int(OwnPlants.known[id].n) + 1)
			OwnPlants.learn(id)
			OwnPlants.rename(id)


static func _clean(row: Dictionary) -> Dictionary:
	var number := func(key: String) -> float: return float(row[key]) if row.get(key) is float or row.get(key) is int else 0.0
	return {"name": tidy_name(row.get("name", "")), "by": str(row.get("by", "")).left(16), "key": str(row.get("key", "")).left(16), "n": int(number.call("n")),
		"sold": clampf(number.call("sold"), 0.0, 9999.0), "at": number.call("at")}


## As names are kept everywhere, without anything that can't be seen or breaks a line.
static func tidy_name(words: Variant) -> String:
	if words is not String:
		return ""
	var out := ""
	for c: String in CafeData.tidy_name(String(words).left(200), 200):
		var code := c.unicode_at(0)
		if code >= 32 and code != 127 and not (code >= 0x200b and code <= 0x200f) and not (code >= 0x2028 and code <= 0x202e) and not (code >= 0x2066 and code <= 0x2069) and code != 0xfeff:
			out += c
	return out.strip_edges().left(OwnPlants.NAME_MOST).strip_edges()


func send_to(peer: int) -> void:
	_book.rpc_id(peer, OwnPlants.known)
	abroad.send_to(peer)


@rpc("authority", "reliable", "call_local")
func _book(all: Dictionary) -> void:
	if not multiplayer.is_server():
		reset()
		_read_book(all)
		_freshen()


@rpc("authority", "reliable", "call_local")
func _row(id: String, row: Dictionary) -> void:
	if not multiplayer.is_server():
		if not OwnPlants.is_own(id):
			return
		if row.is_empty():
			OwnPlants.known.erase(id)
		else:
			OwnPlants.known[id] = _clean(row)
	OwnPlants.learn(id)
	OwnPlants.rename(id)
	if not Net.dedicated:
		OwnPlants.remember(id)
	_freshen()


## Signs go once a plant has its name.
func _freshen() -> void:
	for p: Base.Piece in base.pieces.values():
		if Garden.bed(p.kind) and p.node != null:
			OwnPlantDress.signs(base, p)
	changed.emit()


# ------------------------------------------------------------------ naming

func ask(what: String, id: String, more := "") -> void:
	_ask.rpc_id(1, what, id, more)


@rpc("any_peer", "reliable", "call_local")
func _ask(what: String, id: String, more: String) -> void:
	if not multiplayer.is_server() or not Net.active or what.length() > 8 or id.length() > 12 or more.length() > 200 or not OwnPlants.is_own(id):
		return
	var peer := Net.sender()
	var who: Player = base.world.players.get(peer)
	var now := Time.get_ticks_msec() * 0.001
	if who == null or who.asleep or Cafe.key_of(peer).is_empty() or now < float(_asked.get(peer, -9.0)) + ASK_GAP:
		return
	_asked[peer] = now
	var why := _do(peer, who, what, id, more)
	if not why.is_empty():
		_say.rpc_id(peer, why)


## Whoever named it may change it, and so may everybody once they've gone. The host can always.
func may(peer: int, id: String) -> bool:
	var row: Dictionary = OwnPlants.known.get(id, {})
	if row.is_empty():
		return true
	if peer == 1 or row.key == Cafe.key_of(peer):
		return true
	return not base.world.players.keys().any(func(other: int) -> bool: return Cafe.key_of(other) == row.key)


func _do(peer: int, who: Player, what: String, id: String, more: String) -> String:
	var row: Dictionary = OwnPlants.known.get(id, {})
	match what:
		"name":
			var name_ := tidy_name(more)
			if name_ == OwnPlants.auto_name(id):
				name_ = ""
			if row.is_empty():
				if OwnPlants.known.size() >= MOST:
					return "The plant book is full. Let one go first"
				if not _stands_near(who, id):
					return "Look at it in its bed to name it"
				row = {"name": name_, "by": Net.name_of(peer).left(16), "key": Cafe.key_of(peer), "n": _next, "sold": 0.0, "at": Clock.now}
				_next += 1
				OwnPlants.known[id] = row
				_row.rpc(id, row)
				_news.rpc(id, peer)
				return ""
			if not may(peer, id):
				return "%s grew that one. The name is theirs" % row.by
			row.name = name_
			_row.rpc(id, row)
		"let_go":
			if row.is_empty() or OwnPlants.known.size() < MOST:
				return ""
			if not may(peer, id):
				return "%s grew that one. Pick another page" % row.by
			OwnPlants.known.erase(id)
			_row.rpc(id, {})
	return ""


func _stands_near(who: Player, id: String) -> bool:
	for p: Base.Piece in _beds():
		if p.pos.distance_squared_to(who.global_position) < REACH * REACH:
			for plot: Dictionary in p.data.get("plots", []):
				if plot.get("crop", "") == id and ripe(plot):
					return true
	return false


## Those at home and those aboard.
func _beds() -> Array:
	var out: Array = base.pieces.values()
	for made: Dictionary in base.world.shipyard.things._made.values():
		out = out + made.values()
	return out.filter(func(p: Base.Piece) -> bool: return Garden.bed(p.kind))


@rpc("authority", "reliable", "call_local")
func _say(words: String) -> void:
	base.said.emit(words)


@rpc("authority", "reliable", "call_local")
func _news(id: String, peer: int) -> void:
	if Net.dedicated or base.world.me == null:
		return
	if peer == Net.my_id():
		Sfx.play("jingle", -9.0, 1.2)
		base.said.emit("%s is in the plant book now" % OwnPlants.title(id))
	else:
		base.said.emit("%s grew something new: %s" % [Net.name_of(peer), OwnPlants.title(id)])


## A plant with a hat on keeps the gulls off its own bed.
static func hatted(p: Base.Piece) -> bool:
	for plot: Dictionary in p.data.get("plots", []):
		if OwnPlants.quirk(plot.get("crop", "")) == OwnPlants.Quirk.HAT and ripe(plot):
			return true
	return false


# ------------------------------------------------------------------ one as big as a chair

## Sets the one in the paw down. It's paid at once and comes back if the host says no.
func set_down(pos: Vector3, yaw: float) -> String:
	var id := base.world.me.held_item
	if not OwnSeat.takes(id) or Save.count(id) <= 0:
		return "Hold the big one in your paws"
	Save.take({id: 1})
	if rpc_id(1, &"_set_down", id, pos, yaw) != OK:
		Save.give({id: 1})
		return "Could not reach the host"
	return ""


@rpc("any_peer", "reliable", "call_local")
func _set_down(id: String, pos: Vector3, yaw: float) -> void:
	if not multiplayer.is_server() or not Net.active or not OwnSeat.takes(id) or not pos.is_finite() or not is_finite(yaw):
		return
	var peer := Net.sender()
	var who: Player = base.world.players.get(peer)
	if who == null:
		return
	var why := ""
	if who.frozen or who.asleep or who.eye().distance_to(pos) > Builder.REACH + 0.5 or base.power.limited(peer, "own seat", 0.18):
		why = "Stand close to where you want it"
	else:
		why = base.why_not(OwnSeat.KIND, Vector3i.ZERO, 0, pos, yaw)
		var word: Variant = Net.ask_mods("on_build", [peer, OwnSeat.KIND, pos]) if why.is_empty() else ""
		why = word if word is String and not word.is_empty() else why
	if why:
		base._refund.rpc_id(peer, {id: 1}, why)
		return
	OwnPlants.learn(id)
	var n := base._next_id
	base._next_id += 1
	base._add.rpc(n, OwnSeat.KIND, Vector3i.ZERO, 0, pos, fposmod(yaw, TAU), OwnSeat.fresh(id), true)


# ------------------------------------------------------------------ selling it

## Host: so many went to somebody. The more go about, the less a new one fetches.
## Seeds end up in the islanders' own beds. For the farm stand, seed bags and whatever else sells.
func sold(item: String, n := 1) -> void:
	var id := OwnPlants.plant_of(item)
	var row: Dictionary = OwnPlants.known.get(id, {})
	if not row.is_empty():
		row["sold"] = OwnPlants.tired(id) + float(n)
		row["at"] = Clock.now
		_row.rpc(id, row)
	if item.begins_with(OwnPlants.SEED):
		abroad.planted(id)


## A ripe smelly one by the stall brings people over.
func smells_good(at: Vector3) -> bool:
	for p: Base.Piece in base.pieces.values():
		if Garden.bed(p.kind) and p.pos.distance_squared_to(at) < 14.0 * 14.0:
			for plot: Dictionary in p.data.plots:
				if OwnPlants.quirk(plot.get("crop", "")) == OwnPlants.Quirk.SMELLS and ripe(plot):
					return true
	return false


## The sign in the bed: its page in the book opens, ready to write the name.
func open(h: Hands, id: String) -> void:
	page = id
	h.wants_panel.emit(OwnPlantPage.KIND, 0)
