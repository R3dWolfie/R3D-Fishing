class_name Cookbook
## Stable dish and ingredient IDs also serve as stack IDs.

const FIELDS := ["kitchen_learned", "kitchen_payment"]
const PIECES := ["stove", "chopping_board", "dinner_table", "long_stove", ElectricData.STOVE] + Baking.PIECES
const SURFACES := ["table", "dinner_table", "kitchen", "workbench", "sewing", "solder_bench", Picnic.KIND]
const FOODS := {
	"potato": Color("e5ba78"), "tomato": Color("eb6547"), "pumpkin": Color("ffa04c"),
	"carrot": Color("f78143"), "pea": Color("9ac555"), "glowcap": Color("b994e9"),
	"coconut": Color("fff0d8"), "egg": Color("f9d27c"), "honey": Color("ecad3f"),
	"crab": Color("e67b69"), "shrimp": Color("ff9d87"), "mussel": Color("746a97"),
	"sea_salt": Color("f5ece0"),
	"lavender_honey": Color("c4a6e0"), "sunflower_honey": Color("e58d12"), "bluebell_honey": Color("a9c2e6"), "spire_honey": Color("d27a36"), "glowcap_honey": Color("9d72e0"),
	"apple": Color("e0473c"), "cherry": Color("b3223a"), "lemon": Color("f6d34a"),
	"sweetcorn": Color("f6cf4f"), "melon": Color("ee5a68"), "radish": Color("e5506b"), "kale": Color("4f8f6c"),
	# From the sea farm: SeaFood.
	"noodle_kelp": Color("d9b24a"), "sea_grapes": Color("6fd0a4"), "pearl_barley": Color("ffdfe6"),
	"roe": Color("ffae5a"),
	"kettle_mint": Color("8fc49a"),                    # from the islanders: IsleCraft
}
const PREP_PAN := "prep_pan"
const PAN_RECIPE := {"at": "workbench", "gives": PREP_PAN, "cost": {"copper": 1, "plank": 1}}
const FUEL := {"wood": 48.0, "charcoal": 105.0, "kelp": 48.0}
## Dishes you drink more than eat: this much more water, and half the food.
const DRINKS := {"lemon_tea": 30, "mint_tea": 30}

