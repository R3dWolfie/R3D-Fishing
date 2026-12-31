class_name CafeMenu
## What a restaurant can serve. A dish is known by one key whatever its stars: "crab_cakes",
## "bake:honey_cake", or a campfire dish's own name. Everything comes from the cookbook, the
## oven and the campfire's recipes, so dishes added there can be served without a word here.

const FIRE := "campfire"
const ODD := ["mixed_pan", "odd_stew", "mixed_fry"]      # good to eat, but nobody could say what they ordered

static var _keys: Array[String] = []
static var _tags := {}
static var _worth := {}


static func forget() -> void:
	_keys.clear()
	_tags.clear()
	_worth.clear()


## The dish an item in the paws belongs to, or "".
static func key_of(item: String) -> String:
	OwnDish.learn(item)
	var info: Dictionary = Items.LIST.get(item, {})
	if info.is_empty() or info.has("tin"):
		return ""
	if info.has("menu"):
		return info.menu                 # a waffle whatever is on it. A cup is no dish
	if info.has("bake"):
		return "bake:" + str(info.bake)
	if info.has("dish"):
		return str(info.dish)
	return item if item in _campfire() else ""


## Dishes the campfire makes, without the sweets you eat on the way.
static func _campfire() -> Array:
	if _keys.is_empty():
		for r: Dictionary in Items.RECIPES:
			var id: String = r.gives
			if r.at == FIRE and not _keys.has(id) and Items.LIST.has(id) and float(Items.LIST[id].get("food", 0)) >= 20.0 and not Items.LIST[id].has("dish"):
				_keys.append(id)
	return _keys


static func all() -> Array[String]:
	var out: Array[String] = []
	for id: String in Cookbook.DISHES:
		if not id in ODD:
			out.append(id)
	for bake: String in Baking.BAKES:
		if bake != Baking.FALLBACK:
			out.append("bake:" + bake)
	out.append_array(_campfire())
	out.append_array(OwnBook.keys())
	return out


static func exists(key: String) -> bool:
	if key.begins_with("bake:"):
		return Baking.BAKES.has(key.trim_prefix("bake:")) and key != "bake:" + Baking.FALLBACK
	return Cookbook.DISHES.has(key) and not key in ODD or key in _campfire() or OwnDish.is_key(key)


## One portion of it, for pictures and for what a guest gets.
static func sample(key: String, stars := 3) -> String:
	if key.begins_with("bake:"):
		var bake := key.trim_prefix("bake:")
		return Baking.item(bake, stars) if Baking.BAKES[bake].tin == "tray" else Baking.slice_item(bake, stars)
	return Cookbook.meal(key, stars) if not Cookbook.row(key).is_empty() else key


static func title(key: String) -> String:
	if not exists(key):
		return "Something else"
	if OwnDish.is_key(key):
		return OwnDish.title(key)
	if key.begins_with("bake:"):
		return Baking.BAKES[key.trim_prefix("bake:")].name
	return Items.name_of(sample(key))


static func stars(item: String) -> int:
	return clampi(int(Items.LIST.get(item, {}).get("stars", 2)), 1, 3)


## "pan", "pot", "slab", "oven" or "campfire".
static func vessel(key: String) -> String:
	if key.begins_with("bake:"):
		return "oven"
	return Cookbook.row(key)[1] if not Cookbook.row(key).is_empty() else FIRE


static func needs(key: String) -> Array:
	if key.begins_with("bake:"):
		return Baking.BAKES[key.trim_prefix("bake:")].needs
	if not Cookbook.row(key).is_empty():
		return Cookbook.row(key)[2]
	for r: Dictionary in Items.RECIPES:
		if r.at == FIRE and r.gives == key:
			var out: Array = []
			for id: String in r.cost:
				for i in int(r.cost[id]):
					out.append(id)
			return out
	return []


## Can this player make it? Campfire recipes are in the campfire's window for everybody.
static func known(key: String) -> bool:
	if key.begins_with("bake:"):
		return Save.kitchen_learned.has(Baking.learned_key(key.trim_prefix("bake:")))
	if key.begins_with(OwnDish.MARK):
		return OwnDish.pages.has(key)              # everybody here can cook from the same book
	return Save.kitchen_learned.has(key) if Cookbook.DISHES.has(key) else exists(key)


static func fish_in(key: String) -> int:
	for id: String in needs(key):
		if id.begins_with("catch:") and id != Baking.ANY_FISH:
			return Cookbook.fish_index(id)
		if id.begins_with("fish:") and id != "fish:any":
			return id.trim_prefix("fish:").to_int()
	return -1


static func value_of(id: String) -> int:
	if id in [Baking.ANY_FISH, "fish:any"]:
		return 7
	if id == "soup":
		return 24
	if id == "bake:bread_loaf":
		return 16
	var n := Cookbook.fish_index(id) if id.begins_with("catch:") else (id.trim_prefix("fish:").to_int() if id.begins_with("fish:") else -1)
	if n >= 0 and n < FishDB.LIST.size():
		var w: Vector2 = FishDB.get_species(n).weight
		return FishDB.value_of(n, lerpf(w.x, w.y, 0.45))
	return FarmStand.price_of(id) if Items.LIST.has(id) else 3


