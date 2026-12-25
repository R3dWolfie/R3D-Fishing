class_name Goods
extends RefCounted
## What a company makes: jam, pickles and candles, out of what grows and what the bees give. What one is
## stands in its name, like a dish of one's own: "goods:jam:3:4f9a2c:cherry" is cherry jam with three stars and
## the label of company 4f9a2c on it. So a jar can go into any pack, chest or world and still says what
## it is. "0" instead of a company is plain paper.

const MARK := "goods:"
const PLAIN := "0"
const EACH := 2                     # one thing in, two out
const MOST := 3                     # things that go in at once
const BENCH := MOST * EACH          # places on the bench of a machine

const POT := "goods_pot"
const BARREL := "goods_barrel"
const MACHINES := [POT, BARREL]

## at: the machine. name: %s is what's in it, big or small. price: with no stars yet and before what went
## in. one, many: in a letter.
const SOUNDS := ["goods_plop", "goods_plomp", "goods_pour", "goods_in", "goods_boing", "goods_squish", "goods_dip"]
const MADE := {
	"jam": {"at": POT, "name": "%s jam", "one": "jar of %s jam", "many": "jars of %s jam", "price": 2, "food": 9},
	"candle": {"at": POT, "name": "%s candle", "one": "%s candle", "many": "%s candles", "price": 2},
	"pickles": {"at": BARREL, "name": "Pickled %s", "one": "jar of pickled %s", "many": "jars of pickled %s", "price": 2, "food": 9},
}
const ANY := {"jam": ["jar of jam", "jars of jam"], "candle": ["candle", "candles"], "pickles": ["jar of pickles", "jars of pickles"]}
## Raw things by what becomes of them. The same tomato is jam in the pot and pickles on the table.
const JAMS := ["cherry", "melon", "apple", "lemon", "tomato", "pumpkin", "carrot", "coconut", "sea_grapes", "glowcap"]
const PICKLES := ["radish", "carrot", "pea", "tomato", "sweetcorn", "kale", "potato", "pumpkin", "noodle_kelp", "glowcap"]
const WAX := ["beeswax"]
# Plants somebody invented are jam and pickles as well: OwnRaw.

## [in a sentence, many of it, colour of what comes out] where the item's own name doesn't do.
const WORDS := {
	"cherry": ["cherry", "cherries", "c02442"], "melon": ["melon", "melon", "f2736a"], "apple": ["apple", "apples", "f0a93c"], "lemon": ["lemon", "lemons", "f8dc3e"],
	"tomato": ["tomato", "tomatoes", "e23c28"], "pumpkin": ["pumpkin", "pumpkin", "f28a2a"], "carrot": ["carrot", "carrots", "f5752a"],
	"coconut": ["coconut", "coconut", "fbf0d8"], "sea_grapes": ["sea grape", "sea grapes", "4fc48f"], "glowcap": ["glowcap", "glowcaps", "a57ae8"],
	"radish": ["radish", "radishes", "ea4a70"], "pea": ["pea", "peas", "8cc63f"], "sweetcorn": ["sweetcorn", "sweetcorn", "f8cd3a"],
	"kale": ["kale", "kale", "3f8a5c"], "potato": ["potato", "potatoes", "e2b66e"], "noodle_kelp": ["noodle kelp", "noodle kelp", "cda63a"],
	"beeswax": ["beeswax", "lumps of beeswax", "f6c95c"],
}

static var _met := {}               # id -> true, everything the list was told about
const MET_MOST := 600


# ------------------------------------------------------------------ the name inside

static func id(good: String, raw: String, stars: int, company := PLAIN) -> String:
	return "%s%s:%d:%s:%s" % [MARK, good, clampi(stars, 1, 3), company if code(company) else PLAIN, raw]


