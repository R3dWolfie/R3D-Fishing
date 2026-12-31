class_name OwnDish
extends RefCounted
## Dishes of your own: any two to four things that can be eaten, when no recipe wants them. What
## it is stands in its name, like a present's: "own_s.lemon.mussel" is lemon and mussels from the
## pot. So a plate can go into any pack, chest or world and still be the same dish. The names
## people give them are in the world's cookbook: OwnBook.

const MARK := "own_"
const LETTERS := {"pan": "f", "pot": "s", "oven": "b", "slab": "c"}
const LEAST := 2
const MOST := 4
const NAME_MOST := 28               # as long as any dish on a menu
const TARTS := 4                    # what a tray gives

## Things the kitchen had no use for until now.
const EXTRA := {"chocolate": Color("6b3f2c"), "marshmallow": Color("fbf1e6"), "honey_biscuit": Color("d9a45c"),
	"velvet_cap": Color("6f4f86"), "bobbin_nut": Color("a5713f"), "flour": Color("f7efdf"), "cocoa_beans": Color("7a4a33")}
const ONLY_BOWL := ["flour", "cocoa_beans"]

## What everything tastes of: salty, sweet, sour, fresh, warm.
const TASTES := ["salty", "sweet", "sour", "fresh", "warm"]
## weight in the name (the heaviest is the dish, the lightest its seasoning), taste, as a
## describing word, as a thing.
const FOOD := {
	"crab": [90, [2, 1, 0, 0, 0], "Crabby", "crab"],
	"shrimp": [88, [2, 1, 0, 0, 0], "Shrimpy", "shrimp"],
	"mussel": [86, [2, 0, 0, 0, 1], "Harbour", "mussel"],
	"roe": [70, [2, 0, 0, 1, 0], "Twinkly", "roe"],
	"egg": [60, [0, 0, 0, 0, 2], "Sunny", "egg"],
	"pumpkin": [58, [0, 1, 0, 0, 2], "Golden", "pumpkin"],
	"potato": [55, [0, 0, 0, 0, 2], "Homely", "potato"],
	"noodle_kelp": [54, [1, 0, 0, 0, 1], "Tangled", "noodle"],
	"sweetcorn": [52, [0, 2, 0, 0, 1], "Corny", "corn"],
	"melon": [51, [0, 2, 0, 1, 0], "Juicy", "melon"],
	"kale": [50, [0, 0, 0, 2, 0], "Leafy", "kale"],
	"tomato": [48, [0, 1, 1, 1, 0], "Rosy", "tomato"],
	"pea": [46, [0, 1, 0, 2, 0], "Springy", "pea"],
	"carrot": [45, [0, 1, 0, 1, 0], "Crunchy", "carrot"],
	"pearl_barley": [44, [0, 0, 0, 0, 2], "Pearly", "barley"],
	"velvet_cap": [43, [1, 0, 0, 0, 2], "Velvety", "velvet cap"],
	"glowcap": [42, [1, 0, 0, 0, 1], "Glowing", "glowcap"],
	"sea_grapes": [41, [2, 0, 0, 1, 0], "Popping", "sea grape"],
	"apple": [40, [0, 1, 1, 1, 0], "Orchard", "apple"],
	"bobbin_nut": [39, [0, 0, 0, 0, 2], "Nutty", "nut"],
	"coconut": [38, [0, 2, 0, 0, 0], "Coconut", "coconut"],
	"cherry": [36, [0, 2, 1, 0, 0], "Cherry", "cherry"],
	"radish": [34, [0, 0, 1, 2, 0], "Peppery", "radish"],
	"chocolate": [32, [0, 3, 0, 0, 1], "Chocolate", "chocolate"],
	"marshmallow": [28, [0, 3, 0, 0, 0], "Fluffy", "marshmallow"],
	"honey_biscuit": [26, [0, 2, 0, 0, 1], "Crumbly", "biscuit"],
	"cocoa_beans": [22, [0, 0, 1, 0, 2], "Cocoa", "cocoa"],
	"lemon": [12, [0, 0, 3, 1, 0], "Lemony", "lemon"],
	"honey": [10, [0, 3, 0, 0, 0], "Honeyed", "honey"],
	"kettle_mint": [8, [0, 0, 0, 3, 0], "Minty", "mint"],
	"sea_salt": [4, [3, 0, 0, 0, 0], "Salted", "salt"],
	"flour": [1, [0, 0, 0, 0, 1], "Plain", "flour"],
}
const FISH := [100, [1, 0, 0, 0, 1], "Fishy", "fish"]
const SWEET := ["chocolate", "marshmallow", "honey_biscuit", "honey", "cherry"]
const SHELLS := ["crab", "shrimp", "mussel", "roe"]
const FRUIT := ["apple", "cherry", "coconut", "chocolate", "marshmallow", "honey_biscuit", "honey", "pumpkin"]

