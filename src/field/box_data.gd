class_name BoxData
extends RefCounted
## What goes in a farm box, what people ask for and what one is worth.
## Everything is kept with the packing table:
##
##   data.cards   [{id, who, asks [[what, n], ...], day, reg}]      the first one is the box on the table
##   data.box     [{i item, x, z, y, r, by key, f fresh}]           what lies in it, where somebody put it
##   data.shut    [{who, look [items], pays {key: coins}, at, goes, way, all, n}]      closed, somebody comes for it
##   data.folk    {who: {n boxes, next day}}      people who order again
##   data.tin     {key: coins}
##   data.sent    [when, who, way, n]     the last one that was fetched, for everybody's eyes
##   data.note    {who, words}
##   data.picked  {item: [day, n]}        what was picked today and isn't in a box yet
##   data.today   {day, n, sum},  data.done boxes so far,  data.next when the next card may come, in days

const MOST := 12                     # things in one box
const LEAST := 5                     # fewer isn't a box
const FULL := 10
const CARDS := 3
const REGULARS := 4
const SHUT := 2
const DAYS := 3                      # so long a card waits, then they ask somebody else, and nobody minds
const AGAIN := 2.0                   # days until somebody orders again
const GAP := Vector2(0.40, 0.56)     # days between two new cards
const SIZE := Vector2(0.37, 0.25)    # half of the inside
const HIGH := 0.34                   # so high things may lie

const PACKED := 20                   # for the box and the work
const ASKED := 9                     # for each thing they asked for
const ALL := 12                      # and when it's all of them
const KINDS := 3                     # for each kind after the third, five at most
const WHOLE := 14                    # for a full one
const FRESH := 0.9                   # for each thing picked today
const REGULAR := 1.1
const DEAREST := 12                  # nothing in it counts for more than this
const SAME := 3                      # so many of a kind count in full

## [words for one, words for many, what it is] of what people may ask for besides a crop by name.
const SORTS := {
	"fruit": ["something sweet", "sweet things"], "jar": ["a jar of something", "jars of something"], "flower": ["a flower for the table", "flowers"],
	"honey": ["a jar of honey", "jars of honey"], "green": ["something green", "green things"],
}
const FRUIT := ["apple", "cherry", "lemon", "melon", "coconut"]
const GREEN := ["pea", "kale", "sweetcorn"]
const EVER := ["potato", "carrot", "tomato", "radish", "pea", "kale", "sweetcorn", "pumpkin", "melon"]      # seeds for these are always to be had
const MORE := {"orchard": ["apple", "cherry", "lemon"], "ducks": ["egg"], "bees": ["honey"], "company": ["jar"], "flowers": ["flower"]}
const ONE := {"potato": "a potato", "carrot": "a carrot", "tomato": "a tomato", "radish": "radishes", "pea": "peas", "kale": "kale", "sweetcorn": "sweetcorn", "pumpkin": "a pumpkin", "melon": "a melon", "apple": "an apple", "cherry": "cherries", "lemon": "a lemon", "egg": "an egg"}
const MANY := {"potato": "potatoes", "carrot": "carrots", "tomato": "tomatoes", "radish": "radishes", "pea": "handfuls of peas", "kale": "heads of kale", "sweetcorn": "cobs of corn", "pumpkin": "pumpkins", "melon": "melons", "apple": "apples", "cherry": "bunches of cherries", "lemon": "lemons", "egg": "eggs"}

## How big things lie in the box, longest side. What isn't here is 0.17.
const BIG := {"pumpkin": 0.27, "melon": 0.25, "kale": 0.23, "sweetcorn": 0.23, "egg": 0.10, "cherry": 0.14, "pea": 0.17, "radish": 0.17, "coconut": 0.19}

const THANKS := {
	"all": ["It all fits in my soup pot. Same again, please.", "I ate the best one on the way home.", "You remembered every single thing.", "The neighbours looked in. I closed the lid.", "My shelf is full and I'm in a good mood."],
	"most": ["Nearly everything. I'll make something else of it.", "I had to think about supper, and it was good.", "Nice and heavy. Thank you."],
	"few": ["Not what I wrote, and I ate it anyway.", "I think that was somebody else's list. It was tasty.", "Now I know what else you grow."],
	"again": ["I kept the box. My socks live in it now.", "It's the best day when your box comes.", "I've told my sister. She wants one too."],
}


# ------------------------------------------------------------------ what goes in

static func takes(item: String) -> bool:
	return not sort_of(item).is_empty()


