class_name Printers
extends Node
## The printer of the print shop: what players ask of it and what the host answers. The rules are in
## print_work.gd, what a look and a press do in print_hands.gd, how it looks in print_view.gd.
## The host decides everything. Filament, flowers and coins leave the pocket first and come back when it says no.

const REACH := 4.4

var world: World
var base: Base
var hands := PrintHands.new()
var view := PrintView.new()
var _mem := {}                      # host: peer -> what their paw did at a knob last
var _paid := {}                     # ticket -> coins on their way for a better printer
var _ticket := 0


func _init() -> void:
	name = "Printers"


func _ready() -> void:
	base = world.base
	hands.printers = self
	view.printers = self
	view.name = "View"
	add_child(view)
	Net.left.connect(func(peer: int, _who: String) -> void: _mem.erase(peer))


func reset() -> void:
	for ticket: int in _paid.keys():
		_upgraded(ticket, "The session ended")
	_mem.clear()
	view.reset()


## Close enough, and with paws free to do something.
func near(who: Player, p: Base.Piece, reach := REACH) -> bool:
	return who != null and p != null and not (who.swimming or who.sitting or who.frozen or who.asleep) and who.eye().is_finite() and who.eye().distance_to(p.pos + Vector3.UP * 0.7) < reach + (0.0 if who.local else 0.5)


## Whose paw is on a knob holds nothing else meanwhile.
func draw(who: Player) -> bool:
	return (hands.busy() if who.local else view.busy(who.id)) or world.benches.draw(who) or world.claw.draw(who)


func paws(who: Player, want: Array[Vector3], sure: Array) -> void:
	world.benches.paws(who, want, sure)
	world.claw.paws(who, want, sure)
	var at := view.knob_at(hands.machine()) if hands.busy() else Vector3.INF
	if at.is_finite():
		var arm: Vector3 = Paws.SHOULDERS[1]
		want[1] = arm + (who._paws.to_local(at) - arm).limit_length(1.3)
		sure[1] = true


# ------------------------------------------------------------------ asking

## Begins a print. "" when it's on its way, or why not.
func start(p: Base.Piece, model: String, colors: Array) -> String:
	if PrintWork.sparks(base, p) <= 0.0:
		return "It needs sparks"
	var cost := PrintWork.cost(PrintWork.level(p), model, colors)
	var pay := base.split_cost(cost, world.me.global_position) if not cost.is_empty() else []
	if pay.is_empty():
		return "Not enough for that"
	var receipt := base._hold_payment(pay[0], [])
	Save.take(pay[0])
	base._send_paid_use(p.id, "shop_print", {"model": model, "colors": colors, "paid": pay[0], "from": pay[1]}, receipt)
	return ""


func melt(p: Base.Piece, item: String) -> void:
	var receipt := base._hold_payment({item: 1}, [])
	if Save.take({item: 1}):
		base._send_paid_use(p.id, "shop_noodles", {"paid": {item: 1}}, receipt)
	else:
		base._use_pending.erase(receipt)


## From Base._request_use: everything that begins with "shop_print" or "shop_noodles".
func request(peer: int, p: Base.Piece, who: Player, what: String, with: Dictionary) -> void:
	if what in Benches.ASKS:
		world.benches.request(peer, p, who, what, with)
		return
	var receipt: Variant = with.get("receipt", 0)
	var why := _request(peer, p, who, what, with)
	if receipt is int and receipt > 0:
		base._use_answer.rpc_id(peer, receipt, why)
	elif not why.is_empty():
		base._refund.rpc_id(peer, {}, why)
	if why.is_empty():
		base._tell(p)


static func handles(what: String) -> bool:
	return what in Benches.ASKS or what in ["shop_print", "shop_print_take", "shop_print_settle", "shop_print_bucket", "shop_noodles"]


func _request(peer: int, p: Base.Piece, who: Player, what: String, with: Dictionary) -> String:
	if p == null or not PrintWork.ours(p.kind):
		return "It's gone"
	if not near(who, p):
		return "Come closer"
	if peer != 1 and base.power.limited(peer, what, 0.12):
		return "Give it a moment"
	match what:
		"shop_print":
			var cost := PrintWork.cost(PrintWork.level(p), with.get("model"), with.get("colors"))
			var paid: Variant = with.get("paid")
			var from: Variant = with.get("from")
			if cost.is_empty() or paid is not Dictionary or from is not Dictionary or not Power.paid_for(cost, paid, from):
				return "Check the filament"
			if not PrintWork.job(p).is_empty():
				return "Something is on it already"
			if PrintWork.sparks(base, p) <= 0.0:
				return "It needs sparks"
			if not base._pull(from, who.global_position):
				return "Someone else just used that"
			PrintWork.start(p, with.model, with.colors, Cafe.key_of(peer))
		"shop_print_take":
			var item := PrintWork.item_of(p)
			if item.is_empty():
				return "Nothing to take"
			if who.local and not Save.room_for({item: 1}):
				return "Your pack is full"
			p.data.erase("job")
			PrintLooks.learn(item)
			base._give.rpc_id(peer, {item: 1})
		"shop_print_settle":
			if not PrintWork.settle(p):
				return "It sits fine again"
			view.settled.rpc(p.id)
		"shop_print_bucket":
			if PrintWork.bucket(p).size() < PrintWork.BUCKET:
				return "The bucket isn't full yet"
			p.data["bucket"] = []
			base._give.rpc_id(peer, {"filament": 1})
		"shop_noodles":
			var paid: Variant = with.get("paid")
			if paid is not Dictionary or paid.size() != 1 or PrintWork.read_noodles(paid.keys()[0]).is_empty() or not is_same(paid.values()[0], 1):
				return "That doesn't melt"
			var back := PrintWork.melt_noodles(p, paid.keys()[0])
			if back > 0:
				base._give.rpc_id(peer, {"filament": back})
		_:
			return "That won't work"
	return ""


