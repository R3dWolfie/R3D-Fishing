class_name Delivery
extends Node3D
## The delivery boat, on the host: over to the crate in the morning, away with what's in it, back
## towards evening with the money. What it took and what that brings is kept with the crate, so
## nothing is lost when the game is closed while it's out. The boat itself is never saved.
##
##   p.data.trip   {day, n, sum}    out with things
##   p.data.till   money in the tin
##   p.data.went   the last day it took something
##   boat          {crate, leg, phase, dock, out, along, sea, plan, since, full}   leg: fetch, bring   phase: in, moored, out

const TICK := 0.5
const SETTLED := 4.0               # seconds nothing was built before we look for a way again

var world: World
var ways := CafeWays.new()
var view := DeliveryView.new()
var boat := {}
var _left := 0.0
var _layout := -1
var _still := 0.0
var _looked := {}                  # crate id: the layout its way was looked for in


func _ready() -> void:
	view.delivery = self
	view.name = "View"
	add_child(view)


func reset() -> void:
	boat = {}
	ways.forget()
	_looked.clear()
	_layout = -1
	view.reset()


func _process(delta: float) -> void:
	if not Net.active or not world.hosting:
		return
	_left -= delta
	if _left <= 0.0:
		_left = TICK
		tick(TICK)


func tick(delta: float) -> void:
	var p := crate()
	if not boat.is_empty():
		_sail(p)
		return
	if p == null:
		return
	if _layout != world.neighbours._layout:
		_layout = world.neighbours._layout
		_still = 0.0
	_still += delta
	if p.data.has("trip"):
		if int(p.data.trip.day) != Clock.day():
			_pay_in(p)                         # the evening went by: slept through, or the game was closed
		elif Clock.part() >= DeliveryData.BACK and not _set_out(p, "bring") and Clock.part() > DeliveryData.BACK + 0.12:
			_pay_in(p)                         # no room for it to tie up
		return
	if _still < SETTLED:
		return
	if int(_looked.get(p.id, -1)) != _layout:
		_looked[p.id] = _layout
		var none := _ways(p).is_empty()
		if none != bool(p.data.get("no_way", false)):
			p.data["no_way"] = none
			world.base._tell(p)
		return
	if not p.data.get("no_way", false) and int(p.data.get("went", 0)) != Clock.day() and Clock.part() >= DeliveryData.FROM and Clock.part() <= DeliveryData.UNTIL \
			and int(DeliveryData.cargo(p.data.get("items", {})).n) > 0:
		_set_out(p, "fetch")


func crate() -> Base.Piece:
	if not boat.is_empty() and world.base.pieces.has(boat.crate):
		return world.base.pieces[boat.crate]
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == DeliveryData.CRATE:
			return p
	return null


## There's one boat, so there's one crate.
func why_not(kind: String) -> String:
	return "You have one already. The boat only goes to one crate" if kind == DeliveryData.CRATE and crate() != null else ""


## Does it lie at this bit of water, or is it about to?
func lies_at(at: Vector3, gap: float) -> bool:
	if boat.is_empty() or boat.phase == "out":
		return false
	for along: float in [0.0, 1.3, -1.3]:
		if StockSpots._flat(at, boat.dock + boat.along * along) < gap:
			return true
	return false


# ------------------------------------------------------------------ there and back

func _sail(p: Base.Piece) -> void:
	var done := NeighbourPose.finished(boat.plan)
	match String(boat.phase):
		"in":
			if done:
				boat.phase = "moored"
				boat["since"] = Clock.now
				_publish()
				_bell.rpc(int(p.data.trip.sum) if p != null and boat.leg == "bring" and p.data.has("trip") else 0)
		"moored":
			var waited := Clock.now - float(boat.since)
			if waited < 0.0 or waited > 60.0:      # the clock was moved
				boat.since = Clock.now
				waited = DeliveryData.LOAD
			if not boat.has("done") and waited >= DeliveryData.LOAD:
				boat["done"] = true
				if p != null and boat.leg == "bring":
					if p.data.has("trip"):
						_pay_in(p)
						_says.rpc(DeliveryData.HOME)
				elif p != null and _load(p):
					boat.full = true
					boat["loaded"] = Clock.now
					_says.rpc(DeliveryData.OUT)
				_publish()
			elif waited >= DeliveryData.STAY:
				boat.phase = "out"
				boat.plan = _row(boat.dock, boat.sea)
				_publish()
		"out":
			if done:
				boat = {}
				_publish()


