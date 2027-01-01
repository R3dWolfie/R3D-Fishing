class_name FarmBoxes
extends Node3D
## The packing table on the host: who orders, what goes into the box and what it brings. Cards come while somebody
## is in the world, wait a few days and go again, and nobody minds. What's packed is paid when it's fetched, into
## the tin, to whoever put something in.

const REACH := 3.8
const ASK_FRAMES := 8
const WHATS := ["box_put", "box_out", "box_shut", "box_next", "box_tin"]
const FETCH := Vector2(14.0, 26.0)   # seconds until somebody comes for a closed one
const NEWS := 30.0

var world: World
var view_ := BoxView.new()
var hands := BoxHands.new()
var _asked := {}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "Boxes"


func _ready() -> void:
	view_.boxes = self
	hands.boxes = self
	add_child(view_)
	_rng.randomize()
	Net.left.connect(func(peer: int, _who: String) -> void: _asked.erase(peer))


func reset() -> void:
	_asked.clear()
	hands.reset()


func table() -> Base.Piece:
	world.neighbours.rooms.index()
	var list: Array = world.neighbours.rooms.kinds.get(FieldData.TABLE, [])
	return list[0] if not list.is_empty() else null


func view(delta: float) -> void:
	var p := table()
	if p != null:
		view_.step(p, delta)


static func why_keep(p: Base.Piece) -> String:
	if not p.data.get("tin", {}).is_empty():
		return "Take the coins out of the tin first"
	return "Somebody comes for that box first" if not p.data.get("shut", []).is_empty() else ""


# ------------------------------------------------------------------ cards

## Something was picked. It counts as fresh until the day is over, as often as it was picked.
func picked(got: Dictionary) -> void:
	var p := table()
	if p == null:
		return
	var list: Dictionary = p.data.get_or_add("picked", {})
	for item: String in list.keys():
		if int(list[item][0]) != Clock.day():
			list.erase(item)
	for item: String in got:
		if BoxData.goes_stale(item):
			list[item] = [Clock.day(), int(list.get(item, [0, 0])[1]) + int(got[item])]


func tick(_delta: float) -> void:
	var p := table()
	if p == null:
		return
	if not p.data.has("cards"):
		p.data.merge(BoxData.fresh_table())
	var d := p.data
	var now := Clock.now / Clock.DAY
	var changed := false
	if int(d.get("today", {}).get("day", 0)) != Clock.day():
		d["today"] = {"day": Clock.day(), "n": 0, "sum": 0}
		# An old card comes down. The one that's being packed stays.
		for c: Dictionary in d.cards.duplicate():
			if Clock.day() - int(c.day) > BoxData.DAYS and not (c == d.cards[0] and not d.box.is_empty()):
				d.cards.erase(c)
				if d.folk.has(c.who):
					d.folk[c.who].next = now + BoxData.AGAIN
		changed = true
	for s: Dictionary in d.shut.duplicate():
		if Clock.now >= float(s.goes) or Clock.now < float(s.at) - 5.0:
			_fetched(p, s)
			changed = true
	if not world.players.is_empty() and d.cards.size() < BoxData.CARDS:
		if not d.has("next") or float(d.next) > now + BoxData.GAP.y + 0.1:
			d["next"] = now + 0.012                   # the first one doesn't let you wait
		if now >= float(d.next):
			d["next"] = now + _rng.randf_range(BoxData.GAP.x, BoxData.GAP.y)
			changed = _new_card(p) or changed
	if changed:
		world.base._tell(p)


## Somebody orders: whoever knows your boxes and has run out, else somebody new.
func _new_card(p: Base.Piece) -> bool:
	var d := p.data
	var now := Clock.now / Clock.DAY
	var busy: Array = d.cards.map(func(c: Dictionary) -> String: return c.who) + d.shut.map(func(s: Dictionary) -> String: return s.who)
	var who := ""
	for one: String in d.folk:
		if not one in busy and float(d.folk[one].next) <= now and (who.is_empty() or float(d.folk[one].next) < float(d.folk[who].next)):
			who = one
	var reg := not who.is_empty()
	if not reg:
		var met := world.isles.met()
		var able: Array = CafePeople.everyone().filter(func(one: String) -> bool:
			return not one in busy and not d.folk.has(one) and one != str(d.get("last", "")) and (not CafePeople.ISLANDERS.has(one) or one in met))
		if able.is_empty():
			return false
		who = able[_rng.randi() % able.size()]
	d["last"] = who
	d["serial"] = int(d.get("serial", 0)) + 1
	d.cards.append({"id": d.serial, "who": who, "asks": wishes(d, int(d.serial)), "day": Clock.day(), "reg": reg})
	_news.rpc("%s would like a farm box%s: %s" % [CafePeople.name_of(who), " again" if reg else "", BoxData.list_words(d.cards[-1].asks)], p.pos)
	return true


