class_name Trade
extends Node
## Making and selling under one's own label. The host decides all of it: what goes into a machine, whose
## label goes on, what's in a crate, what a letter asks for. Goods and coins change hands through the
## base's receipts, so what's refused comes back.
##
## What's in a machine stands in its piece (goods_work.gd), so it's saved and sent with the base.

const REACH := 4.4
const WORK_GAP := 0.12              # seconds between two moves of the same paws

var world: World
var base: Base
var hands := TradeHands.new()
var orders := Orders.new()
var crates := CrateView.new()
var view := TradeView.new()
var drawing := {}                   # thank-you letters whose picture is being drawn
var _mem := {}                      # host: peer -> what their paws did last
var _pulse := 0


func _init() -> void:
	name = "Trade"
	GoodsWork.join()


func _ready() -> void:
	base = world.base
	hands.trade = self
	view.trade = self
	view.name = "View"
	add_child(view)
	orders.trade = self
	crates.trade = self
	crates.name = "Crates"
	add_child(crates)
	Settings.changed.connect(func(which: String) -> void:
		if which == "labels":
			_redraw_all())
	Net.left.connect(func(peer: int, _who: String) -> void: _mem.erase(peer))


func reset() -> void:
	_mem.clear()
	view.reset()
	crates.reset()
	orders.reset()
	Companies.reset()
	_redraw_all()


func save_state() -> Dictionary:
	return {"companies": Companies.list.duplicate(true), "orders": orders.save_state()}


func load_state(data: Variant) -> void:
	Companies.reset()
	if data is Dictionary and data.get("companies") is Dictionary:
		for code: Variant in data.companies:
			var r := Companies.tidy(data.companies[code])
			if Goods.code(code) and not r.is_empty() and Companies.list.size() < Companies.MOST:
				Companies.list[code] = r
	orders.load_state(data.get("orders") if data is Dictionary else null)
	_redraw_all()


## Somebody came in: every label there is, what's ordered, and coins that wait for them.
func send_to(peer: int) -> void:
	if peer != 1:
		_all.rpc_id(peer, Companies.list, orders.list)
	pay_out()


func _physics_process(delta: float) -> void:
	if Net.active and world.hosting:
		orders.tick(delta)


## Close enough, and with paws free to do something.
func near(who: Player, at: Vector3, reach := REACH) -> bool:
	return who != null and not (who.swimming or who.sitting or who.frozen or who.asleep) and who.eye().is_finite() and who.eye().distance_to(at) < reach + (0.0 if who.local else 0.5)


# ------------------------------------------------------------------ what paws look like

## Paws that are busy at a machine hold nothing else: true when what's in them is put away for now.
func draw(who: Player) -> bool:
	return hands.busy() or crates.busy(who.id) if who.local else view.busy(who.id) or crates.busy(who.id)


## Our own, as we see them.
func paws(who: Player, want: Array[Vector3], sure: Array) -> void:
	if crates.paws(who, want, sure) or not hands.busy():
		return
	if not hands.turning():
		want[1] = view.label_paw(who, hands.machine()) if hands.labelling() else view.push_paw(who, hands.machine())
		sure[1] = true
		if float((hands.slap() if hands.labelling() else hands.shove())[0]) > 0.0:
			who._paws._at[1] = want[1]           # a paw that slaps isn't smoothed, or it never gets there
		return
	var at := view.grip_of(hands.machine(), who.id)
	if at.is_finite():
		var arm: Vector3 = Paws.SHOULDERS[1]
		want[1] = arm + (who._paws.to_local(at) - arm).limit_length(1.05)
		sure[1] = true


# ------------------------------------------------------------------ asking

## Things from the pack into a piece. What the host refuses comes back.
func pay(p: Base.Piece, what: String, items: Dictionary, with := {}) -> void:
	var receipt := base._hold_payment(items, [])
	if not Save.take(items):
		base._use_pending.erase(receipt)
		return
	with["paid"] = items
	base._send_paid_use(p.id, what, with, receipt)