## Things that go well together. "sea" is any fish or shellfish.
const FRIENDS := [["lemon", "sea"], ["sea_salt", "sea"], ["potato", "sea"], ["tomato", "sea"], ["pea", "sea"], ["coconut", "crab"], ["coconut", "shrimp"], ["sweetcorn", "crab"],
	["pearl_barley", "mussel"], ["noodle_kelp", "shrimp"], ["noodle_kelp", "egg"], ["sea_grapes", "lemon"], ["roe", "potato"], ["roe", "egg"],
	["sea_salt", "potato"], ["sea_salt", "sweetcorn"], ["sea_salt", "chocolate"], ["sea_salt", "tomato"], ["sea_salt", "egg"],
	["honey", "carrot"], ["honey", "pumpkin"], ["honey", "apple"], ["honey", "lemon"], ["honey", "kettle_mint"], ["honey", "bobbin_nut"], ["honey", "radish"], ["honey", "coconut"],
	["kettle_mint", "pea"], ["kettle_mint", "chocolate"], ["kettle_mint", "lemon"], ["kettle_mint", "apple"],
	["kale", "lemon"], ["kale", "potato"], ["kale", "egg"], ["kale", "apple"], ["radish", "apple"], ["radish", "pea"], ["tomato", "egg"], ["tomato", "sweetcorn"],
	["glowcap", "egg"], ["glowcap", "pumpkin"], ["glowcap", "potato"], ["velvet_cap", "egg"], ["velvet_cap", "potato"], ["bobbin_nut", "chocolate"], ["bobbin_nut", "pumpkin"],
	["cherry", "chocolate"], ["cherry", "lemon"], ["coconut", "chocolate"], ["marshmallow", "chocolate"], ["marshmallow", "honey_biscuit"], ["honey_biscuit", "chocolate"], ["honey_biscuit", "apple"],
	["carrot", "potato"], ["pumpkin", "egg"], ["cherry", "coconut"], ["lemon", "chocolate"], ["cocoa_beans", "honey"], ["cocoa_beans", "bobbin_nut"]]

const WORDS := {
	"pan": ["pan", "fry", "sizzle", "hash"], "pot": ["pot", "stew", "soup", "broth"], "oven": ["tart"], "slab": ["plate", "salad", "nibbles"],
}
const SWEET_WORDS := {"pan": ["pan", "crisp"], "pot": ["pudding", "compote", "pot"], "oven": ["tart"], "slab": ["sundae", "cup", "plate"]}
const MANY := ["", "Little", "Double", "Triple", "All"]
const FORMS := {"pan": "Pan", "pot": "Pot", "oven": "Oven", "slab": "On ice"}

## How it goes down, from odd to singing: hearts, how much sooner it's ordered.
const HEARTS := [0.0, 0.1, 0.7, 1.3]
const PULL := [0.75, 1.0, 1.25, 1.6]
const LIKES := ["An odd one, for the brave", "Plain and good", "It goes well together", "It sings"]

## The world's pages, kept by OwnBook: key -> {name, by}.
static var pages := {}
static var _rows := {}               # key -> the row a cookbook has for it, {} when it isn't one
static var _codes := {}              # "#a1b2c3" -> the id it stands for
static var _met: Array[String] = []  # every dish the game was told about, the oldest first
const MET_MOST := 800


# ------------------------------------------------------------------ what it's called inside

static func is_key(key: Variant) -> bool:
	return key is String and key.begins_with(MARK) and not row(key).is_empty()


