class_name ClawMachine
extends Node
## The claw machine on the host: who comes to try, what it costs them, what falls out, and what players ask of it.
## Visitors are the print shop's (kind "claw"), and guests of a restaurant who have a go on the way out. Where the
## claw is comes from ClawRules, what you see from claw_view.gd, what a press does from claw_hands.gd.

const TICK := 0.25
const ASK_FRAMES := 5
const WHATS := ["start", "drop", "out"]
const IDLE := 5.0                    # a player who says nothing for so long lets go
const LONGEST := 30.0

var world: World
var hands := ClawHands.new()
var view := ClawView.new()
var _tick := 0.0
var _next := {}                      # piece id -> when somebody may set out again
var _ended := {}                     # visit -> [how it went, what they won]
var _asked := {}
var _mem := {}                       # peer -> [when, where] of their last move
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "Claw"


func _ready() -> void:
	hands.claw = self
	view.claw = self
	view.name = "View"
	add_child(view)
	Net.left.connect(func(peer: int, _who: String) -> void:
		_asked.erase(peer)
		_mem.erase(peer))


func reset() -> void:
	_next.clear()
	_ended.clear()
	_asked.clear()
	_mem.clear()
	_rng.randomize()
	view.reset()


func machine() -> Base.Piece:
	world.neighbours.rooms.index()
	var all: Array = world.neighbours.rooms.kinds.get(ClawData.KIND, [])
	return all[0] if not all.is_empty() else null


func why_not(kind: String) -> String:
	return "You have one already. One claw is enough" if kind == ClawData.KIND and machine() != null else ""


## Why nobody can try it right now, in one line, or "". The same on every computer.
func quiet(p: Base.Piece) -> String:
	if ClawData.filled(p).is_empty():
		return "Put some prints in, then people come to try"
	if not p.data.get("lit", false):
		var why := Lively.why(world.base.power, p)
		return why if not why.is_empty() else "It warms up"
	return ""


# ------------------------------------------------------------------ paws, by way of the printers

func draw(who: Player) -> bool:
	return hands.busy() if who.local else view.busy(who.id)


func paws(who: Player, want: Array[Vector3], sure: Array) -> void:
	var at := view.stick_at(hands.machine()) if hands.busy() else Vector3.INF
	if at.is_finite():
		var arm: Vector3 = Paws.SHOULDERS[1]
		want[1] = arm + (who._paws.to_local(at) - arm).limit_length(1.3)
		sure[1] = true


# ------------------------------------------------------------------ on the host

## From Base, twice a second: sparks. True when the others need to hear about it.
func advance(p: Base.Piece) -> bool:
	var on := world.cafe.lively.sparks(p, not ClawData.filled(p).is_empty() or not ClawData.play(p).is_empty(), float(ClawData.POWER.draw))
	var changed := world.cafe.lively.changed(p) or on != bool(p.data.get("lit", false))
	p.data["lit"] = on
	return changed


func _physics_process(delta: float) -> void:
	if not Net.active or not world.hosting:
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = TICK
		tick()


func tick() -> void:
	var p := machine()
	if p == null:
		return
	var play := ClawData.play(p)
	if not play.is_empty():
		if play.phase == "move":
			var heard: Array = _mem.get(play.who, [float(play.at), ClawData.HOME])
			if not world.players.has(play.who):
				p.data["play"] = {}
				world.base._tell(p)
			elif Clock.now - maxf(float(heard[0]), float(play.at)) > IDLE or Clock.now - float(play.at) > LONGEST or Clock.now < float(play.at) - 1.0:
				_come_down(p, play.who, heard[1])
		elif ClawRules.over(play):
			_finish(p, play)
	_invite(p)


func _mind_day(p: Base.Piece) -> void:
	if int(p.data.get("today", {}).get("day", -1)) != Clock.day():
		p.data["today"] = {"day": Clock.day(), "tries": 0, "sum": 0, "won": 0}


func _misses(p: Base.Piece, who: String, out: String) -> void:
	var all: Dictionary = p.data.get_or_add("misses", {})
	if out == "win":
		all.erase(who)
	else:
		all[who] = mini(int(all.get(who, 0)) + 1, 9)
		if all.size() > 12:
			all.erase(all.keys()[0])


