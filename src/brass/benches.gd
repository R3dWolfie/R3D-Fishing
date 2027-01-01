class_name Benches
extends Node
## Making things by hand on the lathe and the CNC router: what players ask for and what the host answers. The rules
## are in brass_work.gd, what a look and a press do in brass_hands.gd, how it looks in brass_view.gd. What the things
## do at home, a top that spins and a bell, is in brass_toys.gd.
## The host decides everything. Wood, copper and flowers leave the pocket first and come back when it says no.

const ASKS := ["made_start", "made_take", "made_off", "made_clamp", "made_play"]

var world: World
var base: Base
var hands := BrassHands.new()
var view := BrassView.new()
var toys := BrassToys.new()
var _mem := {}                      # host: peer -> what their paw did with a tool last


func _init() -> void:
	name = "Benches"


func _ready() -> void:
	base = world.base
	hands.benches = self
	view.benches = self
	view.name = "View"
	add_child(view)
	toys.benches = self
	toys.name = "Toys"
	add_child(toys)
	Net.left.connect(func(peer: int, _who: String) -> void: _mem.erase(peer))


func reset() -> void:
	_mem.clear()
	view.reset()
	toys.reset()


func near(who: Player, p: Base.Piece, high := 0.9) -> bool:
	return who != null and p != null and not (who.swimming or who.sitting or who.frozen or who.asleep) and who.eye().is_finite() and who.eye().distance_to(p.pos + Vector3.UP * high) < Printers.REACH + (0.0 if who.local else 0.5)


## Whose paw holds a tool holds nothing else meanwhile.
func draw(who: Player) -> bool:
	return hands.busy() if who.local else view.busy(who.id)


func paws(who: Player, want: Array[Vector3], sure: Array) -> void:
	var at := view.grip_at(hands.machine()) if hands.busy() else Vector3.INF
	if at.is_finite():
		var arm: Vector3 = Paws.SHOULDERS[1]
		want[1] = arm + (who._paws.to_local(at) - arm).limit_length(1.3)
		sure[1] = true


# ------------------------------------------------------------------ asking

func start(p: Base.Piece, model: String, colors: Array) -> String:
	var cost := BrassData.cost(p.kind, model, colors)
	var pay := base.split_cost(cost, world.me.global_position) if not cost.is_empty() else []
	if pay.is_empty():
		return "Not enough for that"
	var receipt := base._hold_payment(pay[0], [])
	Save.take(pay[0])
	base._send_paid_use(p.id, "made_start", {"model": model, "colors": colors, "paid": pay[0], "from": pay[1]}, receipt)
	return ""


## From Base._request_use, by way of the printers.
func request(peer: int, p: Base.Piece, who: Player, what: String, with: Dictionary) -> void:
	var receipt: Variant = with.get("receipt", 0)
	var why := _request(peer, p, who, what, with)
	if receipt is int and receipt > 0:
		base._use_answer.rpc_id(peer, receipt, why)
	elif not why.is_empty():
		base._refund.rpc_id(peer, {}, why)
	if why.is_empty():
		base._tell(p)


func _request(peer: int, p: Base.Piece, who: Player, what: String, with: Dictionary) -> String:
	if p == null or not BrassData.is_bench(p) and not (what == "made_play" and p.kind == PrintLooks.KIND):
		return "It's gone"
	if not near(who, p, 0.2 if what == "made_play" else 0.9):
		return "Come closer"
	if peer != 1 and base.power.limited(peer, what, 0.12):
		return "Give it a moment"
	match what:
		"made_play":
			return toys.play(p)
		"made_start":
			var cost := BrassData.cost(p.kind, with.get("model"), with.get("colors"))
			var paid: Variant = with.get("paid")
			var from: Variant = with.get("from")
			if cost.is_empty() or paid is not Dictionary or from is not Dictionary or not Power.paid_for(cost, paid, from):
				return "Check what it takes"
			if not Ideas.has(BrassData.IDEA):
				return Ideas.price_text(BrassData.IDEA)
			if not BrassWork.job(p).is_empty():
				return "Something is on it already"
			if not base._pull(from, who.global_position):
				return "Someone else just used that"
			BrassWork.start(p, with.model, with.colors, Cafe.key_of(peer))
		"made_take":
			var item := BrassWork.item_of(p)
			if item.is_empty():
				return "It isn't done yet"
			if who.local and not Save.room_for({item: 1}):
				return "Your pack is full"
			p.data.erase("made")
			PrintLooks.learn(item)
			base._give.rpc_id(peer, {item: 1})
		"made_off":
			if not BrassWork.early(p):
				return "It's nearly done, finish it"
			if not BrassWork.holds(p) in [0, peer]:
				return "%s is working on it" % Net.name_of(BrassWork.holds(p))
			var back := {}
			BrassWork.add_refund(p, back)
			p.data.erase("made")
			base._give.rpc_id(peer, back)
		"made_clamp":
			if not BrassWork.holds(p) in [0, peer]:
				return "%s has the clamp" % Net.name_of(BrassWork.holds(p))
			var why := BrassWork.clamp_down(p, with.get("value"))
			if why.is_empty():
				BrassWork.job(p).erase("paw")
			return why
		_:
			return "That won't work"
	return ""


# ------------------------------------------------------------------ the tools

## Ten times a second while somebody uses one: the chisel's height, the clamp so far, or where the brush is.
func use(p: Base.Piece, at: Vector2) -> void:
	_use.rpc_id(1, p.id, at)


@rpc("any_peer", "reliable", "call_local")
func _use(id: int, at: Vector2) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var p := base.piece_of(id, peer)
	if not BrassData.is_bench(p) or not near(world.players.get(peer), p) or not at.is_finite():
		return
	var mem: Dictionary = _mem.get_or_add(peer, {})
	var now := base.kitchen._arrival()
	var counts := false
	match BrassWork.step(p):
		"turn": counts = BrassWork.turn(p, peer, at.x, mem, now)
		"dust": counts = BrassWork.sweep(p, peer, at, mem, now)
		"clamp":
			counts = BrassWork.holds(p) in [0, peer] and now - float(mem.get("turned", -9.0)) >= BrassWork.GAP
			if counts:                           # only so the others see it
				mem["turned"] = now
				BrassWork.job(p)["paw"] = [peer, Clock.now, clampf(at.x, 0.0, 1.0), 0.0]
	if counts:
		base._tell(p)
