class_name Orders
extends RefCounted
## Letters that order something, the crates on the pier, and what the market boat takes along. The host
## keeps it all; everybody has the same list and draws from it.
##
##   {id, kind, company, raw, n, got {item: n}, by {key: [how many, coins]}, state, day, until, spot, at}
##   state: asked (a letter came), open (a crate stands on the pier), full (its lid still leans beside it),
##          packed, aboard (it's on the boat), done (they have it, and wrote back)
##
## Nothing runs out. A wish for a day brings a little more in time, and a joke when it's late.

const BUSY := ["asked", "open", "full", "packed"]
const FIRST_AFTER := 5.0             # seconds after a sign has a label
const GAP := Vector2(70.0, 130.0)    # and between one that went off and the next letter
const AT_ONCE := 2                   # with a workshop, and then letters come faster too
const FASTER := 0.5
const KEPT := 12                     # finished ones that stay in the list, for whoever comes back later
const BACK_AFTER := 45.0             # seconds until they write that it arrived
const IN_TIME := 0.5                 # and on top of the bonus, for the day they wished for
const CRATES := [Vector3(1.06, 0, -36.75), Vector3(1.06, 0, -40.35)]    # on the pier, by both ends of the market boat
const LOADS := 3.4                   # seconds Basil needs for one
const REACH := 3.9

var trade: Trade
var list: Array = []
var owed := {}                       # key -> coins for somebody who wasn't there
var _next := 1
var _wait := {}                      # company -> when its next letter may come
var _done := {}                      # company -> kinds it has done, the oldest first
var _left := 1.0


func reset() -> void:
	list = []
	owed = {}
	_next = 1
	_wait = {}
	_done = {}


func save_state() -> Dictionary:
	return {"list": list.duplicate(true), "owed": owed.duplicate(), "next": _next, "done": _done.duplicate(true)}


func load_state(data: Variant) -> void:
	reset()
	if data is not Dictionary:
		return
	_next = maxi(1, int(data.get("next", 1)))
	for r: Variant in data.get("list", []) if data.get("list") is Array else []:
		var good := tidy(r)
		if not good.is_empty():
			list.append(good)
	if data.get("owed") is Dictionary:
		for key: Variant in data.owed:
			if key is String:
				owed[key] = maxi(0, int(data.owed[key]))
	if data.get("done") is Dictionary:
		for code: Variant in data.done:
			if Companies.list.has(code) and data.done[code] is Array:
				_done[code] = Array(data.done[code]).filter(func(k: Variant) -> bool: return k is String)
				Companies.list[code]["orders"] = done_by(code)


static func tidy(r: Variant) -> Dictionary:
	if r is not Dictionary or OrderLetters.spec(str(r.get("kind", ""))).is_empty() or not Companies.list.has(str(r.get("company", ""))) or not str(r.get("state", "")) in ["asked", "open", "full", "packed", "aboard", "done"]:
		return {}
	var got := {}
	if r.get("got") is Dictionary:
		for item: Variant in r.got:
			if Goods.learn(item):
				got[item] = maxi(1, int(r.got[item]))
	var by := {}
	if r.get("by") is Dictionary:
		for key: Variant in r.by:
			if key is String and r.by[key] is Array and r.by[key].size() == 2:
				by[key] = [int(r.by[key][0]), int(r.by[key][1])]
	return {"id": int(r.get("id", 0)), "kind": str(r.kind), "company": str(r.company), "raw": str(r.get("raw", "")), "n": int(OrderLetters.spec(r.kind).n), "got": got, "by": by,
		"state": str(r.state), "day": int(r.get("day", 0)), "until": int(r.get("until", 0)), "spot": clampi(int(r.get("spot", 0)), 0, CRATES.size() - 1), "at": float(r.get("at", 0.0)), "late": bool(r.get("late", false))}


# ------------------------------------------------------------------ reading

func order(id: int) -> Dictionary:
	for r: Dictionary in list:
		if int(r.id) == id:
			return r
	return {}


static func filled(r: Dictionary) -> int:
	return Tidy.held(r.get("got", {}))


func of(company: String, states: Array) -> Array:
	return list.filter(func(r: Dictionary) -> bool: return r.company == company and r.state in states)


func done_by(company: String) -> int:
	return _done.get(company, []).size()


static func crate_at(spot: int) -> Vector3:
	return CRATES[spot] + Vector3.UP * Scenery.DECK


## Would this go in? "" when it does, else why not.
static func why_not(r: Dictionary, item: String) -> String:
	var it := Goods.read(item)
	var spec := OrderLetters.spec(r.kind)
	if it.is_empty() or it.good != spec.good:
		return "This is for %s" % OrderLetters.wants(r.kind, r.raw)
	if it.company != Goods.PLAIN and it.company != r.company:
		return "That has %s's label on it" % Companies.title(it.company)
	var raw: String = spec.get("raw", r.raw if spec.get("same", false) else "")
	if not raw.is_empty() and it.raw != raw:
		return "They all have to be %s" % Goods.word(raw)
	return "" if filled(r) < int(r.n) else "It's full"


# ------------------------------------------------------------------ the host