# Name, vessel, exact ingredients, buff, serving shape, main colour, garnish.
const DISHES := {
	"salt_sprat": ["Salt-crisp sprat", "pan", ["catch:sprat", "sea_salt"], "grip", "fillet", "dfa56a", "eff0bf"],
	"honey_butterbelly": ["Honey butterbelly", "pan", ["catch:butterbelly", "honey"], "full", "fillet", "efa84e", "eec247"],
	"grump_hash": ["Grumpfish hash", "pan", ["catch:grumpfish", "potato"], "grip", "hash", "c97856", "f5cb83"],
	"glowcap_omelette": ["Glowcap omelette", "pan", ["egg", "glowcap"], "eyes", "fold", "f5c44e", "b291e9"],
	"pumpkin_fritters": ["Pumpkin fritters", "pan", ["pumpkin", "egg"], "legs", "cakes", "ee9d48", "eedf8c"],
	"honey_carrots": ["Honey carrots", "pan", ["carrot", "honey"], "legs", "batons", "e68543", "e2ca57"],
	"tide_skewers": ["Tide skewers", "pan", ["shrimp", "tomato"], "grip", "skewers", "f1947c", "e65b49"],
	"crab_cakes": ["Crab cakes", "pan", ["crab", "egg"], "full", "cakes", "d78d61", "f79c89"],
	"coconut_toast": ["Coconut crisps", "pan", ["coconut", "honey"], "legs", "tiles", "f5d394", "fbecd4"],
	"garden_fry": ["Garden fry", "pan", ["pea", "carrot", "potato"], "legs", "hash", "e6bd74", "91be6b"],
	"sprat_tomato": ["Sprat and tomato stew", "pot", ["catch:sprat", "tomato"], "full", "broth", "cd674b", "f3d6a1"],
	"eel_pot": ["Eel and pea broth", "pot", ["catch:noodle_eel", "pea"], "lungs", "noodles", "cbb773", "a4c56b"],
	"glow_tide": ["Glow tide soup", "pot", ["catch:lantern_gob", "glowcap"], "eyes", "stars", "8072b7", "e4c0fa"],
	"moon_chowder": ["Moonjaw chowder", "pot", ["catch:moonjaw", "potato"], "lungs", "cubes", "f0d798", "f6efd7"],
	"crab_coconut": ["Coconut crab soup", "pot", ["crab", "coconut"], "full", "claws", "edd1a2", "e9846d"],
	"mussel_broth": ["Mussel broth", "pot", ["mussel", "sea_salt"], "lungs", "shells", "b9a57d", "665b84"],
	"shrimp_pumpkin": ["Shrimp and pumpkin soup", "pot", ["shrimp", "pumpkin"], "eyes", "prawns", "e99d52", "f9b29b"],
	"garden_soup": ["Pea and carrot soup", "pot", ["pea", "carrot"], "legs", "peas", "93a85b", "f68d58"],
	"honey_custard": ["Honey custard", "pot", ["egg", "honey", "coconut"], "full", "swirl", "efc673", "e3974e"],
	"baked_apples": ["Baked apples with honey", "pan", ["apple", "honey"], "full", "cakes", "d4703f", "ecad3f"],
	"cherry_compote": ["Cherry compote", "pot", ["cherry", "honey"], "legs", "swirl", "b8324a", "f4d9a8"],
	"lemon_sprat": ["Lemon sprat", "pan", ["catch:sprat", "lemon"], "grip", "fillet", "e9c46a", "f6d34a"],
	"corn_chowder": ["Sweetcorn chowder", "pot", ["sweetcorn", "potato"], "full", "cubes", "f2d470", "f6efd7"],
	"spring_greens": ["Kale and radish fry", "pan", ["kale", "radish"], "legs", "hash", "6f9a5a", "e5506b"],
	# More for the season crops, so every bed has a second dish to grow for.
	"kale_soup": ["Kale and potato soup", "pot", ["kale", "potato"], "full", "cubes", "86a868", "f3e2b0"],
	"kale_crisps": ["Salted kale crisps", "pan", ["kale", "sea_salt"], "grip", "tiles", "5f9a62", "f5ece0"],
	"honey_radishes": ["Honey radishes", "pan", ["radish", "honey"], "legs", "batons", "e5506b", "ecad3f"],
	"corn_fritters": ["Corn fritters", "pan", ["sweetcorn", "egg"], "legs", "cakes", "efc65a", "f6cf4f"],
	"lemon_tea": ["Honey lemon tea", "pot", ["lemon", "honey"], "grip", "swirl", "f3dc8a", "ecad3f"],
	"mint_tea": ["Kettle mint tea", "pot", ["kettle_mint", "honey"], "warm", "swirl", "b9d79a", "ecad3f"],
	# From the sea farm: SeaFood. The last one takes one of everything that grows there.
	"grape_prawns": ["Shrimps on sea grapes", "pan", ["sea_grapes", "shrimp"], "lungs", "prawns", "6fc79b", "f79a7c"],
	"roe_barley": ["Roe on pearl barley", "pan", ["pearl_barley", "roe"], "eyes", "cakes", "f6dfd8", "ff9d45"],
	"reef_pot": ["Reef supper", "pot", ["sea_grapes", "noodle_kelp", "pearl_barley", "mussel"], "full", "shells", "a7a65e", "5a659a"],
	# Plates for guests. "slab" ones need no fire: they're put together on the ice of a restaurant's
	# pass (src/cafe/cafe_pass.gd), where "soup" is any soup and a loaf is a whole one.
	"shore_platter": ["Shoreline platter", "pan", ["crab", "shrimp", "mussel", "lemon"], "full", "platter", "e8785a", "f6d34a"],
	"harbour_skewers": ["Harbour skewers", "pan", ["catch:grumpfish", "sweetcorn", "honey"], "grip", "bigskewers", "dc8f5e", "f6cf4f"],
	"bread_bowl": ["Chowder in a loaf", "slab", ["bake:bread_loaf", "soup"], "full", "loaf", "f2d79c", "f6efd7"],
	"ice_plate": ["Butterbelly on ice", "slab", ["catch:butterbelly", "lemon", "sea_salt"], "lungs", "ice", "f2b632", "f6d34a"],
	"berry_shell": ["Berries in a shell", "slab", ["cherry", "coconut", "honey"], "legs", "berries", "c22f48", "ecad3f"],
	# From the electric kitchen: src/electric. "fryer" is the basket, "iron" the waffle iron.
	"fries": ["Fries", "fryer", ["potato"], "grip", "fries", "f0b844", "fbf1dc"],
	"fish_chips": ["Fish and chips", "fryer", [Baking.ANY_FISH, "potato"], "full", "fishchips", "e0953c", "f0b844"],
	"crispy_shrimps": ["Crispy shrimps", "fryer", ["shrimp"], "legs", "crisps", "ea9a4c", "f58a6a"],
	"crab_bites": ["Crab bites", "fryer", ["crab"], "grip", "bites", "dd9140", "e67b69"],
	"tempura": ["Tempura", "fryer", ["carrot", "pumpkin"], "eyes", "tempura", "f3cf86", "f78143"],
	"waffle": ["Waffle", "iron", ["flour", "egg"], "legs", "waffle", "e0a04a", "f4c777"],
	"mixed_fry": ["Mixed fry", "fryer", [], "full", "bites", "d9963f", "a7b966"],
	"mixed_pan": ["Mixed pan", "pan", [], "full", "hash", "d5a05d", "a7b966"],
	"odd_stew": ["Odd stew", "pot", [], "full", "cubes", "ad855e", "e0ab76"],
}