## The go is over: what's in the tray belongs to somebody, or something lies elsewhere now.
func _finish(p: Base.Piece, play: Dictionary) -> void:
	p.data["play"] = {}
	_mind_day(p)
	var list := ClawData.slots(p)
	var hit := int(play.hit)
	var row: Dictionary = list[hit] if hit >= 0 else {}
	var out: String = play.out if not row.is_empty() or hit < 0 else "miss"
	var item := ""
	if out == "win":
		if int(play.who) > 0 and not world.players.has(play.who) or int(play.who) == 0 and not world.print_shop.visits.has(play.visit):
			out = "slip"                              # nobody there to take it: it stays
		else:
			item = row.item
			list[hit] = {}
			p.data.today.won = int(p.data.today.won) + 1
	elif out == "slip" and int(play.to) != hit and list[play.to].is_empty():
		list[play.to] = row
		list[hit] = {}
		row.r = float(row.r) + 1.3
	if int(play.who) > 0:
		_misses(p, Cafe.key_of(play.who), out)
		if not item.is_empty():
			world.print_shop._carry(Cafe.key_of(play.who), row)      # it's still whose it was
			world.base._give.rpc_id(play.who, {item: 1})
	else:
		_ended[play.visit] = [out, item]
	world.base._tell(p)
	_over.rpc(p.id, int(play.who), int(play.visit), out, item)


## Somebody's claw comes down there.
func _come_down(p: Base.Piece, peer: int, at: Vector2) -> void:
	var play := ClawRules.decide(p, at, int(p.data.get("misses", {}).get(Cafe.key_of(peer), 0)), _rng)
	play.merge({"who": peer, "visit": 0, "phase": "drop", "at": Clock.now, "go": 0.0})
	p.data["play"] = play
	_mem.erase(peer)
	world.base._tell(p)


# ------------------------------------------------------------------ visitors

func front_free(p: Base.Piece) -> bool:
	return p.kind != ClawData.KIND or ClawData.play(p).is_empty()


func _here(p: Base.Piece) -> int:
	return world.print_shop.visits.values().filter(func(v: Dictionary) -> bool: return v.shop == p.id and not v.phase in ["going", "out"]).size()


func _invite(p: Base.Piece) -> void:
	var shop := world.print_shop
	var next := float(_next.get(p.id, 0.0))
	if next == 0.0 or next > Clock.now + 300.0:
		_next[p.id] = Clock.now + 6.0
		return
	if Clock.now < next:
		return
	_next[p.id] = Clock.now + 2.0
	if not PrintShop.open_now() or not quiet(p).is_empty() or _here(p) >= ClawData.AT_ONCE or not world.cafe.rider_near(p.pos, PrintShopData.NEAR) or shop._ways(p).is_empty():
		return
	var home := shop._resident(p) if _rng.randf() < 0.3 else 0
	var who: String = world.neighbours.homes[home].who if home > 0 else shop._somebody(p, shop._shop(p))
	if not who.is_empty() and shop._set_out(p, "claw", who, 0, home):
		_next[p.id] = Clock.now + ClawData.GAP / ClawData.pull(p) * _rng.randf_range(0.75, 1.25) * (1.25 if world.weather.is_raining() else 1.0)


## A guest gets up in the restaurant and is done there. Do they have a go on the way out? Then they're the shop's.
func calls(v: Dictionary, at: Vector3) -> bool:
	if not v.phase in ["enjoying", "listening"] or int(v.boat) > 0 or v.has("on") or v.has("party") or not v.way.has("land") or v.way.get("kind", "") == "climb":
		return false
	var p := machine()
	if p == null or p.pos.distance_to(at) > ClawData.AROUND or not quiet(p).is_empty() or _here(p) >= ClawData.MOST_HERE or _rng.randf() > ClawData.STAYS:
		return false
	return world.print_shop.take_over(v.who, v.way, at, p, "claw")


## In front of it, from the print shop: they find a coin.
func arrived(v: Dictionary, p: Base.Piece) -> void:
	v["goes"] = _rng.randi_range(2, 4)
	_try(v, p, true)