## Can it go in a dish at all? Everything the kitchen knows, some sweets, and food from mods.
static func eatable(id: String) -> bool:
	if Cookbook.FOODS.has(id) or EXTRA.has(id) or OwnPlants.is_own(id):
		return true
	if id.begins_with("catch:"):
		return Cookbook.fish_index(id) >= 0
	return modded(id)


static func modded(id: String) -> bool:
	for mod: Dictionary in Mods.active:
		if mod.items.has(id):
			return float(mod.items[id].get("food", 0)) > 0.0
	return false


## "own_f.crab.lemon" for these things from that place, "" when they can't be a dish.
static func key_for(vessel: String, ids: Array) -> String:
	if not LETTERS.has(vessel) or ids.size() < LEAST or ids.size() > MOST:
		return ""
	var codes := PackedStringArray()
	for id: String in ids:
		var plain := Honey.plain(id)
		if not eatable(plain) or plain in ONLY_BOWL and vessel != "oven":
			return ""
		codes.append(_code(plain))
	codes.sort()
	var key := "%s%s.%s" % [MARK, LETTERS[vessel], ".".join(codes)]
	_learn_key(key)
	return key


static func _code(id: String) -> String:
	var short := id.replace("catch:", "~")
	if short.length() <= 12:
		return short
	var code := "#" + id.md5_text().left(6)
	_codes[code] = id
	return code


static func _decode(code: String) -> String:
	if code.begins_with("~"):
		return "catch:" + code.substr(1)
	if not code.begins_with("#"):
		return code
	if not _codes.has(code):
		for mod: Dictionary in Mods.active:
			for id: String in mod.items:
				_code(id)
		for id: String in FishDB.ids():
			_code("catch:" + id)
	return _codes.get(code, "")


static func needs(key: String) -> Array:
	var it := row(key)
	return it[2] if not it.is_empty() else []


static func vessel(key: String) -> String:
	var it := row(key)
	return it[1] if not it.is_empty() else ""


## The same row a recipe has in Cookbook.DISHES: name, vessel, ingredients, what it does, shape,
## main colour, garnish. [] for anything that isn't a dish of somebody's own.
static func row(key: String) -> Array:
	if not _rows.has(key):
		if _rows.size() > 1500:
			_rows.clear()
		_rows[key] = _read(key)
	return _rows[key]


static func _read(key: String) -> Array:
	if not key.begins_with(MARK) or key.length() > 57 or key.length() < 9 or key[5] != ".":
		return []
	var from: Variant = LETTERS.find_key(key[4])
	if from == null:
		return []
	var ids: Array = []
	var last := ""
	for code: String in key.substr(6).split("."):
		var id := _decode(code)
		if id.is_empty() or code < last or not eatable(id) or Honey.plain(id) != id or _code(id) != code or id in ONLY_BOWL and from != "oven":
			return []                  # only one way to write every dish
		last = code
		ids.append(id)
	if ids.size() < LEAST or ids.size() > MOST:
		return []
	var order := by_weight(ids)
	var main := Cookbook.food_color(order[0])
	if from == "pot":
		for id: String in order.slice(1):
			main = main.lerp(Cookbook.food_color(id), 0.30)
	return [auto_name(from, ids), from, ids, _buff(ids), "own", main.to_html(false), Cookbook.food_color(order[-1]).to_html(false)]


## The heaviest first: that's what the dish is made of.
static func by_weight(ids: Array) -> Array:
	var out: Array = []
	for id: String in ids:
		if not out.has(id):
			out.append(id)
	out.sort_custom(func(a: String, b: String) -> bool:
		var x: int = info(a)[0]
		var y: int = info(b)[0]
		return x > y if x != y else a < b)
	return out


static func info(id: String) -> Array:
	if id.begins_with("catch:"):
		var name_: String = Cookbook.name_of(id)
		return [FISH[0], FISH[1], FISH[2], (name_ if name_.length() <= 11 else name_.get_slice(" ", name_.get_slice_count(" ") - 1)).to_lower()]
	if FOOD.has(id):
		return FOOD[id]
	if OwnPlants.is_own(id):
		return OwnPlants.as_food(id)
	var called := Items.name_of(id)
	return [47, [0, 1, 0, 0, 1], called, called.to_lower()]