func tick(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = 1.0
	for code: String in Companies.list:
		_think(code)
	for r: Dictionary in list:
		if r.state == "aboard" and (Clock.now - float(r.at) > BACK_AFTER or Clock.now < float(r.at) - LOADS * 3.0):
			_arrive(r)


## Time for another letter?
func _think(code: String) -> void:
	if not trade.signs(code) or of(code, BUSY).size() >= (AT_ONCE if trade.stands(code, Goods.WORKSHOP) else 1) or not of(code, ["asked"]).is_empty():
		return
	if not _wait.has(code):
		_wait[code] = Clock.now + (FIRST_AFTER if done_by(code) == 0 else GAP.x)
	if Clock.now < float(_wait[code]) and Clock.now > float(_wait[code]) - GAP.y * 2.0 or Clock.is_night() or not trade.somebody(code):
		return
	var kind := next_kind(code)
	if kind.is_empty():
		return
	_wait[code] = Clock.now + _gap(code)
	list.append({"id": _next, "kind": kind, "company": code, "raw": "", "n": int(OrderLetters.LIST[kind].n), "got": {}, "by": {}, "state": "asked", "day": Clock.day(), "until": 0, "spot": 0, "at": Clock.now, "late": false})
	_next += 1
	trade.tell_orders()
	trade.gull(code)


func _gap(code: String) -> float:
	return randf_range(GAP.x, GAP.y) * (FASTER if trade.stands(code, Goods.WORKSHOP) else 1.0)


## The next in line they've earned, then again from the middle, never one that's still open.
func next_kind(code: String) -> String:
	var had: Array = _done.get(code, [])
	var busy: Array = of(code, BUSY + ["aboard"]).map(func(r: Dictionary) -> String: return r.kind)
	var able: Array = OrderLetters.LIST.keys().filter(func(k: String) -> bool: return int(OrderLetters.LIST[k].from) <= had.size() and not k in busy and (not OrderLetters.LIST[k].has("needs") or trade.stands(code, OrderLetters.LIST[k].needs)))
	var fresh: Array = able.filter(func(k: String) -> bool: return not k in had)
	if not fresh.is_empty():
		return fresh[0]
	able = able.filter(func(k: String) -> bool: return not k in had.slice(-3))
	return able[randi() % able.size()] if not able.is_empty() else ""


func answer(r: Dictionary, yes: bool) -> String:
	if r.is_empty() or r.state != "asked":
		return "That letter is old"
	if not yes:
		_wait[r.company] = Clock.now + _gap(r.company)
		list.erase(r)
		return ""
	var spot := 0
	for i in CRATES.size():
		if not list.any(func(o: Dictionary) -> bool: return o.state in ["open", "full", "packed"] and int(o.spot) == i):
			spot = i
			break
		if i == CRATES.size() - 1:
			return "There's no room for another crate on the pier"
	r.state = "open"
	r.spot = spot
	r.at = Clock.now
	var days := int(OrderLetters.spec(r.kind).get("days", 0))
	r.until = Clock.day() + days if days > 0 else 0
	return ""


## Things out of a pack into a crate. "" when they're in.
func bring(peer: int, r: Dictionary, item: String, n: int) -> String:
	if r.is_empty() or r.state != "open":
		return "That crate is gone"
	var why := why_not(r, item)
	if why:
		return why
	if n > int(r.n) - filled(r):
		return "That's more than they want"
	Goods.learn(item)
	if OrderLetters.spec(r.kind).get("same", false) and r.raw.is_empty():
		r.raw = Goods.read(item).raw
	r.got[item] = int(r.got.get(item, 0)) + n
	var key := trade.key(peer)
	var had: Array = r.by.get(key, [0, 0])
	r.by[key] = [int(had[0]) + n, int(had[1]) + Goods.price_of(item) * n]
	if filled(r) >= int(r.n):
		r.state = "full"
		r.at = Clock.now
	return ""


## Somebody pushes the lid on.
func lid(r: Dictionary) -> String:
	if r.is_empty() or r.state != "full":
		return "It has a lid"
	r.state = "packed"
	r.at = Clock.now
	return ""


## Is there something for the market boat to fetch?
func waiting() -> Array:
	return list.filter(func(r: Dictionary) -> bool: return r.state == "packed" and Clock.now - float(r.at) > 1.2)


## The market boat lies at the pier and takes what's full.
func take_along() -> bool:
	var some := waiting()
	for i in some.size():
		var r: Dictionary = some[i]
		r.state = "aboard"
		r.at = Clock.now + LOADS * i                # he has only two paws
		r.late = int(r.until) > 0 and Clock.day() > int(r.until)
		pay(r)
		for item: String in r.got:
			OwnRaw.sold(trade.base, Goods.read(item).get("raw", ""), int(r.got[item]))
		_done.get_or_add(r.company, []).append(r.kind)
		_wait[r.company] = Clock.now + (BACK_AFTER + _gap(r.company) if not trade.stands(r.company, Goods.WORKSHOP) else _gap(r.company))
		var c := Companies.row(r.company)
		c.sent = int(c.sent) + int(r.n)
		c["orders"] = done_by(r.company)
		trade.tell_company(r.company)
	if not some.is_empty():
		trade.tell_orders()
	return not some.is_empty()


## Coins for whoever put something in, by what it was, and the bonus in equal parts.
func pay(r: Dictionary) -> void:
	var spec := OrderLetters.spec(r.kind)
	var extra := int(spec.get("bonus", 0))
	if int(r.until) > 0 and not r.late:
		extra += roundi(extra * IN_TIME)
	for key: String in r.by:
		var coins := int(r.by[key][1]) + ceili(float(extra) / r.by.size())
		owed[key] = int(owed.get(key, 0)) + coins
		var c := Companies.row(r.company)
		c.earned = int(c.earned) + coins
	trade.pay_out()


func _arrive(r: Dictionary) -> void:
	r.state = "done"
	r.at = Clock.now
	var old: Array = list.filter(func(o: Dictionary) -> bool: return o.state == "done")
	while old.size() > KEPT:
		list.erase(old.pop_front())
	trade.tell_orders()
	trade.gull(r.company)