## Three wishes: mostly what grows here already, and things everybody can get seeds for.
func wishes(d: Dictionary, n: int) -> Array:
	var able := BoxData.EVER.duplicate()
	for idea: String in BoxData.MORE:
		if Ideas.bought.has(idea):
			able.append_array(BoxData.MORE[idea])
	if n > 2:
		able.append_array(["fruit", "green"])
	var here := {}
	for item: String in d.get("picked", {}):
		here[item] = true
	for kind: String in ["planter", "greenhouse", FieldData.ROW]:
		for bed: Base.Piece in world.neighbours.rooms.kinds.get(kind, []):
			for plot: Dictionary in bed.data.get("plots", []):
				if plot.has("crop"):
					here[plot.crop] = true
	var out: Array = []
	while out.size() < (2 if n <= 1 else 3) and not able.is_empty():
		var grown: Array = able.filter(func(what: String) -> bool: return here.has(what))
		var from := grown if not grown.is_empty() and _rng.randf() < 0.65 else able
		var what: String = from[_rng.randi() % from.size()]
		able.erase(what)
		out.append([what, 1 if what in ["jar", "honey", "pumpkin", "melon", "flower"] else 1 + _rng.randi() % 2])
	return out


# ------------------------------------------------------------------ what players do

func request(peer: int, p: Base.Piece, who: Player, what: String, with: Dictionary) -> void:
	var receipt: Variant = with.get("receipt", 0)
	var why := "It's gone" if p == null or p.kind != FieldData.TABLE or not what in WHATS else _request(peer, p, who, what, with)
	if receipt is int and int(receipt) > 0:
		world.base._use_answer.rpc_id(peer, receipt, why)
	elif not why.is_empty():
		world.base._refund.rpc_id(peer, {}, why)


func _request(peer: int, p: Base.Piece, who: Player, what: String, with: Dictionary) -> String:
	if who == null or who.asleep or who.frozen or not who.eye().is_finite():
		return "That won't work"
	if who.eye().distance_to(p.pos + Vector3.UP * 0.75) > REACH + (0.3 if not who.local else 0.0):
		return "Move closer"
	var frame := Engine.get_physics_frames()
	if frame < int(_asked.get(peer, -100)) + ASK_FRAMES:
		return "One thing at a time"
	_asked[peer] = frame
	var key := FarmStand.key_of(FishingContest.token(peer))
	if key.is_empty():
		return "That won't work"
	if not p.data.has("cards"):
		p.data.merge(BoxData.fresh_table())
	var why := ""
	match what:
		"box_put": why = _put(p, key, with)
		"box_out": why = _out(peer, p, with)
		"box_shut": why = _shut(p)
		"box_next":
			if p.data.cards.size() > 1:
				p.data.cards.append(p.data.cards.pop_front())
		"box_tin":
			var coins := int(p.data.tin.get(key, 0))
			if coins <= 0:
				return "There's nothing of yours in the tin"
			p.data.tin.erase(key)
			world.fields._coins.rpc_id(peer, coins, "for your boxes")
	if why.is_empty():
		world.base._tell(p)
	return why


func _put(p: Base.Piece, key: String, with: Dictionary) -> String:
	var item: Variant = with.get("item")
	if item is not String or item.length() > 80 or not BoxData.takes(item):
		return "Only what grows, and jars and eggs"
	if not (with.get("x") is float and with.get("z") is float and with.get("r") is float) or not is_finite(with.x) or not is_finite(with.z) or not is_finite(with.r):
		return "That won't work"
	var box: Array = p.data.box
	if p.data.cards.is_empty():
		return "Nobody has asked for a box yet"
	if box.size() >= BoxData.MOST:
		return "The box is full. Close the lid"
	var at := BoxData.hold(item, with.x, with.z)
	var y := BoxData.lie(box, item, at.x, at.y)
	if not is_finite(y):
		return "It's too high there. Find it another place"
	var fresh := false
	var list: Dictionary = p.data.get("picked", {})
	if list.has(item) and int(list[item][0]) == Clock.day() and int(list[item][1]) > 0:
		list[item][1] = int(list[item][1]) - 1
		fresh = true
	box.append({"i": item, "x": at.x, "z": at.y, "y": y, "r": fposmod(with.r, TAU), "by": key, "f": fresh})
	return ""