## {good, stars, company, raw}, or {} for anything that isn't one of ours.
static func read(item: Variant) -> Dictionary:
	if item is not String or not item.begins_with(MARK) or item.length() > 64:
		return {}
	var parts: PackedStringArray = String(item).split(":", true, 4)
	if parts.size() != 5 or not MADE.has(parts[1]) or not parts[2] in ["1", "2", "3"] or parts[3] != PLAIN and not code(parts[3]):
		return {}
	if made_of(MADE[parts[1]].at, parts[4]) != parts[1]:
		return {}
	return {"good": parts[1], "stars": parts[2].to_int(), "company": parts[3], "raw": parts[4]}


static func is_one(item: Variant) -> bool:
	return item is String and item.begins_with(MARK)


## Six letters out of 0-9 and a-f.
static func code(company: Variant) -> bool:
	return company is String and company.length() == 6 and company.is_valid_hex_number() and company == company.to_lower()


static func labelled(item: String, company: String) -> String:
	var it := read(item)
	return id(it.good, it.raw, it.stars, company) if not it.is_empty() else item


## The game's list of things learns about one the first time it's seen.
static func learn(item: Variant) -> bool:
	if not is_one(item):
		return false
	if _met.has(item):
		return true
	var it := read(item)
	if it.is_empty():
		return false
	if _met.size() > MET_MOST:
		_forget_some()
	_met[item] = true
	var spec: Dictionary = MADE[it.good]
	var info := {"name": name_of(it.good, it.raw), "hold": true, "goods": it.good, "worth": price(it.good, it.raw, it.stars) - 1,
		"about": "%s  %s" % ["★".repeat(it.stars), "Eat it out of the jar, or send it off in a crate" if spec.has("food") else "Send it off in a crate, or sell it at a farm stand"]}
	if spec.has("food"):
		info["food"] = int(spec.food) + 3 * int(it.stars)
	Items.LIST[item] = info
	return true


static func _forget_some() -> void:
	for old: String in _met.keys().slice(0, 200):
		if not Save.pack.has(old):
			_met.erase(old)
			Items.LIST.erase(old)
			Items._icons.erase(old)


## After a label changed: every jar with it is drawn anew.
static func redraw(company: String) -> void:
	for item: String in _met:
		if item.get_slice(":", 3) == company:
			Items._icons.erase(item)


# ------------------------------------------------------------------ what becomes of what

## What this machine makes of a raw thing, "" when it can't.
static func made_of(kind: String, raw: String) -> String:
	if not Items.LIST.has(raw) and not OwnRaw.learn(raw):
		return ""
	match kind:
		POT:
			if raw in WAX:
				return "candle"
			return "jam" if raw in JAMS or OwnRaw.fruit(raw) else ""
		BARREL:
			return "pickles" if raw in PICKLES or OwnRaw.fruit(raw) else ""
	return ""


static func word(raw: String) -> String:
	if OwnRaw.fruit(raw) or OwnRaw.seeds(raw):
		return OwnRaw.title(raw).to_lower()
	return WORDS[raw][0] if WORDS.has(raw) else Items.name_of(raw).to_lower()


static func words(raw: String, n := 2) -> String:
	if n == 1:
		return word(raw)
	return WORDS[raw][1] if WORDS.has(raw) else Items.name_of(raw).to_lower()


static func name_of(good: String, raw: String) -> String:
	return _said(MADE[good].name, good, raw)


## "12 jars of cherry jam", "a bar of honey soap".
static func some(n: int, good: String, raw: String) -> String:
	var said := _said(MADE[good].one if n == 1 else MADE[good].many, good, raw)
	said = said.left(1).to_lower() + said.substr(1)
	return ("a " if n == 1 else "%d " % n) + said


## "6 jars of jam", whatever is in them.
static func any(n: int, good: String) -> String:
	return ("%d " % n if n > 1 else "a ") + str(ANY[good][0 if n == 1 else 1])