# ------------------------------------------------------------------ names

static func title(key: String) -> String:
	var given: String = pages.get(key, {}).get("name", "")
	if not given.is_empty():
		return given
	var it := row(key)
	return it[0] if not it.is_empty() else "Something else"


## "Lemony mussel pot", "Honeyed crab and kale fry". The lightest things describe, the
## heaviest one is what it is.
static func auto_name(from: String, ids: Array) -> String:
	ids = ids.filter(func(id: String) -> bool: return id != "flour")      # that's only the crust
	if ids.is_empty():
		return "Plain tart"
	var order := by_weight(ids)
	var sweet: bool = order.all(func(id: String) -> bool: return id in FRUIT or info(id)[0] < 20)
	var words: Array = (SWEET_WORDS if sweet else WORDS)[from]
	var turn := posmod(str(ids).hash(), words.size())
	var main: String = info(order[0])[3]
	if order.size() == 1:
		return "%s %s %s" % [MANY[ids.size()], main, words[turn]]
	var last: String = info(order[-1])[2]
	var tries: Array = []
	if order.size() == 2:
		tries = [last + " " + main]
		if order[1].begins_with("catch:"):
			var other: String = info(order[1])[3]         # two fish are both the dish
			tries = ["%s and %s" % [main.capitalize(), other], "%s %s" % [other.capitalize(), main]]
	elif order.size() == 3:
		tries = ["%s %s %s" % [last, String(info(order[1])[2]).to_lower(), main]] if info(order[1])[0] < 20 else []
		tries.append("%s %s and %s" % [last, main, info(order[1])[3]])
		tries.append(last + " " + main)
	else:
		var both := "%s %s %s" % [last, String(info(order[2])[2]).to_lower(), main]
		tries = ["%s and %s" % [both, info(order[1])[3]], both]
		words = ["feast"] + words
		turn = 0
		tries.append(last + " " + main)
	for one: String in tries:
		for i in words.size():
			var whole := "%s %s" % [one, words[(turn + i) % words.size()]]
			if whole.length() <= NAME_MOST:
				return whole
	return ("%s %s" % [last, words[turn]]).left(NAME_MOST)


# ------------------------------------------------------------------ taste

static func _is(id: String, what: String) -> bool:
	return id == what or what == "sea" and (id.begins_with("catch:") or id in SHELLS)


## 0 odd, 1 plain, 2 good together, 3 it sings.
static func harmony(ids: Array) -> int:
	var kinds := by_weight(ids)
	var tastes := {}
	for id: String in kinds:
		var t: Array = info(id)[1]
		for i in 5:
			if t[i] >= 1:
				tastes[i] = true
	var n := 1 if kinds.size() > 1 and tastes.size() >= 3 else 0
	var pairs := 0
	for pair: Array in FRIENDS:
		if kinds.any(func(id: String) -> bool: return _is(id, pair[0])) and kinds.any(func(id: String) -> bool: return _is(id, pair[1])):
			pairs += 1
	n += mini(pairs, 2)
	# Sweets on a fish, and nothing sharp or salty in between.
	var sea := kinds.any(func(id: String) -> bool: return _is(id, "sea"))
	var green := kinds.any(func(id: String) -> bool: return id in ["kale", "radish", "pea", "tomato", "sea_grapes"])
	var bridge: bool = kinds.has("lemon") or kinds.has("sea_salt")
	var odd := false
	for id: String in SWEET:
		odd = odd or kinds.has(id) and sea and not bridge
	for id: String in ["chocolate", "marshmallow", "honey_biscuit"]:
		odd = odd or kinds.has(id) and (sea or green)
	return maxi(0, n - 2) if odd else clampi(n, 1, 3)


## "Salty and sour": the two tastes there's most of.
static func tastes_of(key: String) -> String:
	var sum := [0, 0, 0, 0, 0]
	for id: String in needs(key):
		for i in 5:
			sum[i] += info(id)[1][i]
	var order := range(5)
	order.sort_custom(func(a: int, b: int) -> bool: return sum[a] > sum[b] if sum[a] != sum[b] else a < b)
	var first: String = TASTES[order[0]].capitalize()
	return "%s and %s" % [first, TASTES[order[1]]] if sum[order[1]] > 0 else first