## "crop", "fruit", "egg", "honey", "jar", "flower", "own", or "" for what doesn't belong in a box.
static func sort_of(item: String) -> String:
	if item.begins_with("seed_") or item.begins_with("sapling_"):
		return ""
	if OwnPlants.is_item(item):
		return "own" if OwnPlants.learn(item) and not item.begins_with(OwnPlants.SEED) else ""
	if Goods.is_one(item):
		return "jar" if Goods.learn(item) and Goods.read(item).good != "candle" else ""
	if Honey.is_honey(item):
		return "honey"
	if item == "egg":
		return "egg"
	if item in Items.FLOWERS:
		return "flower"
	if item in FRUIT:
		return "fruit"
	for id: String in Items.CROPS:
		if Items.CROPS[id].gives.has(item) and Items.LIST.get(item, {}).has("food"):
			return "crop"
	return ""


## Does this thing count for what they asked?
static func meets(item: String, what: String) -> bool:
	match what:
		"fruit": return item in FRUIT or sort_of(item) == "honey"
		"jar": return Goods.is_one(item)
		"flower": return item in Items.FLOWERS
		"honey": return Honey.is_honey(item)
		"green": return item in GREEN
	return item == what


static func ask_words(ask: Array) -> String:
	var n := int(ask[1])
	if SORTS.has(ask[0]):
		return SORTS[ask[0]][0] if n == 1 else "%d %s" % [n, SORTS[ask[0]][1]]
	return ONE.get(ask[0], Items.name_of(ask[0]).to_lower()) if n == 1 else "%d %s" % [n, MANY.get(ask[0], Items.name_of(ask[0]).to_lower())]


static func list_words(asks: Array) -> String:
	var words: Array = asks.map(ask_words)
	return words[0] if words.size() == 1 else ", ".join(PackedStringArray(words.slice(0, -1))) + " and " + str(words[-1])


## What of a card isn't in the box yet: [[what, n], ...]. One thing counts for one wish only.
static func missing(card: Dictionary, box: Array) -> Array:
	var free: Array = box.map(func(t: Dictionary) -> String: return t.i)
	var out: Array = []
	var asks: Array = card.get("asks", []).duplicate()
	asks.sort_custom(func(a: Array, b: Array) -> bool: return not SORTS.has(a[0]) and SORTS.has(b[0]))      # the ones with a name first
	for ask: Array in asks:
		var left := int(ask[1])
		for i in range(free.size() - 1, -1, -1):
			if left > 0 and meets(free[i], ask[0]):
				free.remove_at(i)
				left -= 1
		if left > 0:
			out.append([ask[0], left])
	return out


# ------------------------------------------------------------------ what it's worth

static func value(item: String) -> int:
	return mini(DEAREST, int(Items.SEED_PRICES[item]) if Items.SEED_PRICES.has(item) else FarmStand.price_of(item))


static func kinds(box: Array) -> int:
	var seen := {}
	for t: Dictionary in box:
		seen[t.i] = true
	return seen.size()


static func goes_stale(item: String) -> bool:
	return sort_of(item) in ["crop", "fruit", "own", "flower"]


## {goods, extra, sum, met}
static func worth(card: Dictionary, box: Array) -> Dictionary:
	var goods := 0.0
	var n := {}
	var fresh := 0
	for t: Dictionary in box:
		n[t.i] = int(n.get(t.i, 0)) + 1
		goods += value(t.i) * (1.0 if n[t.i] <= SAME else 0.5)
		fresh += int(t.get("f", false))
	var asks: Array = card.get("asks", [])
	var left := missing(card, box).size()
	var extra := float(PACKED + ASKED * (asks.size() - left) + (ALL if left == 0 else 0))
	extra += KINDS * clampi(kinds(box) - 3, 0, 5) + (WHOLE if box.size() >= FULL else 0) + FRESH * fresh
	if card.get("reg", false):
		extra *= REGULAR
	return {"goods": roundi(goods), "extra": roundi(extra), "sum": roundi(goods + extra), "met": asks.size() - left}


## Who gets how much: whoever put more into it gets more.
static func shares(box: Array, sum: int) -> Dictionary:
	var parts := {}
	for t: Dictionary in box:
		parts[t.by] = int(parts.get(t.by, 0)) + 1
	var out := {}
	var left := sum
	var keys := parts.keys()
	keys.sort()
	for i in keys.size():
		var coins := left if i == keys.size() - 1 else int(sum * int(parts[keys[i]]) / box.size())
		out[keys[i]] = coins
		left -= coins
	return out


# ------------------------------------------------------------------ where things lie

static func wide(item: String) -> float:
	return float(BIG.get(item, 0.145 if Goods.is_one(item) or Honey.is_honey(item) else 0.17))