## Out again, into the pack of whoever asks. Only what nothing lies on.
func _out(peer: int, p: Base.Piece, with: Dictionary) -> String:
	var n: Variant = with.get("n")
	var box: Array = p.data.box
	if n is not int or n < 0 or n >= box.size() or str(with.get("item")) != box[n].i:
		return "It's gone"
	if under(box, n):
		return "Something lies on top of it"
	var t: Dictionary = box[n]
	if peer == 1 and not Save.room_for({t.i: 1}):
		return "Your pack is full"
	box.remove_at(n)
	if t.f:
		picked({t.i: 1})
	world.base._give.rpc_id(peer, {t.i: 1})
	return ""


static func under(box: Array, n: int) -> bool:
	var t: Dictionary = box[n]
	return box.any(func(o: Dictionary) -> bool: return o.y > t.y + 0.02 and Vector2(o.x - t.x, o.z - t.z).length() < (BoxData.wide(o.i) + BoxData.wide(t.i)) * 0.34)


func _shut(p: Base.Piece) -> String:
	var d := p.data
	if d.cards.is_empty() or d.box.size() < BoxData.LEAST:
		return "Put at least %d things in first" % BoxData.LEAST
	if d.shut.size() >= BoxData.SHUT:
		return "Somebody has to fetch the others first"
	var card: Dictionary = d.cards.pop_front()
	var pay := BoxData.worth(card, d.box)
	var way := "walk" if not CafePeople.ISLANDERS.has(card.who) and not world.neighbours.homes.values().any(func(h: Dictionary) -> bool: return h.who == card.who) and BoxView.way_in(world, p).is_finite() else "post"
	d.shut.append({"who": card.who, "look": d.box.map(func(t: Dictionary) -> String: return t.i), "pays": BoxData.shares(d.box, pay.sum), "at": Clock.now, "goes": Clock.now + _rng.randf_range(FETCH.x, FETCH.y),
		"way": way, "all": 2 if pay.met == card.asks.size() else (1 if pay.met > 0 and pay.met >= card.asks.size() - 1 else 0), "n": d.box.size(), "reg": card.reg})
	d.box = []
	return ""


## It's on its way, and the coins are in the tin.
func _fetched(p: Base.Piece, s: Dictionary) -> void:
	var d := p.data
	d.shut.erase(s)
	var sum := 0
	for key: String in s.pays:
		d.tin[key] = int(d.tin.get(key, 0)) + int(s.pays[key])
		sum += int(s.pays[key])
	d["sent"] = [Clock.now, s.who, s.way, int(s.n)]
	d["done"] = int(d.get("done", 0)) + 1
	d.today.n = int(d.today.get("n", 0)) + 1
	d.today.sum = int(d.today.get("sum", 0)) + sum
	var lines: Array = BoxData.THANKS[["few", "most", "all"][clampi(int(s.all), 0, 2)]]
	if d.folk.has(s.who):
		d.folk[s.who].n = int(d.folk[s.who].n) + 1
		d.folk[s.who].next = Clock.now / Clock.DAY + BoxData.AGAIN
		if int(s.all) == 2:
			lines = BoxData.THANKS.again
	elif int(s.all) > 0 and d.folk.size() < BoxData.REGULARS:
		d.folk[s.who] = {"n": 1, "next": Clock.now / Clock.DAY + BoxData.AGAIN}
	d["note"] = {"who": s.who, "words": lines[int(d.done) % lines.size()]}
	var name_ := CafePeople.name_of(s.who)
	_news.rpc(("%s came for the box. $%d is in the tin" if s.way == "walk" else "The gull took %s's box. $%d is in the tin").replace("%d", str(sum)).replace("%s", name_), p.pos)


@rpc("authority", "reliable", "call_local")
func _news(words: String, at: Vector3) -> void:
	if world.me != null and world.me.eye().distance_to(at) < NEWS * 4.0:
		world.base.tidy.said_away.emit(words)