static func like(key: String) -> int:
	return harmony(needs(key))


## The one thing that would make it better, "" when nothing would.
static func missing(key: String) -> String:
	var ids := needs(key)
	var now := harmony(ids)
	if now >= 3 or ids.size() >= MOST:
		return ""
	var best := ""
	var most := now
	for id: String in ["lemon", "sea_salt", "honey", "kettle_mint", "potato", "egg", "tomato", "coconut", "apple", "chocolate", "pea", "bobbin_nut"]:
		var n := harmony(ids + [id]) if not ids.has(id) else 0
		if n > most:
			most = n
			best = id
	return best


const HINTS := {"lemon": "It wants lemon.", "sea_salt": "I'd put salt on it.", "honey": "Honey in that. One spoon. Two.",
	"kettle_mint": "Have you got any mint for it?", "coconut": "You could put coconut in it."}
const HINT := "Next time with %s?"
const SINGS := ["Who thought of this? Can I have it again?", "That's very good. Write it down.", "Is there more? I've got a tin with me."]
const ODD := ["Is it meant to be like that? I ate it.", "I'll need some water. It was good.", "My tongue's gone numb. I like it.", "Nobody at home will believe this."]
const GOOD := ["I've never had those two together.", "You made this up? It works.", "That's new. Is there more?"]


## What a guest says about it. Mostly a hint, never a grumble.
static func remark(key: String, n: int) -> String:
	var liked := like(key)
	if liked >= 3:
		return CafeWords.pick(SINGS, n)
	if liked == 0:
		return CafeWords.pick(ODD, n)
	var more := missing(key)
	if more.is_empty() or n % 3 == 0:
		return CafeWords.pick(GOOD, n)
	return HINTS.get(more, HINT % (info(more)[3] + ("es" if more in ["potato", "tomato"] else ("s" if more in ["egg", "apple", "pea", "bobbin_nut"] else ""))))


## Somebody who tries an odd one goes home smiling too.
static func hearts(key: String, n: float) -> float:
	return maxf(n + float(HEARTS[like(key)]), 2.6) if is_key(key) else n


static func pull(key: String) -> float:
	return PULL[like(key)] if is_key(key) else 1.0


static func _buff(ids: Array) -> String:
	var sum := [0, 0, 0, 0, 0]
	for id: String in ids:
		if id == "glowcap" or OwnPlants.glows(id) or id.begins_with("catch:") and FishDB.get_species(Cookbook.fish_index(id)).get("glow", false):
			return "eyes"
		var t: Array = info(id)[1]
		for i in 5:
			sum[i] += t[i]
	return ["grip", "legs", "lungs", "lungs", "full"][sum.find(sum.max())]


# ------------------------------------------------------------------ what it's worth

## The dearest thing in it counts in full, all the rest together up to this much. One plate is
## one helping, so a pile of dear fish on it is only a pile.
const REST := 60


static func worth(key: String) -> int:
	var dear := 0
	var sum := 0
	for id: String in needs(key):
		var n := CafeMenu.value_of(id)
		dear = maxi(dear, n)
		sum += n
	sum = dear + mini(REST, sum - dear)
	return ceili(sum / float(TARTS)) if vessel(key) == "oven" else sum


# ------------------------------------------------------------------ as things in a pack

static func tin(key: String) -> String:
	return "tin_" + key


## The key in "meal_own_f.crab.lemon_3" or "tin_own_b.apple.honey", "" for anything else.
static func key_in(item: Variant) -> String:
	if item is not String or item.length() > 64:
		return ""
	var it: String = item
	if it.begins_with("meal_" + MARK) and it.length() > 7 and it[-2] == "_" and it[-1] in ["1", "2", "3"]:
		return it.substr(5, it.length() - 7)
	return it.substr(4) if it.begins_with("tin_" + MARK) else ""