## How high something comes to lie there, INF when there's no room over what's under it already.
static func lie(box: Array, item: String, x: float, z: float) -> float:
	var y := 0.0
	var mine := wide(item)
	for t: Dictionary in box:
		var gap := Vector2(t.x - x, t.z - z).length()
		var touch := (mine + wide(t.i)) * 0.5 * 0.72
		if gap < touch:
			# The further off its middle, the further down its side this one comes.
			y = maxf(y, float(t.y) + wide(t.i) * 0.62 * sqrt(1.0 - (gap / touch) ** 2 * 0.75))
	return y if y + mine * 0.6 <= HIGH else INF


static func hold(item: String, x: float, z: float) -> Vector2:
	var r := wide(item) * 0.42
	return Vector2(clampf(x, -SIZE.x + r, SIZE.x - r), clampf(z, -SIZE.y + r, SIZE.y - r))


# ------------------------------------------------------------------ only what belongs there, whatever a save says

static func fresh_table() -> Dictionary:
	return {"cards": [], "box": [], "shut": [], "folk": {}, "tin": {}}


static func tidy(d: Dictionary) -> void:
	var cards: Array = []
	for c: Variant in d.cards if d.get("cards") is Array else []:
		if c is Dictionary and CafePeople.known(str(c.get("who", ""))) and c.get("asks") is Array and not c.asks.is_empty() and cards.size() < CARDS:
			var asks: Array = c.asks.filter(func(a: Variant) -> bool: return a is Array and a.size() == 2 and a[0] is String and (SORTS.has(a[0]) or Items.LIST.has(a[0])) and (a[1] is int or a[1] is float))
			if not asks.is_empty():
				cards.append({"id": int(c.get("id", 0)), "who": str(c.who), "asks": asks.slice(0, 3).map(func(a: Array) -> Array: return [a[0], clampi(int(a[1]), 1, 3)]), "day": int(c.get("day", 0)), "reg": bool(c.get("reg", false))})
	d["cards"] = cards
	d["box"] = _things(d.get("box"))
	var shut: Array = []
	for s: Variant in d.shut if d.get("shut") is Array else []:
		if s is Dictionary and CafePeople.known(str(s.get("who", ""))) and s.get("pays") is Dictionary:
			shut.append({"who": str(s.who), "look": [], "pays": _coins(s.pays), "at": _num(s.get("at")), "goes": _num(s.get("goes")), "way": "walk" if s.get("way") == "walk" else "post", "all": int(s.get("all", 0)), "n": int(s.get("n", 0)), "reg": bool(s.get("reg", false))})
	d["shut"] = shut
	d["tin"] = _coins(d.get("tin"))
	var folk := {}
	for who: Variant in d.folk if d.get("folk") is Dictionary else {}:
		if who is String and CafePeople.known(who) and d.folk[who] is Dictionary and folk.size() < REGULARS:
			folk[who] = {"n": maxi(1, int(_num(d.folk[who].get("n", 1)))), "next": _num(d.folk[who].get("next", 0.0))}
	d["folk"] = folk
	if d.get("picked") is not Dictionary:
		d.erase("picked")
	if d.has("sent") and (d.sent is not Array or d.sent.size() != 4):
		d.erase("sent")
	if d.has("note") and (d.note is not Dictionary or not CafePeople.known(str(d.note.get("who", "")))):
		d.erase("note")
	if d.has("today") and d.today is not Dictionary:
		d.erase("today")
	if d.has("next"):
		d["next"] = _num(d.next)


static func _num(v: Variant) -> float:
	return float(v) if (v is float or v is int) and is_finite(float(v)) else 0.0


static func _coins(raw: Variant) -> Dictionary:
	var out := {}
	for key: Variant in raw if raw is Dictionary else {}:
		if key is String and key.length() <= 64 and _num(raw[key]) > 0.0:
			out[key] = mini(int(_num(raw[key])), 100000)
	return out


static func _things(raw: Variant) -> Array:
	var out: Array = []
	for t: Variant in raw if raw is Array else []:
		if t is Dictionary and t.get("i") is String and takes(t.i) and out.size() < MOST:
			var at := hold(t.i, _num(t.get("x")), _num(t.get("z")))
			out.append({"i": t.i, "x": at.x, "z": at.y, "y": clampf(_num(t.get("y")), 0.0, HIGH), "r": _num(t.get("r")), "by": str(t.get("by", "")).left(64), "f": bool(t.get("f", false))})
	return out


static func add_refund(p: Base.Piece, cost: Dictionary) -> void:
	for t: Dictionary in p.data.get("box", []):
		cost[t.i] = int(cost.get(t.i, 0)) + 1
