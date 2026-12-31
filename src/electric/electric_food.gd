class_name ElectricFood
extends RefCounted
## What comes out of the fryer and the waffle iron. The rows are in Cookbook.DISHES like any other
## dish. Here is what counts as what, and waffles with something on them: "waffle_cherry.honey_3".

const FRY := "fryer"               # where a dish is made, as CafeMenu.vessel says it
const PRESS := "iron"
const VESSELS := [FRY, PRESS]
const WAFFLE := "waffle"
const ICE := "ice_"                # a scoop of ice cream, then its flavour


static func install(list: Dictionary, crops: Dictionary, prices: Dictionary) -> void:
	list.merge(ElectricData.ITEMS)
	crops[ElectricData.CROP] = ElectricData.CROP_SPEC.duplicate(true)
	prices[ElectricData.BEANS] = ElectricData.SEED_PRICE
	Drinks.install(list)
	for tops: Array in _all_tops():
		for n in range(1, 4):
			var seconds := 160.0 + 95.0 * n
			list[waffle(tops, n)] = {"name": name_of(tops), "dish": "%s:%s" % [WAFFLE, ".".join(PackedStringArray(tops))], "menu": WAFFLE, "stars": n, "food": 27 + n * 10 + tops.size() * 3,
				"buff": "legs", "buff_seconds": seconds, "about": "Quick legs for %d min" % roundi(seconds / 60.0)}


## One or two things, in the order they're written in, never two scoops of ice cream.
static func _all_tops() -> Array:
	var able: Array = ElectricData.TOPS.keys()
	able.append_array(ScoopData.FLAVOURS.keys().filter(ScoopData.creamy).map(func(id: String) -> String: return ICE + id))
	able.sort()
	var out: Array = []
	for i in able.size():
		out.append([able[i]])
		for j in range(i, able.size()):
			if not (able[i].begins_with(ICE) and able[j].begins_with(ICE)):
				out.append([able[i], able[j]])
	return out


static func waffle(tops: Array, stars: int) -> String:
	if tops.is_empty():
		return Cookbook.meal(WAFFLE, stars)
	var list := tops.duplicate()
	list.sort()
	return "waffle_%s_%d" % [".".join(PackedStringArray(list)), stars]


static func tops_of(item: String) -> Array:
	var dish: String = Items.LIST.get(item, {}).get("dish", "")
	return Array(dish.get_slice(":", 1).split(".", false)) if dish.begins_with(WAFFLE + ":") else []


static func name_of(tops: Array) -> String:
	var words: Array = tops.map(func(top: String) -> String: return top_word(top).trim_suffix(" cream"))
	if words.size() == 2 and words[0] == words[1]:
		words = ["double " + str(words[0])]
	var line := " and ".join(PackedStringArray(words)) + " waffle"
	return line[0].to_upper() + line.substr(1)


static func top_word(top: String) -> String:
	if top.begins_with(ICE):
		return ScoopData.word(top.trim_prefix(ICE)) + " ice cream"
	return ElectricData.TOPS.get(top, top)


## What an item in the paws would put on a waffle, "" for nothing.
static func topping(item: String) -> String:
	if ScoopData.kind_of(item) == "cone" and ScoopData.parts(item).size() == 1:
		return ICE + ScoopData.parts(item)[0]
	var raw: String = Honey.plain(Items.LIST.get(item, {}).get("ingredient", item))
	return raw if ElectricData.TOPS.has(raw) and not Items.LIST.get(item, {}).has("pan_load") else ""


# ------------------------------------------------------------------ the fryer

static func fries(raw: String) -> bool:
	return raw in ["potato", "shrimp", "crab"] or raw in ElectricData.GREENS or raw.begins_with("catch:") and Cookbook.fish_index(raw) >= 0


## The dish these make. A potato with greens is greens too.
static func pick(ids: Array) -> String:
	if ids.is_empty():
		return ""
	var fish := ids.any(func(id: String) -> bool: return id.begins_with("catch:"))
	if ids.all(func(id: String) -> bool: return id == "potato"):
		return "fries"
	if fish and ids.all(func(id: String) -> bool: return id == "potato" or id.begins_with("catch:")):
		return "fish_chips"
	if ids.all(func(id: String) -> bool: return id == "shrimp"):
		return "crispy_shrimps"
	if ids.all(func(id: String) -> bool: return id == "crab"):
		return "crab_bites"
	if ids.all(func(id: String) -> bool: return id == "potato" or id in ElectricData.GREENS):
		return "tempura"
	return "mixed_fry"