## Whether a name is such a dish, and if so the game knows it from now on. Present.learn asks
## here too, so every place that takes things from a save, a chest or a friend does.
static func learn(item: Variant) -> bool:
	if OwnPlants.learn(item) or Drinks.learn(item):
		return true                    # not a dish, but a plant of somebody's own or a cup
	var key := key_in(item)
	if key.is_empty():
		return false
	if not Items.LIST.has(item):
		_learn_key(key)
	return Items.LIST.has(item)


static func _learn_key(key: String) -> void:
	var it := row(key)
	if it.is_empty() or Items.LIST.has(Cookbook.meal(key, 1)):
		return
	_met.append(key)
	if _met.size() > MET_MOST:
		_forget_one()
	var name_ := title(key)
	for n in range(1, 4):
		var seconds := 160.0 + 95.0 * n
		Items.LIST[Cookbook.meal(key, n)] = {"name": name_, "dish": key, "stars": n, "food": 23 + n * 10, "drink": n * 4 if it[1] == "pot" else 0,
			"buff": it[3], "buff_seconds": seconds, "about": _about(key, seconds)}
	if it[1] == "oven":
		Items.LIST[tin(key)] = {"name": "Tray of %ss" % name_.to_lower(), "hold": true, "tin": key, "about": "Put it in a lit oven"}


## Nobody can fill the game's list of things with names of dishes.
static func _forget_one() -> void:
	for i in 40:
		var old: String = _met.pop_front()
		if pages.has(old) or range(1, 4).any(func(n: int) -> bool: return Save.pack.has(Cookbook.meal(old, n))):
			_met.append(old)
			continue
		for n in range(1, 4):
			Items.LIST.erase(Cookbook.meal(old, n))
		Items.LIST.erase(tin(old))
		return


static func _about(key: String, seconds: float) -> String:
	var by: String = pages.get(key, {}).get("by", "")
	return ("" if by.is_empty() else "%s thought of it. " % by) + GrowWords.effect(row(key)[3], seconds)


## The cookbook has a new name, or a new page: say it in the pack too.
static func rename(key: String) -> void:
	if row(key).is_empty():
		return
	for n in range(1, 4):
		var item := Cookbook.meal(key, n)
		if Items.LIST.has(item):
			Items.LIST[item].name = title(key)
			Items.LIST[item].about = _about(key, Items.LIST[item].buff_seconds)
	if Items.LIST.has(tin(key)):
		Items.LIST[tin(key)].name = "Tray of %ss" % title(key).to_lower()


## For whatever a piece of the base holds: plates on it, on the pass, in the oven, on a belt.
static func meet(data: Dictionary) -> void:
	OwnPlants.meet(data)
	for item: Variant in data.get("plates", {}).values():
		learn(item)
	for key: String in ["hot", "ride", "cold"]:
		for one: Variant in data.get(key, []):
			if one is Dictionary:
				learn(one.get("item", one.get("id", "")))
	if data.get("coffee", {}) is Dictionary and data.get("coffee", {}).get("cup") is Dictionary:
		learn(Drinks.out_of(data.coffee.cup))
	if data.get("tin", {}) is Dictionary and is_key(data.get("tin", {}).get("bake")):
		_learn_key(data.tin.bake)


## Other mods, other food.
static func forget() -> void:
	OwnPlants.forget()
	_rows.clear()
	_codes.clear()
	_met.clear()


## What the oven's own table says about a bake, for one of these.
static func bake_spec(key: String) -> Dictionary:
	var it := row(key)
	var name_ := title(key)
	var main := Color(it[5]) if not it.is_empty() else Color("d9aa6e")
	return {"name": name_ + "s", "one": name_, "tin": "tray", "needs": needs(key), "buff": it[3] if not it.is_empty() else "full",
		"crust": "d9a052", "crumb": main.lightened(0.2).to_html(false), "top": main.to_html(false), "deco": "lumps"}


## In a few words, for a card: "crab, lemon and honey".
static func made_of(key: String) -> String:
	var words := PackedStringArray()
	for id: String in by_weight(needs(key)):
		var many := needs(key).count(id)
		words.append(("honey" if id == Honey.PLAIN else Cookbook.name_of(id).to_lower()) + (" x%d" % many if many > 1 else ""))
	return words[0] if words.size() == 1 else ", ".join(words.slice(0, -1)) + " and " + words[-1] if not words.is_empty() else ""