func _load(p: Base.Piece) -> bool:
	var load := DeliveryData.cargo(p.data.get("items", {}))
	if int(load.n) == 0:
		return false
	Base.store_take(p.data.items, load.items)
	PackOrder.settle_chest(p)
	p.data["trip"] = {"day": Clock.day(), "n": int(load.n), "sum": int(load.sum)}
	p.data["went"] = Clock.day()
	world.base._tell(p)
	return true


func _pay_in(p: Base.Piece) -> void:
	p.data["till"] = DeliveryData.till(p) + int(p.data.trip.sum)
	p.data.erase("trip")
	world.base._tell(p)


func _row(from: Vector3, to: Vector3) -> Dictionary:
	return NeighbourPose.make({"points": PackedVector3Array([from, to]), "doors": {}}, NeighbourPose.BOAT, 0, Vector3.FORWARD, DeliveryData.ROW)


func _publish() -> void:
	_boat.rpc(boat)


func send_to(peer: int) -> void:
	if not boat.is_empty():
		_boat.rpc_id(peer, boat)


func _set_out(p: Base.Piece, leg: String) -> bool:
	for way: Dictionary in _ways(p):
		if not world.cafe.guests._berth_free(way.dock) or not world.cafe.stock.market._room(way):
			continue
		var out: Vector3 = way.out
		var dock: Vector3 = way.dock + out * (1.0 if way.kind == "swim" else 0.25)
		boat = {"crate": p.id, "leg": leg, "phase": "in", "dock": dock, "out": out, "along": out.rotated(Vector3.UP, PI * 0.5), "sea": way.sea, "plan": _row(way.sea, dock), "since": Clock.now, "full": false}
		_publish()
		return true
	return false


## Where it can tie up, the nearest to the crate first.
func _ways(p: Base.Piece) -> Array:
	var s := CafeSite.new()
	s.setup(world.base, world.neighbours.rooms, world.neighbours.walk, p)
	s.under = world.base.is_room(NeighbourRoom.cell_at(p.pos)) and p.pos.y < 0.0
	var able: Array = []
	var pier := false
	for way: Dictionary in ways.of(s, p, world.neighbours._layout):
		pier = pier or way.kind == "pier"
		if not way.kind in ["foot", "pier"]:
			able.append(way.duplicate())
	if pier:
		for i in 22:
			for side: float in [1.0, -1.0]:
				var land := Vector3(0, Scenery.DECK, Scenery.PIER_START - 3.4 - i * 1.3)
				able.append({"kind": "pier", "dock": land + Vector3(side * 2.36, -1.02, 0), "land": land})
	var far := func(way: Dictionary) -> float: return StockSpots._flat(way.dock, p.pos)
	able = able.filter(func(way: Dictionary) -> bool: return far.call(way) < DeliveryData.REACH)
	able.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return far.call(a) < far.call(b))
	var out: Array = []
	for way: Dictionary in able:
		if way.kind in ["pier", "deck"]:
			var off: Vector3 = (way.dock - way.land).slide(Vector3.UP)
			way["out"] = Vector3(signf(off.x), 0, 0) if absf(off.x) > absf(off.z) else Vector3(0, 0, signf(off.z))
		if way.kind == "pier":
			way["sea"] = ways._from_sea(way.dock, way.out, 1.0)
		if not way.sea.is_finite():
			continue
		if not way.has("out"):
			way["out"] = ((way.sea as Vector3) - way.dock).slide(Vector3.UP).normalized()
		out.append(way)
	return out


# ------------------------------------------------------------------ the money

## This player to the host: what's in the tin, please. It's paid like the till of a restaurant, as a total
## the player's pack knows too, so a lost or repeated message never costs or makes a coin.
func take() -> void:
	_take.rpc_id(1)


@rpc("any_peer", "reliable", "call_local")
func _take() -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	var p := crate()
	var key := Cafe.key_of(peer)
	if who == null or p == null or who.frozen or key.is_empty():
		return
	var why := ""
	if not PackOrder.near(who, p):
		why = "Come closer to the crate"
	elif DeliveryData.till(p) <= 0:
		why = "The tin is empty"
	if not why.is_empty():
		world.base._refund.rpc_id(peer, {}, why)
		return
	world.cafe.earned[key] = int(world.cafe.earned.get(key, 0)) + DeliveryData.till(p)
	p.data.erase("till")
	world.base._tell(p)
	world.cafe.pay_out(peer, "from the delivery boat")


# ------------------------------------------------------------------ what everybody hears

@rpc("authority", "reliable", "call_local")
func _boat(row: Dictionary) -> void:
	boat = row
	view.changed()


@rpc("authority", "unreliable", "call_local")
func _bell(sum: int) -> void:
	view.bell(sum)


@rpc("authority", "unreliable", "call_local")
func _says(words: String) -> void:
	view.says(words)