## What went into one portion, at shop prices.
static func worth(key: String) -> int:
	if not _worth.has(key):
		var sum := 0
		for id: String in needs(key):
			sum += value_of(id)
		if OwnDish.is_key(key):
			sum = OwnDish.worth(key)
		if key.begins_with("bake:"):
			sum = ceili(float(sum) / (2.0 if Baking.BAKES[key.trim_prefix("bake:")].tin == "tray" else 3.0))
		elif vessel(key) == "slab":
			sum = ceili(float(sum) / CafePass.chilled_count(key))
		_worth[key] = sum
	return _worth[key]


## A plate is worth what went in, the work, how well it was made, and what people think of the
## place: every shell on its sign makes it dearer.
static func price(key: String, level: int, star := 3, shells := 0) -> int:
	return maxi(3, roundi((10.0 + 6.0 * star + 4.0 * shells + worth(key)) * float(CafeData.PRICE[clampi(level, 0, 2)])))


## What kind of food it is, for what people like: fish, shell, soup, sweet, baked, garden, glow, fried, cold.
static func tags(key: String) -> Array:
	if _tags.has(key):
		return _tags[key]
	var out: Array = []
	var list := needs(key)
	var sweet := 0
	var green := 0
	for raw: String in list:
		var id := Honey.plain(raw)
		if id.begins_with("catch:") or id.begins_with("fish:"):
			out.append("fish")
			if int(FishDB.get_species(maxi(0, fish_in(key))).get("glow", false)):
				out.append("glow")
		elif id in ["crab", "shrimp", "mussel"]:
			out.append("shell")
		elif id in ["honey", "chocolate", "cherry", "apple"]:
			sweet += 1
		elif id == "glowcap":
			out.append("glow")
		elif id == "soup":
			out.append("soup")
		elif id == "bake:bread_loaf":
			out.append("baked")
		else:
			green += 1
	match vessel(key):
		"pot": out.append("soup")
		"pan", ElectricFood.FRY: out.append("fried")
		ElectricFood.PRESS: out.append_array(["sweet", "baked"])
		"oven": out.append("baked")
		"slab":
			if key != "bread_bowl":
				out.append("cold")
		FIRE: out.append("soup" if float(Items.LIST.get(key, {}).get("drink", 0)) > 0.0 else "fried")
	if sweet > 0 and not out.has("fish") and not out.has("shell"):
		out.append("sweet")
	if green == list.size() and not list.is_empty():
		out.append("garden")
	_tags[key] = out
	return out


static func seafood(key: String) -> bool:
	var t := tags(key)
	return t.has("fish") or t.has("shell")


## Crops that are in their own season make a dish people ask for.
static func in_season(key: String) -> bool:
	var season := Seasons.now()
	for raw: String in needs(key):
		var id := Honey.plain(raw)
		if id.begins_with("catch:") and id.trim_prefix("catch:") in Seasons.FISH[season]:
			return true
		if int(FieldCrops.LOVES.get(id, -1)) == season:
			return true
	return false


## Is today's fish at the shop in it?
static func wanted(key: String, world: World) -> bool:
	var n := fish_in(key)
	return n >= 0 and n == ShopDay.wanted(world)


## Short words for a list of ingredients: "crab, duck egg".
static func needs_text(key: String) -> String:
	var words := PackedStringArray()
	for id: String in needs(key):
		if id in [Baking.ANY_FISH, "fish:any"]:
			words.append("any fish")
		elif id == "bake:bread_loaf":
			words.append("a bread loaf")
		elif id == "soup":
			words.append("any soup")
		elif id.begins_with("fish:"):
			words.append(Items.name_of(id).to_lower())
		else:
			words.append(Cookbook.name_of(id).to_lower())
	return ", ".join(words)


## Ingredients that are neither in the pack nor in a chest nearby.
static func short_of(key: String, stock: Dictionary) -> String:
	var used := {}
	var words := PackedStringArray()
	for need: String in needs(key):
		if need in ["soup", "bake:bread_loaf"]:
			continue
		var have := 0
		if need in [Baking.ANY_FISH, "fish:any"]:
			have = Save.bag.size()
		elif need == Honey.PLAIN:
			have = Honey.count(need, func(id: String) -> int: return Save.count(id) + int(stock.get(id, 0)))
		else:
			var raw := Cookbook.pack_id(need)
			have = Save.count(raw) + int(stock.get(raw, 0)) + Save.count(Cookbook.chopped(need)) + int(stock.get(Cookbook.chopped(need), 0))
		used[need] = int(used.get(need, 0)) + 1
		if have < int(used[need]):
			words.append(Items.name_of(need).to_lower() if need.begins_with("fish:") else Cookbook.name_of(need).to_lower())
	return ", ".join(words)


const WAYS := {"pan": "Pan", "pot": "Pot", "oven": "Bowl and oven", "campfire": "Campfire", "slab": "Put together at the pass", "fryer": "Fryer", "iron": "Waffle iron"}