## Into the crate of an order.
func pay_crate(r: Dictionary, item: String, n: int) -> void:
	var receipt := base._hold_payment({item: n}, [])
	if not Save.take({item: n}):
		base._use_pending.erase(receipt)
		return
	base._send_paid_use(0, "trade_crate", {"order": r.id, "paid": {item: n}}, receipt)


## A move of the paws at a machine, a few times a second.
func beat(p: Base.Piece, what: String, value: float) -> void:
	_pulse += 1
	_beat.rpc_id(1, p.id, what, value, _pulse)


@rpc("any_peer", "reliable", "call_local")
func _beat(id: int, what: String, value: float, pulse: int) -> void:
	if not multiplayer.is_server() or what.length() > 8:
		return
	var peer := Net.sender()
	var p := base.piece_of(id, peer)
	var who: Player = world.players.get(peer)
	if p == null or not p.kind in Goods.MACHINES or not near(who, p.pos + Vector3.UP * 0.8):
		return
	var mem: Dictionary = _mem.get_or_add(peer, {})
	var now := base.kitchen._arrival()
	if pulse <= int(mem.get("pulse", 0)) or now >= float(mem.get(what, -9.0)) and now - float(mem.get(what, -9.0)) < WORK_GAP:
		return
	mem["pulse"] = pulse
	mem[what] = now
	if GoodsWork.beat(p, what, value, mem, now):
		match what:
			"stir": p.data.get_or_add("spoons", {})[peer] = [value, Clock.now]
			"dip", "lift": p.data.get_or_add("dips", {})[peer] = [1 if what == "dip" else 0, Clock.now]
			"push": p.data["push"] = [int(value), Clock.now, peer]
		GoodsWork.advance(p)
		base._tell(p)


## From Base._request_use: everything that begins with "trade_".
func request(peer: int, p: Base.Piece, who: Player, what: String, with: Dictionary) -> void:
	var receipt: Variant = with.get("receipt", 0)
	var why := _request(peer, p, who, what, with)
	if receipt is int and receipt > 0:
		base._use_answer.rpc_id(peer, receipt, why)
	elif not why.is_empty():
		base._refund.rpc_id(peer, {}, why)
	if why.is_empty() and p != null:
		base._tell(p)


func _request(peer: int, p: Base.Piece, who: Player, what: String, with: Dictionary) -> String:
	if what in ["trade_crate", "trade_answer", "trade_lid"]:
		return _about_order(peer, who, what, with)
	if p == null:
		return "It's gone"
	if not near(who, p.pos + Vector3.UP * 0.8):
		return "Come closer"
	if peer != 1 and base.power.limited(peer, what, 0.08):
		return "Give it a moment"
	match what:
		"trade_fill":
			var got := one_kind(with.get("paid"), Goods.MOST)
			if got.is_empty() or not p.kind in Goods.MACHINES:
				return "That doesn't go in"
			var item: String = got.keys()[0]
			if Works.accepts(p, item) < int(got[item]):
				return "It's full"
			Works.put(p, item, got[item])
		"trade_label":
			if not p.kind in Goods.MACHINES or with.get("spot") is not int:
				return "Nothing to label"
			var why := GoodsWork.label(p, with.spot, label_of(peer))
			if why.is_empty():
				p.data.plomp.append(peer)
			return why
		"trade_take":
			var wanted: Variant = with.get("items")
			if not p.kind in Goods.MACHINES or wanted is not Dictionary or wanted.size() > Goods.BENCH:
				return "Nothing to take"
			var gives := {}
			for item: Variant in wanted:
				if item is String and wanted[item] is int:
					var n := Works.take(p, item, wanted[item])
					if n > 0:
						gives[item] = n
			if gives.is_empty():
				return "Somebody else has them"
			base._give.rpc_id(peer, gives)
		"trade_sign", "trade_leave":
			return _sign(peer, p, what == "trade_sign") if p.kind == Goods.SIGN else "That won't work"
		_:
			return "That won't work"
	return ""