func _try(v: Dictionary, p: Base.Piece, first: bool) -> void:
	var shop := world.print_shop
	if not ClawData.play(p).is_empty():              # somebody was quicker: they watch, and then it's their turn
		shop._go(v, "playing", _watching(v, p))
		return
	if not quiet(p).is_empty():
		shop._says.rpc(v.id, PrintShopData.pick(ClawWords.EMPTY if ClawData.filled(p).is_empty() else ClawWords.OFF, v.id))
		shop._leave(v, shop.at_of(v))
		return
	var price := ClawData.price(p)
	if first or int(v.id + v.goes) % 2 == 0:
		shop._says.rpc(v.id, ClawWords.start(int(v.id) + int(Clock.now), price) if first else PrintShopData.pick(ClawWords.AGAIN, int(v.id) + int(v.goes)))
	v.goes = int(v.goes) - 1
	# They want one of them and come down near it, some nearer than others.
	var all := ClawData.filled(p)
	var want: int = all[_rng.randi() % all.size()]
	var at := ClawData.spot(want) + Vector2(_rng.randfn(0.0, 0.055), _rng.randfn(0.0, 0.055))
	var play := ClawRules.decide(p, at, int(v.get("missed", 0)), _rng, ClawData.CLUMSY)
	play.merge({"who": 0, "visit": v.id, "phase": "drop", "at": Clock.now + 0.9, "go": _rng.randf_range(1.5, 2.4)})
	p.data["play"] = play
	_mind_day(p)
	p.data.today.tries = int(p.data.today.tries) + 1
	p.data.today.sum = int(p.data.today.sum) + price
	shop._owe(p, ClawData.slots(p)[want].by, price)      # the coin goes to whoever made what they want
	shop._pay_out()
	world.base._tell(p)
	_coin.rpc(p.id, v.id)
	shop._go(v, "playing", _watching(v, p))


## They stand there and look at nothing else.
func _watching(v: Dictionary, p: Base.Piece) -> Dictionary:
	var at := world.print_shop.at_of(v)
	var plan := NeighbourPose.still(at, NeighbourPose.WAIT, 0, p.pos - at)
	plan["minds"] = true
	return plan


## While they're at it, four times a second.
func step(v: Dictionary, p: Base.Piece, at: Vector3) -> void:
	var shop := world.print_shop
	if not ClawData.play(p).is_empty():
		v.t = 0.0
		return
	if _ended.has(v.id):
		var how: Array = _ended[v.id]
		_ended.erase(v.id)
		v.t = 0.0
		v["missed"] = int(v.get("missed", 0)) + 1
		if how[0] == "win":
			v.got = how[1]
			v.at = Clock.now
			shop._says.rpc(v.id, PrintShopData.pick(ClawWords.WON, int(v.id) + int(v.goes)))
			shop._go(v, "holding", shop._to_show(v, p))
		elif int(v.goes) > 0 or how[0] == "slip":
			shop._says.rpc(v.id, PrintShopData.pick(ClawWords.SLIPPED if how[0] == "slip" else ClawWords.MISSED, int(v.id) + int(v.goes)))
		return
	if v.t < 2.2:
		return
	if int(v.goes) > 0 and Clock.part() < PrintShopData.SHUT + 0.2:
		_try(v, p, false)
		return
	shop._says.rpc(v.id, PrintShopData.pick(ClawWords.ENOUGH, v.id))
	shop._leave(v, at)


# ------------------------------------------------------------------ filling it

## The kitchen's receipts ask here, by way of the print shop.
func near(peer: int, p: Base.Piece) -> bool:
	var who: Player = world.players.get(peer)
	return who != null and p != null and p.kind == ClawData.KIND and not (who.sitting or who.frozen or who.asleep or who.swimming) and world.print_shop._by(who, p.pos + Vector3.UP)


func put(peer: int, p: Base.Piece, action: String, item: String, reply: Dictionary) -> String:
	if p.kind != ClawData.KIND or action != "serve":
		return "Try it with the claw"
	var free: Array = range(ClawData.MOST).filter(func(i: int) -> bool: return ClawData.slots(p)[i].is_empty())
	if free.is_empty():
		return "It's full"
	var play := ClawData.play(p)
	if play.has("to"):                                # something may be about to fall there
		free.erase(int(play.to))
	if free.is_empty():
		return "Wait until the claw is back"
	var key := Cafe.key_of(peer)
	if not p.data.has("owner"):
		p.data["owner"] = key
	p.data["slots"] = ClawData.slots(p)
	p.data.slots[free[_rng.randi() % free.size()]] = {"item": item, "by": world.print_shop._was_carrying(key, item).get("by", key), "r": _rng.randf_range(-0.7, 0.7)}
	reply.served = true
	return ""