## Dishes the stove makes, for its card. The rest have their own place.
static func on_stove() -> Array:
	return DISHES.keys().filter(func(key: String) -> bool: return DISHES[key][1] in ["pan", "pot"])


## A recipe's row, or that of a dish somebody thought of: OwnDish. [] for neither.
static func row(key: String) -> Array:
	return DISHES[key] if DISHES.has(key) else OwnDish.row(key)


static func ingredient(id: String) -> String:
	return id.trim_prefix("chopped_")


static func fresh(id: String) -> bool:
	return FOODS.has(id) or (id.begins_with("catch:") and fish_index(id) >= 0) or OwnDish.eatable(id) and not id in OwnDish.ONLY_BOWL


static func fish_index(id: String) -> int:
	return FishDB.ids().find(ingredient(id).trim_prefix("catch:"))


static func name_of(id: String) -> String:
	var kind := fish_index(id) if id.begins_with("catch:") else -1
	return FishDB.LIST[kind].name if kind >= 0 else Items.LIST.get(id, {}).get("name", id)


static func pack_id(id: String) -> String:
	return "fish:%d" % fish_index(id) if id.begins_with("catch:") else id


static func chopped(id: String) -> String:
	return "chopped_" + id.trim_prefix("catch:")


static func loaded_pan(chopped_id: String) -> String:
	return PREP_PAN + "_" + chopped_id.trim_prefix("chopped_")


static func meal(recipe: String, stars: int) -> String:
	return "meal_%s_%d" % [recipe, stars]


static func pick(vessel: String, contents: Array) -> String:
	var ingredients: Array = contents.map(func(it: Dictionary) -> String: return Honey.plain(it.id))
	ingredients.sort()
	for key: String in DISHES:
		var spec: Array = DISHES[key]
		if spec[1] != vessel or spec[2].size() != ingredients.size():
			continue
		var need: Array = spec[2].duplicate()
		need.sort()
		if need == ingredients:
			return key
	var own := OwnDish.key_for(vessel, ingredients)          # two things or more are a dish of your own
	if not own.is_empty():
		return own
	return "mixed_pan" if vessel == "pan" else "odd_stew"


static func food_color(id: String) -> Color:
	if id.begins_with("catch:"):
		var index := fish_index(id)
		return FishDB.LIST[index].belly if index >= 0 else Color("ecb091")
	if OwnPlants.is_own(id):
		return OwnPlants.color(id)
	return FOODS.get(id, OwnDish.EXTRA.get(id, Color("ecb091")))


static func register(items: Dictionary) -> void:
	items[PREP_PAN] = {"name": "Prep pan", "hold": true, "about": "Hold it and take chopped food from a board"}
	for id: String in FOODS.keys() + FUEL.keys():
		if not items.has(id):
			continue                   # the islanders' mint comes a little later: IsleCraft.install
		var info: Dictionary = items[id].duplicate()
		info["hold"] = true
		items[id] = info
		if FOODS.has(id):
			_register_cut(items, id, info.name)
	for fish: Dictionary in FishDB.LIST:
		var id: String = fish.id
		_register_cut(items, "catch:" + id, fish.name)
	for id: String in DISHES:
		var spec: Array = DISHES[id]
		for n in range(1, 4):
			items[meal(id, n)] = {"name": spec[0], "dish": id, "stars": n, "food": (23 + n * 10) / (2 if DRINKS.has(id) else 1),
				"drink": DRINKS.get(id, 0) + (n * 4 if spec[1] == "pot" else 0), "buff": spec[3],
				"buff_seconds": 160.0 + 95.0 * n, "about": "%d %s" % [n, "star" if n == 1 else "stars"]}


static func _register_cut(items: Dictionary, raw: String, label: String) -> void:
	var cut := chopped(raw)
	items[cut] = {"name": "Chopped " + label.to_lower(), "hold": true, "ingredient": raw}
	items[loaded_pan(cut)] = {"name": "Prep pan of " + label.to_lower(), "hold": true, "ingredient": raw,
		"pan_load": true, "about": "Click a stove pan or pot to tip it in"}


static func serving(id: String) -> bool:
	return Items.LIST.get(id, {}).has("dish") or not OwnPlants.is_item(id) and OwnDish.learn(id) and not id.begins_with("tin_")


static func gift_in(pack: Dictionary) -> String:
	var best := ""
	var stars := 0
	for id: Variant in pack:
		if id is not String or id.length() > 64:
			continue
		var n: int = Items.LIST.get(id, {}).get("stars", 0)
		var count: Variant = pack[id]
		if n > stars and (count is int or count is float) and count > 0:
			best = id
			stars = n
	return best


static func tidy_book(raw: Variant) -> Dictionary:
	var known := {}
	if raw is Dictionary:
		for key: String in DISHES:
			if raw.get(key) == true:
				known[key] = true
		for bake: String in Baking.BAKES:
			if raw.get(Baking.learned_key(bake)) == true:
				known[Baking.learned_key(bake)] = true
	return known