## A letter that's answered, or something for the crate it's about.
func _about_order(peer: int, who: Player, what: String, with: Dictionary) -> String:
	var r := orders.order(int(with.get("order", 0)) if with.get("order") is int else 0)
	if who == null or r.is_empty():
		return "That letter is old"
	var why := ""
	if what == "trade_answer":
		if Companies.of(key(peer)) != r.company:
			return "That letter isn't for you"
		why = orders.answer(r, with.get("yes") == true)
	else:
		if not near(who, Orders.crate_at(r.spot) + Vector3.UP * 0.4, Orders.REACH):
			return "Come closer to the crate"
		if peer != 1 and base.power.limited(peer, what, 0.08):
			return "Give it a moment"
		if what == "trade_lid":
			why = orders.lid(r)
		else:
			var got := one_kind(with.get("paid"), int(r.n))
			if got.is_empty():
				return "That doesn't go in"
			why = orders.bring(peer, r, got.keys()[0], got.values()[0])
		if why.is_empty():
			_paws_at.rpc(int(r.id), peer)
	if why.is_empty():
		tell_orders()
	return why


## {item: n} with exactly one kind in it, or {} for anything odd somebody sends.
static func one_kind(paid: Variant, most: int) -> Dictionary:
	if paid is not Dictionary or paid.size() != 1:
		return {}
	var item: Variant = paid.keys()[0]
	if item is not String or paid[item] is not int or paid[item] <= 0 or paid[item] > most:
		return {}
	return {item: paid[item]}


# ------------------------------------------------------------------ the company

func key(peer: int) -> String:
	return FarmStand.key_of(FishingContest.token(peer))


## Whose label this player puts on.
func label_of(peer: int) -> String:
	var code := Companies.of(key(peer))
	return code if code else Goods.PLAIN


## Does one of its signs stand anywhere?
func signs(code: String) -> bool:
	return not _signs(code).is_empty()


func _signs(code: String) -> Array:
	world.neighbours.rooms.index()
	return world.neighbours.rooms.kinds.get(Goods.SIGN, []).filter(func(p: Base.Piece) -> bool: return p.data.get("company", "") == code)


## Has this company built one of those?
func stands(code: String, kind: String) -> bool:
	world.neighbours.rooms.index()
	return world.neighbours.rooms.kinds.get(kind, []).any(func(p: Base.Piece) -> bool: return p.data.get("company", "") == code)


## Why somebody can't build that yet: a company has to have sent something off before it grows.
func not_yet(who: String, kind: String) -> String:
	if not Goods.GROWS.has(kind):
		return ""
	var code := Companies.of(who)
	if code.is_empty():
		return "That's for a company. Put up a sign first"
	var left: int = Goods.GROWS[kind] - int(Companies.row(code).get("orders", 0))
	return "" if left <= 0 else "Send off %s first" % ("one more order" if left == 1 else "%d more orders" % left)


## Is somebody of it here?
func somebody(code: String) -> bool:
	var members: Dictionary = Companies.row(code).get("members", {})
	return world.players.keys().any(func(peer: int) -> bool: return members.has(key(peer)))


## A new sign is for the company one has, or bare.
func fresh_sign(peer: int) -> Dictionary:
	return {"company": Companies.of(key(peer))}


## From the window: a name and a label for the company of this sign.
func write(sign_id: int, name_: String, dots: PackedByteArray) -> void:
	_write.rpc_id(1, sign_id, name_, dots)


@rpc("any_peer", "reliable", "call_local")
func _write(sign_id: int, name_: String, dots: PackedByteArray) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var p := base.piece_of(sign_id, peer)
	var who: Player = world.players.get(peer)
	var me := key(peer)
	var why := Companies.why_not(name_, dots)
	if p == null or p.kind != Goods.SIGN or me.is_empty() or not near(who, p.pos + Vector3.UP * 0.8, REACH + 1.5):
		why = "Come closer to your sign"
	elif base.power.limited(peer, "company", 0.8):
		why = "Give it a moment"
	elif why.is_empty():
		var code: String = p.data.get("company", "")
		if code and not Companies.row(code).get("members", {}).has(me):
			why = "That's the sign of %s" % Companies.title(code)
		elif code.is_empty():
			code = Companies.of(me)
			if code.is_empty() and Companies.list.size() >= Companies.MOST:
				why = "There are too many companies here already"
			elif code.is_empty():
				code = Companies.fresh_code()
				Companies.list[code] = {"name": "", "dots": dots, "version": 0, "members": {me: Net.name_of(peer).left(16)}, "sent": 0, "earned": 0, "day": Clock.day(), "orders": 0}
		if why.is_empty():
			var r: Dictionary = Companies.list[code]
			r.name = Companies.clean(name_)
			r.dots = dots
			r.version = int(r.version) + 1
			p.data["company"] = code
			tell_company(code)
			base._tell(p)
	if why:
		base._refund.rpc_id(peer, {}, why)