static func _said(pattern: String, good: String, raw: String) -> String:
	var in_it := words(raw) if good == "pickles" else word(raw)
	var out := pattern % in_it
	return out.left(1).to_upper() + out.substr(1)


static func color_of(raw: String) -> Color:
	if WORDS.has(raw):
		return Color(WORDS[raw][2])
	if OwnRaw.fruit(raw) or OwnRaw.seeds(raw):
		return OwnRaw.color(raw)
	var info: Dictionary = Items.LIST.get(raw, {})
	for key: String in ["color", "flower"]:
		if info.get(key) is Color:
			return info[key]
	return Cookbook.food_color(raw)


## What the market pays. By hand and with care is always worth more.
static func price(good: String, raw: String, stars: int) -> int:
	return int(MADE[good].price) + stars + ceili(CafeMenu.value_of(raw) / 4.0)


static func price_of(item: String) -> int:
	var it := read(item)
	return price(it.good, it.raw, it.stars) if not it.is_empty() else 0


# ------------------------------------------------------------------ the pieces

## May these two stand in the same place? One walks through a gate, and the pot stands under the workshop.
static func roomy(a: String, b: String) -> bool:
	return a in [WORKSHOP, GATE] or b in [WORKSHOP, GATE]


const SIGN := "company_sign"
const WORKSHOP := "company_workshop"
const WAREHOUSE := "company_warehouse"
const GATE := "company_gate"
## What a company builds as it grows, and how many orders it has to have sent off before.
const GROWS := {WORKSHOP: 3, WAREHOUSE: 6, GATE: 8}
const GROWS_TO := {WORKSHOP: "a workshop", WAREHOUSE: "a warehouse", GATE: "a gate on the pier"}
const PIECES := {
	SIGN: {"name": "Company sign", "tab": "Work", "slot": "free", "cost": {"wood": 4, "fibre": 2}, "size": Vector3(1.2, 1.5, 0.75), "dry": true,
		"about": "Start a company of your own: give it a name and draw its label. Then people write and order things"},
	POT: {"name": "Big pot", "tab": "Work", "slot": "free", "cost": {"stone": 8, "copper": 3, "plank": 2}, "size": Vector3(1.9, 1.35, 1.75), "dry": true,
		"about": "Three fruits become six jars of jam, three lumps of beeswax six candles. Nobody stirs or dips but you"},
	BARREL: {"name": "Pickle tub", "tab": "Work", "slot": "free", "cost": {"plank": 5, "stone": 2, "rope": 1}, "size": Vector3(1.2, 0.80, 1.2), "dry": true,
		"about": "Three vegetables become six jars of pickles. They come up again, and you push them back down"},
	WORKSHOP: {"name": "Workshop", "tab": "Work", "slot": "free", "cost": {"wood": 12, "plank": 14, "fibre": 10, "rope": 4}, "size": Vector3(4.6, 3.1, 3.1), "dry": true,
		"about": "A roof with your label on it, for the pot and the tub. With it you can have two orders at a time"},
	WAREHOUSE: {"name": "Warehouse", "tab": "Work", "slot": "free", "cost": {"plank": 24, "stone": 8, "rope": 4}, "size": Vector3(2.7, 3.15, 1.75), "dry": true,
		"about": "One crate in it for every order you've sent off. With it come the really big orders"},
	GATE: {"name": "Harbour gate", "tab": "Work", "slot": "free", "cost": {"wood": 10, "plank": 8, "rope": 6}, "size": Vector3(2.5, 3.2, 0.36), "dry": true,
		"about": "It goes across the pier, with your name on it. With it people write from far away"},
}
const IDEAS := {
	"company": {"name": "Your own company", "about": "A name, a label you draw, and letters that order jam, pickles and candles", "price": 45, "branch": "Workshop", "card": Vector2i(2, 3), "pieces": [SIGN, POT, BARREL, WORKSHOP, WAREHOUSE, GATE],
		"tip": "Put the company sign down and look at it. It wants a name and a label"},
}
