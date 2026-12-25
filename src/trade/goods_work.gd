class_name GoodsWork
extends RefCounted
## The rules of the machines, kept by the host in the piece's own data:
##
##   work   {raw, n, done, good, all, ...}   what's in, how far it is (0 to 1), and how carefully it was made
##   bench  [6 places]   "" free, "?goods:..." made but without a label yet, "goods:..." finished
##   out    {item: n}    what's finished, for paws and for a basket line
##   plomp  [place, when, whose paw]   the last label that went on, so that everybody sees it
##
## One batch stands on the bench at a time. The next one can be made meanwhile, and waits in the pot
## until there's room: so one stirs and somebody else does the labels.

const BUBBLE := 1.3                 # seconds from one fat bubble in the jam to the next
const BUBBLE_LIVES := 1.15
const POP_REACH := 0.62             # how near the spoon has to come, in radians
const TURNS := 2.0                  # round the pot for each fruit, and one more
const POP_HELPS := 0.05


class Face extends Works.Face:
	func accepts(p: Base.Piece, item: String) -> int:
		return GoodsWork.room(p, item)

	func put(p: Base.Piece, item: String, n: int) -> int:
		return GoodsWork.fill(p, item, n)

	func take(p: Base.Piece, item: String, n: int) -> int:
		var got := super(p, item, n)
		GoodsWork.settle(p)
		return got


static func join() -> void:
	for kind: String in Goods.MACHINES:
		if Goods.PIECES.has(kind):
			Works.join(kind, Face.new())


# ------------------------------------------------------------------ what's in it

static func work(p: Base.Piece) -> Dictionary:
	return p.data.get("work", {})


static func good(p: Base.Piece) -> String:
	return Goods.made_of(p.kind, str(work(p).get("raw", "")))


static func done(p: Base.Piece) -> float:
	return float(work(p).get("done", 0.0))


## How many of a raw thing still go in: always one kind, and only before anybody has begun.
static func room(p: Base.Piece, item: String) -> int:
	if Goods.made_of(p.kind, item).is_empty():
		return 0
	if p.kind == Goods.BARREL and not (bare(p) == 0 and finished(p) == 0 and cleared(p)):
		return 0                         # its jars are the bench too
	var w := work(p)
	if w.is_empty():
		return Goods.MOST
	return Goods.MOST - int(w.n) if w.raw == item and float(w.done) <= 0.0 else 0


static func fill(p: Base.Piece, item: String, n: int) -> int:
	n = mini(n, room(p, item))
	if n <= 0:
		return 0
	if not p.data.has("work"):
		p.data["work"] = {"raw": item, "n": 0, "done": 0.0, "good": 0, "all": 0}
	p.data.work.n = int(p.data.work.n) + n
	return n


static func bench(p: Base.Piece) -> Array:
	var b: Variant = p.data.get("bench")
	return b if b is Array and b.size() == Goods.BENCH else ["", "", "", "", "", ""]


static func cleared(p: Base.Piece) -> bool:
	return bench(p).all(func(one: String) -> bool: return one.is_empty())


static func bare(p: Base.Piece) -> int:
	return bench(p).filter(func(one: String) -> bool: return one.begins_with("?")).size()


static func finished(p: Base.Piece) -> int:
	return Tidy.held(p.data.get("out", {}))


static func stars(p: Base.Piece) -> int:
	var w := work(p)
	var all := maxi(1, int(w.get("all", 0)))
	var share := float(w.get("good", 0)) / all
	return 3 if share >= 0.6 else (2 if share >= 0.25 else 1)


# ------------------------------------------------------------------ making (host)

## Twice a second. True when the others should hear of it.
static func advance(p: Base.Piece) -> bool:
	var changed := settle(p)
	if good(p) == "pickles" and Pickles.rise(p.data.work):
		changed = true
	if done(p) >= 1.0 and cleared(p) and finished(p) <= 0:
		var w := work(p)
		var item := "?" + Goods.id(good(p), w.raw, stars(p))
		var b: Array = []
		for i in Goods.BENCH:
			b.append(item if i < int(w.n) * Goods.EACH else "")
		p.data["bench"] = b
		p.data.erase("work")
		changed = true
	return changed


## Somebody else may have taken from `out`, or put back: the bench follows.
static func settle(p: Base.Piece) -> bool:
	if not p.data.has("bench"):
		return false
	var there: Dictionary = p.data.get("out", {}).duplicate()
	var b := bench(p)
	var changed := false
	for i in b.size():
		var one: String = b[i]
		if one.is_empty() or one.begins_with("?"):
			continue
		if int(there.get(one, 0)) > 0:
			there[one] = int(there[one]) - 1
		else:
			b[i] = ""
			changed = true
	for item: String in there:
		for i in int(there[item]):
			var free := b.find("")
			if free >= 0 and Goods.is_one(item):
				b[free] = item
				changed = true
	p.data["bench"] = b
	return changed