func _sign(peer: int, p: Base.Piece, join: bool) -> String:
	var me := key(peer)
	var was := Companies.of(me)
	if me.is_empty():
		return "That won't work"
	if not join:
		if was.is_empty():
			return "You haven't signed anywhere"
		if Companies.row(was).members.size() < 2:
			return "Somebody has to stay"
	else:
		var code: String = p.data.get("company", "")
		if Companies.row(code).is_empty() or code == was:
			return "There's nothing to sign"
		if Companies.row(code).members.size() >= Companies.MEMBERS:
			return "There's no room for another name on it"
		if was and Companies.row(was).members.size() < 2 and int(Companies.row(was).sent) > 0:
			return "You've got a company of your own"
		Companies.list[code].members[me] = Net.name_of(peer).left(16)
		tell_company(code)
	if was:
		Companies.list[was].members.erase(me)
		tell_company(was)
	return ""


# ------------------------------------------------------------------ what everybody hears

func tell_company(code: String) -> void:
	_company.rpc(code, Companies.row(code))


func tell_orders() -> void:
	_orders.rpc(orders.list)


@rpc("authority", "reliable", "call_local")
func _company(code: String, row: Dictionary) -> void:
	var good := Companies.tidy(row)
	if not Goods.code(code) or good.is_empty():
		return
	var was := Companies.row(code)
	Companies.list[code] = good
	if was.is_empty() or was.dots != good.dots or was.members.size() != good.members.size():
		Goods.redraw(code)
	view.company_changed(code)
	crates.stale = true
	OrderMail.sort(self)                 # whoever has just signed gets the letter that's waiting


@rpc("authority", "reliable")
func _all(companies: Dictionary, list: Array) -> void:
	Companies.reset()
	for code: Variant in companies:
		var good := Companies.tidy(companies[code])
		if Goods.code(code) and not good.is_empty():
			Companies.list[code] = good
	_redraw_all()
	_orders(list)


@rpc("authority", "reliable", "call_local")
func _orders(list: Array) -> void:
	if not world.hosting:
		orders.list = list.map(Orders.tidy).filter(func(r: Dictionary) -> bool: return not r.is_empty())
	crates.stale = true
	OrderMail.sort(self)


func _redraw_all() -> void:
	for code: String in Companies.list:
		Goods.redraw(code)
		if view.trade != null:
			view.company_changed(code)
	crates.stale = true


## Whose paws they were, just before everybody hears what they did.
@rpc("authority", "reliable", "call_local")
func _paws_at(id: int, peer: int) -> void:
	crates.by(id, peer)


## The post gull with a letter for this company.
func gull(code: String) -> void:
	for p: Base.Piece in _signs(code).slice(0, 1):
		_gull.rpc(p.id)


@rpc("authority", "reliable", "call_local")
func _gull(id: int) -> void:
	view.gull(id)


## Coins for everybody here who has some coming.
func pay_out() -> void:
	for peer: int in world.players:
		var me := key(peer)
		var coins := int(orders.owed.get(me, 0))
		if coins > 0:
			orders.owed.erase(me)
			_coins.rpc_id(peer, coins)


@rpc("authority", "reliable", "call_local")
func _coins(amount: int) -> void:
	if amount <= 0 or amount > 100000:
		return
	Save.money += amount
	Save.touch()
	Sfx.play("coin", -4.0)
	base.said.emit("$%d for your crate" % amount)