# ------------------------------------------------------------------ asking

func ask(id: int, what: String, at := Vector2.ZERO) -> void:
	_ask.rpc_id(1, id, what, at)


@rpc("any_peer", "reliable", "call_local")
func _ask(id: int, what: String, at: Vector2) -> void:
	if not multiplayer.is_server() or not Net.active or not what in WHATS or not at.is_finite():
		return
	var peer := Net.sender()
	var frame := Engine.get_physics_frames()
	if what != "drop" and frame < int(_asked.get(peer, -100)) + ASK_FRAMES and frame >= int(_asked.get(peer, -100)):
		return
	_asked[peer] = frame
	var p: Base.Piece = world.base.pieces.get(id)
	if not near(peer, p):
		world.base._refund.rpc_id(peer, {}, "Come closer")
		return
	var why := _do(peer, p, what, at)
	if not why.is_empty() and why != "-":
		world.base._refund.rpc_id(peer, {}, why)


func _do(peer: int, p: Base.Piece, what: String, at: Vector2) -> String:
	var play := ClawData.play(p)
	match what:
		"start":
			if not play.is_empty():
				return "Somebody is trying right now"
			if not quiet(p).is_empty():
				return quiet(p)
			p.data["play"] = {"who": peer, "visit": 0, "phase": "move", "at": Clock.now, "x": ClawData.HOME.x, "z": ClawData.HOME.y}
			_mem[peer] = [Clock.now, ClawData.HOME]
		"drop":
			if play.get("phase", "") != "move" or int(play.who) != peer:
				return "-"
			var last: Vector2 = _mem.get(peer, [0.0, ClawData.HOME])[1]
			if last.distance_to(ClawData.HOME) < 0.02 and at.distance_to(ClawData.HOME) < 0.09:
				p.data["play"] = {}                   # only touched the stick
			else:
				_come_down(p, peer, last + (at - last).limit_length(ClawData.SPEED * 0.2 + ClawData.SWAY))
				return ""
		"out":
			var all := ClawData.filled(p)
			if all.is_empty() or not play.is_empty():
				return "Wait until the claw is back" if not play.is_empty() else "It's empty"
			var i: int = all[-1]
			var row: Dictionary = ClawData.slots(p)[i]
			p.data.slots[i] = {}
			world.print_shop._carry(Cafe.key_of(peer), row)
			world.base._give.rpc_id(peer, {row.item: 1})
	world.base._tell(p)
	return ""


## Ten times a second while a player steers, so the others see it.
func move(id: int, at: Vector2) -> void:
	_move.rpc_id(1, id, at)


@rpc("any_peer", "unreliable_ordered", "call_local")
func _move(id: int, at: Vector2) -> void:
	if not multiplayer.is_server() or not at.is_finite():
		return
	var peer := Net.sender()
	var p: Base.Piece = world.base.pieces.get(id)
	if p == null or p.kind != ClawData.KIND or ClawData.play(p).get("phase", "") != "move" or int(ClawData.play(p).who) != peer or not _mem.has(peer):
		return
	var had: Array = _mem[peer]
	var far := ClawData.SPEED * 1.5 * clampf(Clock.now - float(had[0]), 0.0, 1.0) + 0.03      # it's no faster than it is
	at = (had[1] as Vector2) + (at.clamp(-ClawData.HALF, ClawData.HALF) - (had[1] as Vector2)).limit_length(far)
	_mem[peer] = [Clock.now, at]
	_at.rpc(id, peer, at)


@rpc("authority", "unreliable_ordered", "call_local")
func _at(id: int, peer: int, at: Vector2) -> void:
	view.moved(id, peer, at)


@rpc("authority", "reliable", "call_local")
func _coin(id: int, visit: int) -> void:
	view.coin(id, visit)


@rpc("authority", "reliable", "call_local")
func _over(id: int, peer: int, visit: int, out: String, item: String) -> void:
	view.over(id, peer, visit, out, item)