## The next one gets this label. "" when it's on.
static func label(p: Base.Piece, spot: int, company: String) -> String:
	var b := bench(p)
	if spot < 0 or spot >= b.size() or not String(b[spot]).begins_with("?"):
		return "That one has a label"
	var item := Goods.labelled(String(b[spot]).trim_prefix("?"), company)
	b[spot] = item
	p.data["bench"] = b
	var out: Dictionary = p.data.get_or_add("out", {})
	out[item] = int(out.get(item, 0)) + 1
	p.data["plomp"] = [spot, Clock.now]
	return ""


## Which one is next: the first without a label, from the left.
static func next_bare(p: Base.Piece) -> int:
	var b := bench(p)
	for i in b.size():
		if String(b[i]).begins_with("?"):
			return i
	return -1


## What comes back with the piece when it's taken down.
static func add_refund(p: Base.Piece, cost: Dictionary) -> void:
	var w := work(p)
	if not w.is_empty():
		cost[w.raw] = int(cost.get(w.raw, 0)) + int(w.n)
	for one: String in bench(p):
		if one.begins_with("?"):
			var item := one.trim_prefix("?")
			cost[item] = int(cost.get(item, 0)) + 1
	for item: String in p.data.get("out", {}):
		cost[item] = int(cost.get(item, 0)) + int(p.data.out[item])


## An old or a strange save: only what belongs there.
static func tidy(data: Dictionary, kind: String) -> void:
	var w: Variant = data.get("work")
	if w != null and (w is not Dictionary or Goods.made_of(kind, str(w.get("raw", ""))).is_empty()):
		data.erase("work")
	elif w is Dictionary:
		w["n"] = clampi(int(w.get("n", 1)), 1, Goods.MOST)
		w["done"] = clampf(float(w.get("done", 0.0)), 0.0, 1.0)
		w["good"] = maxi(0, int(w.get("good", 0)))
		w["all"] = maxi(0, int(w.get("all", 0)))
		match Goods.made_of(kind, str(w.raw)):
			"pickles": Pickles.tidy(w)
			"candle": Candles.tidy(w)
	for paws: String in ["spoons", "dips", "push", "plomp"]:
		data.erase(paws)                 # whoever that was, they've let go
	var b: Variant = data.get("bench")
	if b != null:
		if b is not Array or b.size() != Goods.BENCH:
			data.erase("bench")
		else:
			for i in b.size():
				if b[i] is not String or not String(b[i]).is_empty() and Goods.read(String(b[i]).trim_prefix("?")).is_empty():
					b[i] = ""
				else:
					Goods.learn(String(b[i]).trim_prefix("?"))
	if data.get("out") is Dictionary:
		for item: Variant in data.out.keys():
			if not Goods.learn(item) or int(data.out[item]) <= 0:
				data.out.erase(item)
	elif data.has("out"):
		data.erase("out")


# ------------------------------------------------------------------ one move of the paws (host)

## `what` they did, `value` how. Gives true when it counted. `mem` is what the host remembers of
## these paws from one move to the next.
static func beat(p: Base.Piece, what: String, value: float, mem: Dictionary, now: float) -> bool:
	var w := work(p)
	if w.is_empty() or float(w.done) >= 1.0 or not is_finite(value):
		return false
	match what:
		"stir":
			return good(p) == "jam" and _stir(p, w, value, mem, now)
		"pop":
			return good(p) == "jam" and _pop(p, w, int(value), mem, now)
		"push":
			return good(p) == "pickles" and Pickles.push(w, int(value))
		"dip", "lift":
			return good(p) == "candle" and Candles.dip(p, w, what == "dip", mem, now)
	return false


static func _stir(p: Base.Piece, w: Dictionary, phase: float, mem: Dictionary, now: float) -> bool:
	if absf(phase) > PI + 0.01:
		return false
	var step := 0.0
	if mem.get("id") == p.id and now - float(mem.get("at", -9.0)) <= 0.8:
		step = absf(wrapf(phase - float(mem.phase), -PI, PI))
	mem.merge({"id": p.id, "at": now, "phase": phase}, true)
	if step >= 0.10 and step <= 2.5:
		w.done = minf(1.0, float(w.done) + step / (TAU * (TURNS * int(w.n) + 1.0)))
		var k := bubble_now()
		if int(w.get("slot", -1)) != k:
			w["slot"] = k
			w.all = int(w.all) + 1
	return true


## The fat bubbles come at the same moment and in the same place for everybody.
static func bubble_now() -> int:
	return floori(Clock.now / BUBBLE)


static func bubble_angle(p: Base.Piece, k: int) -> float:
	return fposmod(float(absi(hash(p.id * 7919 + k)) % 6283) * 0.001, TAU) - PI


static func _pop(p: Base.Piece, w: Dictionary, k: int, mem: Dictionary, now: float) -> bool:
	if absi(k - bubble_now()) > 1 or int(w.get("popped", -1)) >= k or now - float(mem.get("at", -9.0)) > 0.8 or mem.get("id") != p.id:
		return false
	w["popped"] = k
	w.good = int(w.good) + 1
	w.all = maxi(int(w.all), int(w.good))
	w.done = minf(1.0, float(w.done) + POP_HELPS)
	return true