# ------------------------------------------------------------------ the knob

func turn(p: Base.Piece, value: float) -> void:
	_turn.rpc_id(1, p.id, value)


@rpc("any_peer", "reliable", "call_local")
func _turn(id: int, value: float) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var p := base.piece_of(id, peer)
	if p == null or not PrintWork.ours(p.kind) or not near(world.players.get(peer), p):
		return
	if PrintWork.turn(p, peer, value, PrintWork.sparks(base, p), _mem.get_or_add(peer, {}), base.kitchen._arrival()):
		base._tell(p)


# ------------------------------------------------------------------ a better one

func upgrade(p: Base.Piece) -> String:
	var price := PrintWork.next_price(p)
	if price <= 0:
		return "It can't get any better"
	if Save.money < price:
		return "Not enough money"
	Save.money -= price
	Save.touch()
	_ticket += 1
	_paid[_ticket] = price
	if rpc_id(1, &"_upgrade", p.id, PrintWork.level(p) + 1, price, _ticket) != OK:
		_upgraded(_ticket, "Could not reach the host")
	return ""


@rpc("any_peer", "reliable", "call_local")
func _upgrade(id: int, to: int, price: int, ticket: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var p := base.piece_of(id, peer)
	var why := ""
	if p == null or not PrintWork.ours(p.kind) or not near(world.players.get(peer), p):
		why = "Come closer"
	elif to != PrintWork.level(p) + 1 or price != PrintWork.next_price(p) or price <= 0:
		why = "Somebody just did that"
	elif peer != 1 and base.power.limited(peer, "shop upgrade", 0.4):
		why = "Give it a moment"
	if why.is_empty():
		p.data["level"] = to
		base._tell(p)
		view.better.rpc(p.id)
	_upgraded.rpc_id(peer, ticket, why)


@rpc("authority", "reliable", "call_local")
func _upgraded(ticket: int, why: String) -> void:
	var price := int(_paid.get(ticket, 0))
	_paid.erase(ticket)
	if why and price > 0:
		Save.money += price
		Save.touch()
		base.said.emit(why)


## Taken down: the coins that made it better go to whoever has it now, to do it again elsewhere.
func pay_back(peer: int, p: Base.Piece) -> void:
	if PrintWork.paid(p) > 0:
		_coins.rpc_id(peer, PrintWork.paid(p))


@rpc("authority", "reliable", "call_local")
func _coins(amount: int) -> void:
	if amount > 0 and amount < 100000:
		Save.money += amount
		Save.touch()
		base.said.emit("$%d back for the better printer" % amount)


# ------------------------------------------------------------------ putting one down

## The printed thing or the noodles in our paw, as decoration.
func set_down(pos: Vector3, yaw: float) -> String:
	var item := world.me.held_item
	if not PrintLooks.learn(item) or not Save.take({item: 1}):
		return "Hold it in your paw"
	if rpc_id(1, &"_set_down", item, pos, yaw) != OK:
		Save.give({item: 1})
		return "Could not reach the host"
	return ""


@rpc("any_peer", "reliable", "call_local")
func _set_down(item: String, pos: Vector3, yaw: float) -> void:
	if not multiplayer.is_server() or not Net.active or not PrintLooks.learn(item) or not pos.is_finite() or not is_finite(yaw):
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	if who == null:
		return
	var why := ""
	if who.frozen or who.asleep or not who.eye().is_finite() or who.eye().distance_to(pos) > Builder.REACH + 0.5 or not who.local and base.power.limited(peer, "shop set down", 0.18):
		why = "Stand close to where you want it"
	else:
		why = base.why_not(PrintLooks.KIND, Vector3i.ZERO, 0, pos, yaw)
		var word: Variant = Net.ask_mods("on_build", [peer, PrintLooks.KIND, pos]) if why.is_empty() else ""
		why = word if word is String and not word.is_empty() else why
	if why:
		base._refund.rpc_id(peer, {item: 1}, why)
		return
	var id := base._next_id
	base._next_id += 1
	base._add.rpc(id, PrintLooks.KIND, Vector3i.ZERO, 0, pos, fposmod(yaw, TAU), {"item": item, "build_cost": {item: 1}}, true)
