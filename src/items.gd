class_name Items
## Every item and every recipe.

const STACK := 20

## name, what it's for. `food` is how much hunger it fills, `buff` what it gives.
static var LIST := {
	"wood": {"name": "Wood", "about": "Lies on the beach. Trees give more, with an axe"},
	"plank": {"name": "Plank", "about": "Made from wood at a workbench"},
	"stone": {"name": "Stone", "about": "Lies about, and boulders give more, with a pickaxe"},
	"fibre": {"name": "Fibre", "hold": true, "about": "From dry yellow grass, and from kelp in the sea"},
	"rope": {"name": "Rope", "about": "Made by hand from fibre"},
	"sand": {"name": "Sand", "about": "Little heaps on the sea floor"},
	"glass": {"name": "Glass", "about": "Melted from sand in a kiln"},
	"copper_ore": {"name": "Copper ore", "about": "Rocks with orange lumps on the sea floor. Takes a pickaxe"},
	"copper": {"name": "Copper", "about": "Melted from copper ore in a kiln"},
	"scrap": {"name": "Ship scrap", "about": "Old iron on the sea floor, by the wrecks. Takes a pickaxe"},
	"crystal": {"name": "Crystal", "about": "Glows blue in caves and deep water. Takes a pickaxe"},
	"glowcap": {"name": "Glowcap", "food": 7, "crop": "glowcap"},
	"gear": {"name": "Gear", "about": "Made from copper at a workbench"},
	"circuit": {"name": "Circuit board", "about": "Made at an electronics bench"},
	"filament": {"name": "Filament", "about": "Plastic made from plants, for the 3D printer"},
	"daisy": {"name": "Daisy", "crop": "daisy", "flower": Color("fbf6ea")},
	"poppy": {"name": "Poppy", "crop": "poppy", "flower": Color("e2483a")},
	"tulip": {"name": "Tulip", "crop": "tulip", "flower": Color("f58fb0")},
	"sunflower": {"name": "Sunflower", "crop": "sunflower", "flower": Color("f7c23a")},
	"bluebell": {"name": "Bluebell", "crop": "bluebell", "flower": Color("5f8fe0")},
	"lavender": {"name": "Lavender", "crop": "lavender", "flower": Color("a07fd8")},
	"pot": {"name": "Flower pot", "place": "pot"},
	"vase": {"name": "Vase", "place": "vase"},
	"moon_lamp": {"name": "Moon lamp", "place": "moon_lamp"},
	"tugboat": {"name": "Little tugboat", "place": "tugboat"},
	"figurine": {"name": "Fish figurine", "place": "figurine", "about": "Of any fish you've caught"},
	"chair": {"name": "Carved chair", "place": "chair"},
	"bench": {"name": "Garden bench", "place": "bench"},
	"bookshelf": {"name": "Bookshelf", "place": "bookshelf"},
	"sign": {"name": "Carved sign", "place": "sign", "about": "Write anything on it"},
	"fence": {"name": "Picket fence", "place": "fence"},
	"candle": {"name": "Candlestick", "place": "candle"},
	"rocking_chair": {"name": "Rocking chair", "place": "rocking_chair"},
	"rug": {"name": "Rug", "place": "rug"},
	"bunting": {"name": "Bunting", "place": "bunting"},
	"plush": {"name": "Plush otter", "place": "plush"},
	"charm_star": {"name": "Star charm", "charm": "star"},
	"charm_heart": {"name": "Heart charm", "charm": "heart"},
	"charm_fish": {"name": "Fish charm", "charm": "fish"},
	"charm_moon": {"name": "Moon charm", "charm": "moon"},
	"charm_berry": {"name": "Strawberry charm", "charm": "berry"},
	"charm_otter": {"name": "Otter charm", "charm": "otter"},
	"charm_shell": {"name": "Shell charm", "charm": "shell"},
	"charm_flower": {"name": "Flower charm", "charm": "flower"},
	"coconut": {"name": "Coconut", "food": 10, "drink": 30},
	"sapling_palm": {"name": "Palm sapling", "place": "tree_palm"},
	"sapling_pine": {"name": "Pine sapling", "place": "tree_pine"},
	"weed": {"name": "Weed", "hold": true, "about": "Goes in the compost bin"},
	"compost": {"name": "Compost", "hold": true, "about": "On a bed it makes the next four harvests the best there are"},
	"spoiled_fish": {"name": "Spoiled fish", "about": "Goes in the compost bin"},
	"carrot": {"name": "Carrot", "food": 7},
	"pea": {"name": "Peas", "food": 6},
	"seed_carrot": {"name": "Carrot seeds", "crop": "carrot"},
	"seed_pea": {"name": "Pea seeds", "crop": "pea"},
	"roast_carrot": {"name": "Roast carrots", "food": 29},
	"pea_bowl": {"name": "Pea bowl", "food": 23},
	"peachbloom": {"name": "Peachbloom", "crop": "peachbloom", "flower": Color("ee9e82")},
	"plum_bell": {"name": "Plum bell", "crop": "plum_bell", "flower": Color("a6659c")},
	"honey_spire": {"name": "Honey spire", "crop": "honey_spire", "flower": Color("e1a950")},
	"potato": {"name": "Potato", "food": 6},
	"tomato": {"name": "Tomato", "food": 9, "drink": 10},
	"pumpkin": {"name": "Pumpkin", "food": 14, "drink": 6},
	"seed_potato": {"name": "Potato eyes", "crop": "potato"},
	"seed_tomato": {"name": "Tomato seeds", "crop": "tomato"},
	"seed_pumpkin": {"name": "Pumpkin seeds", "crop": "pumpkin"},
	"seed_flax": {"name": "Flax seeds", "crop": "flax"},
	"grilled_fish": {"name": "Grilled fish", "food": 30},
	"sea_salt": {"name": "Sea salt"},
	"charcoal": {"name": "Charcoal"},
	"salted_fish": {"name": "Salted fish", "food": 45, "buff": "full", "about": "You stay full twice as long"},
	"baked_potato": {"name": "Baked potato", "food": 24},
	"glowcap_skewer": {"name": "Glowcap skewer", "food": 34},
	"fish_stew": {"name": "Fish stew", "food": 55, "drink": 18, "buff": "full", "about": "You stay full twice as long"},
	"eel_noodles": {"name": "Eel noodles", "food": 45, "drink": 15, "buff": "lungs", "about": "A third more air"},
	"grump_chili": {"name": "Grump chili", "food": 45, "drink": 6, "buff": "grip", "about": "The line takes more strain"},
	"lantern_soup": {"name": "Lantern soup", "food": 60, "drink": 30, "buff": "eyes", "about": "You see in the dark deep"},
	"pumpkin_pie": {"name": "Campfire pumpkin pie", "food": 50, "buff": "legs", "about": "Run and swim faster"},
}

const BUFF_SECONDS := 240.0            # campfire food. One star from the stove lasts a little longer
const BUFFS := {"full": "Full", "lungs": "Big lungs", "grip": "Steady hands", "eyes": "Lantern eyes", "legs": "Quick legs", "rested": "Cosy", "warm": "Warm inside", "cool": "Cooled down"}

## Tools are owned once and never break.
static var TOOLS := {
	"rod": {"name": "Rod"},
	"axe": {"name": "Stone axe", "hits": 1},
	"pick": {"name": "Stone pickaxe", "hits": 1},
	"hammer": {"name": "Hammer"},
	"can": {"name": "Watering can"},
	"hoe": {"name": "Stone hoe"},
	"copper_axe": {"name": "Copper axe", "hits": 2, "better": "axe"},
	"copper_pick": {"name": "Copper pickaxe", "hits": 2, "better": "pick"},
	"crystal_axe": {"name": "Crystal axe", "hits": 3, "better": "axe"},
	"crystal_pick": {"name": "Crystal pickaxe", "hits": 3, "better": "pick"},
	"big_pack": {"name": "Big pack", "worn": true, "about": "8 more slots"},
	"flippers": {"name": "Flippers", "worn": true, "about": "Swim faster"},
	"lure": {"name": "Printed lure", "worn": true, "about": "Stays on beside any other lure. Fish find your hook much sooner"},
	"turned_rod": {"name": "Turned handle", "worn": true, "about": "Goes on every rod. Reels a fifth faster"},
	"brush": {"name": "Paint brush"},
	"bucket": {"name": "Bucket and spade"},
	"rebreather": {"name": "Rebreather", "worn": true, "about": "Air lasts much longer in deep water"},
}
const HOTBAR := ["rod", "axe", "pick", "hammer", "can", "brush", "bucket", "hoe", "paper_roller"] + DiveGear.HOTBAR

const GARDEN_RECIPES := [
	{"at": "hand", "gives": "hoe", "cost": {"wood": 2, "stone": 2}},
	{"at": "campfire", "gives": "roast_carrot", "cost": {"carrot": 2}, "seconds": 7.0},
	{"at": "campfire", "gives": "pea_bowl", "cost": {"pea": 2}, "seconds": 6.0},
]

## at: where it's made. Costs starting with "fish:" take a fish from your catch.
## Stations with `seconds` work through a queue on their own.
static var RECIPES := [
	{"at": "hand", "gives": "hammer", "cost": {"wood": 2, "stone": 2}},
	{"at": "hand", "gives": "axe", "cost": {"wood": 2, "stone": 3, "fibre": 2}},
	{"at": "hand", "gives": "pick", "cost": {"wood": 2, "stone": 4, "fibre": 2}},
	{"at": "hand", "gives": "rope", "cost": {"fibre": 3}},
	{"at": "hand", "gives": "bucket", "cost": {"wood": 1, "fibre": 2}},
	{"at": "hand", "gives": "charm_shell", "cost": {"sand": 1, "fibre": 1}},
	{"at": "workbench", "gives": "plank", "cost": {"wood": 1}},
	{"at": "workbench", "gives": "can", "cost": {"plank": 4, "rope": 1}},
	{"at": "workbench", "gives": "brush", "cost": {"plank": 1, "fibre": 3}},
	{"at": "workbench", "gives": "gear", "cost": {"copper": 1}},
	# The shop sells these under Gear now. Their places stay, for worlds that count recipes by number.
	{"at": "shop", "gives": "big_pack", "cost": {}},
	{"at": "shop", "gives": "copper_axe", "cost": {}},
	{"at": "shop", "gives": "copper_pick", "cost": {}},
	{"at": "shop", "gives": "flippers", "cost": {}},
	{"at": "workbench", "gives": "rebreather", "cost": {"crystal": 4, "copper": 4, "rope": 2}},
	{"at": "sawbench", "gives": "plank", "count": 3, "cost": {"wood": 1}, "seconds": 5.0},
	{"at": "sunfurnace", "gives": "glass", "cost": {"sand": 2}, "seconds": 8.0},
	{"at": "sunfurnace", "gives": "copper", "cost": {"copper_ore": 2}, "seconds": 10.0},
	{"at": "kiln", "gives": "copper", "cost": {"copper_ore": 2, "wood": 1}, "seconds": 9.0},
	{"at": "kiln", "gives": "glass", "cost": {"sand": 2, "wood": 1}, "seconds": 7.0},
	{"at": "solder_bench", "gives": "circuit", "cost": {"copper": 1, "glass": 1}, "seconds": 8.0},
	{"at": "winder", "gives": "filament", "cost": {"fibre": 4}, "seconds": 7.0},
	{"at": "printer", "gives": "pot", "cost": {"filament": 1}, "seconds": 12.0},
	{"at": "printer", "gives": "vase", "cost": {"filament": 1}, "seconds": 12.0},
	{"at": "printer", "gives": "tugboat", "cost": {"filament": 1}, "seconds": 16.0},
	{"at": "printer", "gives": "figurine", "cost": {"filament": 2}, "seconds": 20.0},
	{"at": "printer", "gives": "moon_lamp", "cost": {"filament": 2, "crystal": 1}, "seconds": 24.0},
	{"at": "printer", "gives": "charm_star", "cost": {"filament": 1}, "seconds": 8.0},
	{"at": "printer", "gives": "charm_heart", "cost": {"filament": 1}, "seconds": 8.0},
	{"at": "printer", "gives": "charm_fish", "cost": {"filament": 1}, "seconds": 8.0},
	{"at": "printer", "gives": "charm_moon", "cost": {"filament": 1}, "seconds": 8.0},
	{"at": "printer", "gives": "gear", "count": 2, "cost": {"filament": 1}, "seconds": 10.0},
	{"at": "printer", "gives": "lure", "cost": {"filament": 3, "copper": 1}, "seconds": 24.0},
	{"at": "cnc", "gives": "gear", "count": 3, "cost": {"copper": 1}, "seconds": 8.0},
	{"at": "cnc", "gives": "fence", "count": 2, "cost": {"plank": 2}, "seconds": 8.0},
	{"at": "cnc", "gives": "sign", "cost": {"plank": 2}, "seconds": 10.0},
	{"at": "cnc", "gives": "chair", "cost": {"plank": 3}, "seconds": 12.0},
	{"at": "cnc", "gives": "bench", "cost": {"plank": 5}, "seconds": 14.0},
	{"at": "cnc", "gives": "bookshelf", "cost": {"plank": 7}, "seconds": 18.0},
	{"at": "lathe", "gives": "candle", "cost": {"plank": 1, "fibre": 1}, "seconds": 8.0},
	{"at": "lathe", "gives": "rocking_chair", "cost": {"plank": 6}, "seconds": 18.0},
	{"at": "lathe", "gives": "turned_rod", "cost": {"plank": 4, "copper": 2, "gear": 2}, "seconds": 24.0},
	{"at": "sewing", "gives": "charm_otter", "cost": {"fibre": 3}, "seconds": 8.0},
	{"at": "sewing", "gives": "charm_berry", "cost": {"fibre": 3}, "seconds": 8.0},
	{"at": "sewing", "gives": "charm_flower", "cost": {"lavender": 1, "fibre": 2}, "seconds": 8.0},
	{"at": "sewing", "gives": "rug", "cost": {"fibre": 8}, "seconds": 12.0},
	{"at": "sewing", "gives": "bunting", "cost": {"fibre": 4, "rope": 1}, "seconds": 10.0},
	{"at": "sewing", "gives": "plush", "cost": {"fibre": 10}, "seconds": 16.0},
	{"at": "campfire", "gives": "grilled_fish", "cost": {"fish:any": 1}, "seconds": 6.0},
	{"at": "campfire", "gives": "baked_potato", "cost": {"potato": 1}, "seconds": 5.0},
	{"at": "campfire", "gives": "glowcap_skewer", "cost": {"glowcap": 2}, "seconds": 5.0},
	{"at": "campfire", "gives": "fish_stew", "cost": {"fish:any": 2, "potato": 2}, "seconds": 12.0},
	{"at": "campfire", "gives": "eel_noodles", "cost": {"fish:3": 1, "tomato": 2}, "seconds": 12.0},
	{"at": "campfire", "gives": "grump_chili", "cost": {"fish:2": 1, "tomato": 3}, "seconds": 12.0},
	{"at": "campfire", "gives": "lantern_soup", "cost": {"fish:4": 1, "pumpkin": 1}, "seconds": 16.0},
	{"at": "campfire", "gives": "pumpkin_pie", "cost": {"pumpkin": 2, "coconut": 1}, "seconds": 14.0},
	{"at": "kiln", "gives": "charcoal", "cost": {"wood": 2}, "count": 3, "seconds": 11.0},
	{"at": "campfire", "gives": "salted_fish", "cost": {"fish:any": 1, "sea_salt": 1}, "seconds": 8.0},
] + GARDEN_RECIPES
## Saves up to 0.6.1 count recipes by number, and these came in between.
static var new_recipes := GARDEN_RECIPES.size() + 2
static var first_new_recipe := RECIPES.size() - new_recipes

static func _static_init() -> void:
	LIST.merge(Larder.ITEMS)
	Honey.install(LIST)             # before the kitchen makes cuts of every honey
	LIST.merge(RoomFinishes.ITEMS)
	TOOLS.merge(RoomFinishes.TOOLS)
	LIST.merge(AnimalHome.ITEMS)
	SEED_PRICES["egg"] = AnimalHome.EGG_PRICE
	Orchard.install(LIST, SEED_PRICES)                  # fruit is food the kitchen knows
	FieldCrops.install(LIST, CROPS, SEED_PRICES)
	SeaCrops.install(LIST, CROPS, SEED_PRICES)          # the sea farm: beds, animals, kitchen
	SeaFood.install(LIST)
	LIST.merge(SeaAnimals.ITEMS)
	Cookbook.register(LIST)
	LIST.merge(FindData.items())
	LIST.merge(NeighbourPeople.ITEMS)
	LIST.merge(RacePieces.ITEMS)
	PetCatalogue.register(LIST)
	LIST.merge(DiveGear.ITEMS)
	TOOLS.merge(DiveGear.TOOLS)
	LIST.merge(ShipLooks.ITEMS)
	Smores.install(LIST, CROPS, SEED_PRICES)
	BeeWear.install(LIST)
	Baking.install(LIST, CROPS, SEED_PRICES)
	CoupleThings.install(LIST)
	GrowWords.install(LIST)                 # after every dish exists: what each one does
	DeepData.install(LIST)
	DeckData.install_items(LIST)
	SubFittings.install(LIST)
	SeaPower.install(LIST)
	LIST.merge(CafeData.ITEMS)
	StockData.install(LIST)                 # rods for helpers, and spice from the market boat
	NightCards.install(LIST)                # picture cards of the night places, and their globe
	GreatHoard.install(LIST)
	GreatThings.install(LIST)                # big things that can be put up at home: src/great
	Present.install(LIST)
	PlayThings.install(LIST)                # instruments and a kite: src/play
	CrumpetData.install(LIST)
	ScoopData.install(LIST)                  # juice and cones from the beach counter: src/scoop
	ElectricFood.install(LIST, CROPS, SEED_PRICES)      # coffee, cups and waffles: src/electric
	LivelyData.install(LIST)                 # a bag of popcorn: src/lively
	SnowThings.install(LIST)                 # a tray for the hill: src/snow
	for id: String in Baits.LIST:
		var spec: Array = Baits.LIST[id]
		TOOLS[id] = {"name": spec[0], "worn": true, "about": spec[1]}


## Every jar that pays where a recipe asks for "honey". The rule itself is in Honey.
static func honey_kinds() -> Array:
	return Honey.kinds()


static func add_bait_recipes() -> void:
	for id: String in Baits.LIST:
		var spec: Array = Baits.LIST[id]
		var recipe := {"at": spec[2], "gives": id, "cost": spec[3]}
		if spec[2] != "workbench":
			recipe["seconds"] = 12.0
		RECIPES.append(recipe)
	RECIPES.append_array(RoomFinishes.RECIPES)
	RECIPES.append(RacePieces.CUP_RECIPE) # Keep the indices of the earlier recipes.
	RECIPES.append_array(DiveGear.RECIPES)
	RECIPES.append_array(ShipLooks.RECIPES)
	RECIPES.append_array(SeaPower.RECIPES)


## Garden days in good conditions. Mods may still give a duration in seconds.
static var CROPS := {
	"potato": {"name": "Potato", "days": 0.49, "gives": {"potato": 5, "seed_potato": 1}},
	"tomato": {"name": "Tomato", "days": 0.64, "liking": "thirsty", "gives": {"tomato": 6, "seed_tomato": 1}},
	"flax": {"name": "Flax", "days": 0.32, "liking": "dry", "gives": {"fibre": 8, "seed_flax": 1}},
	"pumpkin": {"name": "Pumpkin", "days": 1.15, "liking": "thirsty", "gives": {"pumpkin": 4, "seed_pumpkin": 1}},
	"carrot": {"name": "Carrot", "days": 0.39, "gives": {"carrot": 5, "seed_carrot": 1}},
	"pea": {"name": "Peas", "days": 0.34, "gives": {"pea": 5, "seed_pea": 1}},
	"daisy": {"name": "Daisy", "days": 0.31, "gives": {"daisy": 4}},
	"poppy": {"name": "Poppy", "days": 0.35, "gives": {"poppy": 4}},
	"tulip": {"name": "Tulip", "days": 0.39, "gives": {"tulip": 4}},
	"sunflower": {"name": "Sunflower", "days": 0.48, "liking": "dry", "gives": {"sunflower": 4}},
	"bluebell": {"name": "Bluebell", "days": 0.38, "gives": {"bluebell": 4}},
	"lavender": {"name": "Lavender", "days": 0.41, "liking": "dry", "gives": {"lavender": 4}},
	"peachbloom": {"name": "Peachbloom", "days": 0.40, "gives": {"peachbloom": 4}},
	"plum_bell": {"name": "Plum bell", "days": 0.41, "gives": {"plum_bell": 4}},
	"honey_spire": {"name": "Honey spire", "days": 0.43, "liking": "dry", "gives": {"honey_spire": 4}},
	"glow": {"name": "Glow bait", "days": 0.50, "gives": {"glow_bait": 3}, "wet": true},
	"glowcap": {"name": "Glowcap", "days": 0.37, "gives": {"glowcap": 5}, "dark": true},
}

static var SEED_PRICES := {"seed_potato": 8, "seed_flax": 10, "seed_tomato": 16, "seed_pumpkin": 40, "seed_carrot": 12, "seed_pea": 14}


static func is_gear(id: String) -> bool:
	return TOOLS.has(id)


static func name_of(id: String) -> String:
	if id.begins_with("catch:"):
		return Cookbook.name_of(id)
	if id.begins_with("fish:"):
		var kind := id.trim_prefix("fish:")
		return "Any fish" if kind == "any" else str(FishDB.LIST[kind.to_int()].name)
	if id == "glow_bait":
		return "Glow bait"
	if not LIST.has(id) and not Goods.learn(id) and not PrintLooks.learn(id):
		OwnDish.learn(id)
	return TOOLS[id].name if TOOLS.has(id) else LIST[id].name


## Flowers double as paint. In the order they're stored in saves.
const FLOWERS := ["daisy", "poppy", "tulip", "sunflower", "bluebell", "lavender", "peachbloom", "plum_bell", "honey_spire"]


## The crop a pack item grows into, and back.
static func seed_of(crop: String) -> String:
	if crop == "glow":
		return "glow_bait"
	for id: String in LIST:
		if LIST[id].get("crop", "") == crop:
			return id
	return ""


static func recipes_at(station: String) -> Array:
	return RECIPES.filter(func(r: Dictionary) -> bool: return r.at == station)


static func list_text(items: Dictionary) -> String:
	var parts := PackedStringArray()
	for id: String in items:
		parts.append("%d %s" % [items[id], name_of(id).to_lower()])
	return ", ".join(parts)


static var _icons := {}


## A model of the item, about 1 unit across, for icons and for holding.
static func mesh_of(id: String) -> Mesh:
	if id == "kelp":
		return mesh_of("weed")
	if id.begins_with("piece:"):
		return Pieces.sample(id.trim_prefix("piece:"))
	if id == PetCatalogue.TREAT or id in PetCatalogue.HATS:
		return PetHats.mesh(id)
	if id.begins_with("catch:"):
		return KitchenLooks.ingredient_mesh(id)
	if not LIST.has(id) and not Goods.learn(id) and not PrintLooks.learn(id):
		OwnDish.learn(id)               # a dish of somebody's own says itself what it is
	var food: Dictionary = LIST.get(id, {})
	if food.has("dish"):
		return DishLooks.mesh(food.dish)
	if id == Cookbook.PREP_PAN or food.has("pan_load"):
		return KitchenLooks.prep_mesh(food.get("ingredient", ""))
	if food.has("ingredient"):
		return KitchenLooks.chopped_mesh(food.ingredient, KitchenRules.CUTS)
	if id.begins_with("fish:"):
		var kind := id.trim_prefix("fish:")
		return FishMesh.get_mesh(0 if kind == "any" else kind.to_int())
	if not _icons.has(id):
		_icons[id] = _build(id)
	return _icons[id]


## A round plate with a rim, for what comes off the campfire.
static func _plate(k: MeshKit) -> void:
	k.rod(Vector3(0, -0.235, 0), Vector3(0, -0.2, 0), 0.32, 0.47, 18, Color("e6d9c2"))
	k.rod(Vector3(0, -0.2, 0), Vector3(0, -0.178, 0), 0.47, 0.47, 18, Color("fbf4e6"))
	k.rod(Vector3(0, -0.178, 0), Vector3(0, -0.172, 0), 0.37, 0.37, 18, Color("f0e5d0"))


static func _build(id: String) -> ArrayMesh:
	if OwnPlants.is_item(id):
		return OwnPlantLooks.item(id)
	if id == Present.BOX or Present.is_one(id):
		return GiftThings.item(id)
	if PlayThings.ITEMS.has(id) or id.begins_with("kite:"):
		return PlayThings.item_mesh(id)
	if ScoopData.treat(id):
		return ScoopLooks.treat(id)
	if SnowThings.ITEMS.has(id):
		return SnowThings.item_mesh(id)
	if Goods.is_one(id):                     # a jar with a company's label on it: src/trade
		return GoodsLooks.item(id)
	if PrintLooks.is_one(id):                # printed at home: src/printing
		return PrintLooks.mesh(id)
	var given := MeshKit.new()
	if CoupleLooks.item(given, id):
		return given.commit()
	if ShipLooks.ITEMS.has(id):
		return ShipLooks.item_mesh(id)
	if SubFittings.of_item(id):
		return SubFittingModels.item_mesh(SubFittings.of_item(id))
	if DiveGear.TOOLS.has(id) or DiveGear.ITEMS.has(id):
		return DiveLooks.item(id)
	if Baits.LIST.has(id):
		return Baits.mesh(id)
	if id == DeckData.DRIED:
		return DeckModels.dried_fish()
	if id.begins_with("gear:"):
		return TackleLooks.gear_mesh(id.trim_prefix("gear:"))
	if id in ["crystal_axe", "crystal_pick"]:
		return TackleLooks.crystal_tool(id == "crystal_axe")
	if LIST.has(id) and LIST[id].has("model"):
		return ModModel.build(LIST[id].model)
	if LIST.has(id) and LIST[id].has("place"):
		return Pieces.sample(LIST[id].place)
	var k := MeshKit.new()
	if ToolLooks.build(k, id):
		return k.commit()
	if NeighbourPeople.ITEMS.has(id):
		NeighbourLooks.knit(k)
		return k.commit()
	if id in GardenLooks.ITEMS:
		GardenLooks.item(k, id)
		return k.commit()
	if IsleCraft.crop(k, id, Vector3.DOWN * 0.24, 1.5):
		return k.commit()
	if AnimalModels.item(k, id):
		return k.commit()
	if Honey.jar(k, id) or BeeWear.item(k, id) or Larder.shape(k, id) or FindLooks.item(k, id):
		return k.commit()
	if CafeLooks.item(k, id) or CrumpetModel.item(k, id):
		return k.commit()
	if id == LivelyData.BAG:
		PopcornLooks.bag(k)
		k.soften()
		return k.commit()
	if SmoresLooks.item(k, id) or BakeLooks.item(k, id):
		return k.commit()
	if OrchardLooks.item(k, id) or FieldCropLooks.item(k, id) or DrinkLooks.item(k, id):
		return k.commit()
	if DeepLooks.item(k, id) or SeaFarmLooks.item(k, id):
		return k.commit()
	if LIST.has(id) and LIST[id].has("charm"):
		Cute.charm(k, LIST[id].charm)
		return k.commit()
	if id in FLOWERS:
		for i in 3:
			Plants.flower(k, id, Vector3(-0.16 + i * 0.16, -0.46, 0.05 * (i % 2)), 1.5 + 0.2 * (i % 2), i * 1.3)
		return k.commit()
	var bark := Color("9a7350")
	var wood := Color("c4986a")
	var grey := Color("8f9098")
	var copper := Color("e08a4f")
	match id:
		"wood":
			for p: Vector3 in [Vector3(0, -0.16, 0.16), Vector3(0, -0.16, -0.16), Vector3(0, 0.12, 0)]:
				k.rod(p - Vector3(0.42, 0, 0), p + Vector3(0.42, 0, 0), 0.16, 0.15, 7, bark)
				k.rod(p + Vector3(0.421, 0, 0), p + Vector3(0.43, 0, 0), 0.12, 0.12, 7, Color("e8d3a8"))
		"plank":
			for i in 3:
				k.box(Vector3(0, -0.14 + i * 0.13, 0.04 * i), Vector3(0.95, 0.1, 0.3), wood.lightened(0.06 * i), Basis(Vector3.UP, 0.12 * i))
		"stone":
			k.blob(Vector3(-0.12, -0.05, 0), Vector3(0.36, 0.27, 0.3), grey, 4, 6, 0.0)
			k.blob(Vector3(0.28, -0.14, 0.12), Vector3(0.2, 0.17, 0.2), grey.darkened(0.12), 4, 5)
		"fibre":
			for i in 7:
				var a := i * 0.9
				k.fin(Vector3(cos(a) * 0.08, -0.4, sin(a) * 0.08), Vector3(cos(a) * 0.34, 0.42, sin(a) * 0.34), Vector3(cos(a + 0.5) * 0.12, -0.38, sin(a + 0.5) * 0.12), Color("8fbf55").lightened(0.04 * i))
			k.rod(Vector3(0, -0.22, 0), Vector3(0, -0.12, 0), 0.15, 0.15, 6, Color("d8c27a"))
		"rope":
			for i in 14:
				var a := TAU * i / 14.0
				var b := TAU * (i + 1) / 14.0
				for r: float in [0.36, 0.25]:
					k.rod(Vector3(cos(a) * r, (0.36 - r), sin(a) * r), Vector3(cos(b) * r, (0.36 - r), sin(b) * r), 0.07, 0.07, 5, Color("d8c27a") if i % 2 else Color("c2a95e"))
		"sand":
			k.rod(Vector3(0, -0.28, 0), Vector3(0, 0.12, 0), 0.44, 0.06, 8, Color("f0dca8"))
		"glass":
			k.box(Vector3.ZERO, Vector3(0.7, 0.8, 0.07), Color("a9e4ea"), Basis(Vector3.UP, 0.4))
			k.box(Vector3(0.08, 0.1, 0.05), Vector3(0.1, 0.5, 0.03), Color("f2ffff"), Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, -0.6))
		"copper_ore":
			k.blob(Vector3.ZERO, Vector3(0.4, 0.33, 0.36), grey.darkened(0.25), 4, 6)
			for p: Vector3 in [Vector3(-0.2, 0.2, 0.2), Vector3(0.18, 0.06, 0.3), Vector3(0.1, 0.3, 0.02), Vector3(-0.3, -0.05, 0.15)]:
				k.box(p, Vector3.ONE * 0.16, copper, Basis(Vector3.ONE.normalized(), 0.7))
		"copper":
			for p: Vector3 in [Vector3(-0.2, -0.12, 0), Vector3(0.22, -0.12, 0.04), Vector3(0, 0.1, 0.02)]:
				k.box(p, Vector3(0.36, 0.18, 0.62), copper, Basis(Vector3.UP, p.x * 0.3))
		"scrap":
			k.box(Vector3(-0.1, 0, 0), Vector3(0.6, 0.08, 0.5), Color("7c6f74"), Basis(Vector3.BACK, 0.5))
			k.box(Vector3(0.15, -0.05, 0.1), Vector3(0.5, 0.07, 0.4), Color("a5624a"), Basis(Vector3.BACK, -0.6))
			k.rod(Vector3(-0.3, -0.25, 0.2), Vector3(0.4, 0.2, 0.25), 0.05, 0.05, 6, Color("8d98a8"))
		"gear":
			k.rod(Vector3(0, 0, -0.08), Vector3(0, 0, 0.08), 0.3, 0.3, 10, Color("e0a060"))
			for i in 8:
				var a := i * TAU / 8.0
				k.box(Vector3(cos(a), sin(a), 0) * 0.35, Vector3(0.16, 0.13, 0.16), Color("d08a4a"), Basis(Vector3.BACK, a))
			k.rod(Vector3(0, 0, -0.1), Vector3(0, 0, 0.1), 0.1, 0.1, 8, Color("5b4636"))
		"circuit":
			k.box(Vector3.ZERO, Vector3(0.8, 0.07, 0.6), Color("2f8f6a"))
			for i in 5:
				k.box(Vector3(-0.28 + 0.14 * i, 0.06, -0.15 + 0.1 * (i % 3)), Vector3(0.1, 0.07, 0.12), Color("2a2233") if i % 2 else Color("d8dde2"))
			for i in 4:
				k.box(Vector3(0, 0.04, -0.22 + 0.14 * i), Vector3(0.7, 0.015, 0.02), Color("ffcf5c"))
		"filament":
			for z: float in [-0.14, 0.14]:
				k.rod(Vector3(0, 0, z - 0.02), Vector3(0, 0, z + 0.02), 0.42, 0.42, 12, Color("3a4152"))
			k.rod(Vector3(0, 0, -0.12), Vector3(0, 0, 0.12), 0.34, 0.34, 12, Color("f58fb0"))
			k.rod(Vector3(0, 0, -0.17), Vector3(0, 0, 0.17), 0.12, 0.12, 8, Color("f3ead8"))
		"lure":
			k.blob(Vector3.ZERO, Vector3(0.34, 0.14, 0.12), Color("f58fb0"), 5, 7, 0.0, null, Color("fff0b8"))
			k.fin(Vector3(0.3, 0, 0), Vector3(0.52, 0.16, 0), Vector3(0.52, -0.16, 0), Color("f7c23a"))
			k.box(Vector3(-0.2, 0.05, 0.1), Vector3.ONE * 0.06, Color("17121f"))
			k.rod(Vector3(0.0, -0.12, 0), Vector3(0.02, -0.34, 0), 0.02, 0.02, 4, Color("8d98a8"))
			k.rod(Vector3(0.02, -0.34, 0), Vector3(0.14, -0.26, 0), 0.02, 0.005, 4, Color("8d98a8"))
		"turned_rod":
			k.rod(Vector3(-0.38, -0.42, 0), Vector3(-0.2, -0.2, 0), 0.07, 0.05, 8, Color("8a4f33"))
			k.rod(Vector3(-0.2, -0.2, 0), Vector3(0.4, 0.44, 0), 0.04, 0.012, 6, Color("c98a55"))
			k.blob(Vector3(-0.2, -0.26, 0.06), Vector3(0.12, 0.12, 0.08), Color("e0a060"), 4, 8)
		"paper_roll", "paper_roller":
			RoomFurniture.roller(k, id == "paper_roller")
		"brush":
			k.rod(Vector3(0, -0.48, 0), Vector3(0, 0.12, 0), 0.05, 0.035, 6, Color("c98a55"))
			k.rod(Vector3(0, 0.12, 0), Vector3(0, 0.22, 0), 0.06, 0.06, 6, Color("8d98a8"))
			k.rod(Vector3(0, 0.22, 0), Vector3(0, 0.46, 0), 0.08, 0.02, 6, Color("f58fb0"))
		"crystal":
			for i in 4:
				var a := i * 1.6
				var lean := Vector3(cos(a), 0, sin(a)) * 0.2 * minf(i, 1.0)
				k.rod(Vector3(0, -0.35, 0) + lean * 0.4, Vector3(0, 0.15 - 0.1 * i, 0) + lean, 0.13, 0.11, 5, MeshKit.glow(Color("8fd8ff"), 0.4))
				k.rod(Vector3(0, 0.15 - 0.1 * i, 0) + lean, Vector3(0, 0.46 - 0.14 * i, 0) + lean * 1.2, 0.11, 0.0, 5, MeshKit.glow(Color("c8f0ff"), 0.4))
		"glowcap":
			for i in 3:
				var p := Vector3(-0.22 + i * 0.22, -0.35, 0.1 * (i % 2))
				k.rod(p, p + Vector3(0, 0.3 + 0.12 * i, 0), 0.05, 0.04, 5, Color("cfe0d8"))
				k.rod(p + Vector3(0, 0.28 + 0.12 * i, 0), p + Vector3(0, 0.46 + 0.12 * i, 0), 0.2, 0.04, 8, MeshKit.glow(Color("5fe0b0"), 0.5))
		"glowcap_skewer":
			k.rod(Vector3(-0.45, -0.2, 0), Vector3(0.45, 0.2, 0), 0.025, 0.025, 4, Color("a87a50"))
			for i in 3:
				var p := Vector3(-0.22 + i * 0.22, -0.1 + i * 0.1, 0)
				k.rod(p, p + Vector3(0, 0.16, 0), 0.15, 0.04, 8, Color("6fb892").darkened(0.1 * i))
		"rebreather":
			for s: float in [-0.2, 0.2]:
				k.rod(Vector3(s, -0.4, 0), Vector3(s, 0.2, 0), 0.15, 0.15, 8, Color("e08a4f"))
				k.rod(Vector3(s, 0.2, 0), Vector3(s, 0.32, 0), 0.15, 0.06, 8, Color("c2743c"))
			k.rod(Vector3(0, -0.1, 0.16), Vector3(0, 0.18, 0.16), 0.1, 0.02, 5, MeshKit.glow(Color("8fd8ff"), 0.8))
			k.rod(Vector3(-0.2, 0.32, 0), Vector3(0.2, 0.42, 0.1), 0.04, 0.04, 5, Color("2c3f63"))
		"coconut":
			k.blob(Vector3.ZERO, Vector3(0.36, 0.34, 0.36), Color("7a5233"), 5, 7)
			for p: Vector3 in [Vector3(-0.1, 0.12, 0.31), Vector3(0.1, 0.12, 0.31), Vector3(0, -0.03, 0.34)]:
				k.box(p, Vector3.ONE * 0.07, Color("3c2618"))
		"potato":
			k.blob(Vector3.ZERO, Vector3(0.42, 0.28, 0.3), Color("c99a5e"), 5, 7)
			k.box(Vector3(0.1, 0.12, 0.25), Vector3.ONE * 0.05, Color("8a6238"))
		"tomato":
			k.blob(Vector3.ZERO, Vector3(0.36, 0.31, 0.36), Color("e2483a"), 5, 8)
			for i in 5:
				var a := i * TAU / 5.0
				k.fin(Vector3(0, 0.3, 0), Vector3(cos(a) * 0.24, 0.32, sin(a) * 0.24), Vector3(cos(a + 0.5) * 0.08, 0.3, sin(a + 0.5) * 0.08), Color("5c9e48"))
		"pumpkin":
			for i in 6:
				var a := i * TAU / 6.0
				k.blob(Vector3(cos(a) * 0.17, 0, sin(a) * 0.17), Vector3(0.24, 0.31, 0.24), Color("ee8a2c") if i % 2 else Color("e07a20"), 5, 6)
			k.rod(Vector3(0, 0.25, 0), Vector3(0.06, 0.46, 0), 0.06, 0.04, 5, Color("5f7d3a"))
		"seed_potato", "seed_tomato", "seed_pumpkin", "seed_flax":
			var c: Color = {"seed_potato": Color("c99a5e"), "seed_tomato": Color("e2483a"), "seed_pumpkin": Color("ee8a2c"), "seed_flax": Color("6f9be0")}[id]
			k.box(Vector3(0, -0.05, 0), Vector3(0.56, 0.66, 0.14), Color("f3ead8"))
			k.box(Vector3(0, 0.33, 0), Vector3(0.6, 0.12, 0.16), c.darkened(0.15))
			k.blob(Vector3(0, -0.06, 0.07), Vector3(0.17, 0.17, 0.05), c, 4, 7)
		"glow_bait":
			k.blob(Vector3.ZERO, Vector3(0.28, 0.34, 0.28), MeshKit.glow(Color("ffb52e"), 0.5), 5, 7)
			k.rod(Vector3(0, -0.45, 0), Vector3(0, -0.28, 0), 0.07, 0.05, 5, Color("6b5a3a"))
		"charcoal", "sea_salt":
			WaterLooks.ingredient(k, id)
		"grilled_fish", "salted_fish":
			_plate(k)
			var skin := Color("c98243")
			k.blob(Vector3(-0.06, -0.09, 0.0), Vector3(0.31, 0.10, 0.17), skin, 5, 10)
			k.blob(Vector3(-0.27, -0.09, 0.0), Vector3(0.13, 0.09, 0.13), skin.lightened(0.10), 5, 9)       # the head
			for s: float in [-1.0, 1.0]:
				k.blob(Vector3(0.28, -0.1, s * 0.045), Vector3(0.09, 0.03, 0.055), skin.darkened(0.18), 4, 8)
				k.blob(Vector3(0.37, -0.1, s * 0.1), Vector3(0.075, 0.025, 0.07), skin.darkened(0.25), 4, 8)
			k.blob(Vector3(-0.29, -0.015, 0.03), Vector3(0.035, 0.02, 0.035), Color("fff8ea"), 4, 7)
			k.blob(Vector3(-0.29, 0.0, 0.03), Vector3(0.016, 0.012, 0.016), Color("2b1a12"), 3, 6)
			for i in 3:
				k.blob(Vector3(-0.13 + i * 0.12, 0.0 - 0.012 * absi(i - 1), 0), Vector3(0.018, 0.012, 0.13 - 0.02 * absi(i - 1)), Color("5e3518"), 3, 6)
			k.rod(Vector3(0.1, -0.165, 0.29), Vector3(0.1, -0.14, 0.29), 0.09, 0.09, 10, Color("ffe07a"))       # a slice of something sour
			k.rod(Vector3(0.1, -0.142, 0.29), Vector3(0.1, -0.135, 0.29), 0.065, 0.065, 10, Color("fff3b8"))
			if id == "salted_fish":
				WaterLooks.season(k)
		"baked_potato":
			_plate(k)
			k.blob(Vector3(0, -0.05, 0), Vector3(0.34, 0.2, 0.24), Color("b5803f"), 5, 9)
			k.blob(Vector3(0, 0.12, 0), Vector3(0.2, 0.05, 0.08), Color("fff0b8"), 4, 8)
		"fish_stew", "eel_noodles", "grump_chili", "lantern_soup":
			var c: Color = {"fish_stew": Color("e0b870"), "eel_noodles": Color("cfe39a"), "grump_chili": Color("c9402f"), "lantern_soup": MeshKit.glow(Color("7dffcf"), 0.35)}[id]
			k.rod(Vector3(0, -0.28, 0), Vector3(0, 0.06, 0), 0.24, 0.45, 9, Color("4fa3a5"))
			k.rod(Vector3(0, 0.05, 0), Vector3(0, 0.08, 0), 0.4, 0.4, 9, c)
			for i in 4:
				k.box(Vector3(cos(i * 1.7) * 0.2, 0.11, sin(i * 1.7) * 0.2), Vector3(0.12, 0.07, 0.1), Color("f7e9c8") if i % 2 else c.darkened(0.25), Basis(Vector3.UP, i))
		"pumpkin_pie":
			k.rod(Vector3(0, -0.18, 0), Vector3(0, 0.0, 0), 0.36, 0.45, 10, Color("d9a05a"))
			k.rod(Vector3(0, 0.0, 0), Vector3(0, 0.04, 0), 0.38, 0.36, 10, Color("e8892f"))
			k.blob(Vector3(0, 0.07, 0), Vector3(0.12, 0.09, 0.12), Color("fff8ea"), 4, 6)
		"can":
			k.rod(Vector3(0, -0.3, 0), Vector3(0, 0.12, 0), 0.27, 0.24, 8, wood)
			k.rod(Vector3(0, -0.2, 0), Vector3(0, -0.14, 0), 0.28, 0.28, 8, copper.darkened(0.2))
			k.rod(Vector3(0.2, -0.15, 0), Vector3(0.52, 0.2, 0), 0.05, 0.04, 5, wood.darkened(0.15))
			k.rod(Vector3(0.5, 0.18, 0), Vector3(0.58, 0.26, 0), 0.05, 0.11, 6, wood.darkened(0.2))
			k.rod(Vector3(-0.2, 0.1, 0), Vector3(0, 0.4, 0), 0.035, 0.035, 5, Color("d8c27a"))
			k.rod(Vector3(0.2, 0.1, 0), Vector3(0, 0.4, 0), 0.035, 0.035, 5, Color("d8c27a"))
		"big_pack":
			k.box(Vector3(0, -0.05, 0), Vector3(0.6, 0.7, 0.34), Color("c98a55"))
			k.box(Vector3(0, 0.24, 0.02), Vector3(0.64, 0.2, 0.4), Color("a86c3d"))
			k.box(Vector3(0, -0.15, 0.2), Vector3(0.36, 0.28, 0.1), Color("a86c3d"))
		"flippers":
			for s: float in [-0.22, 0.22]:
				k.box(Vector3(s, 0.24, 0), Vector3(0.2, 0.3, 0.16), Color("2c3f63"))
				k.fin(Vector3(s - 0.06, 0.1, 0.02), Vector3(s - 0.2, -0.45, 0.02), Vector3(s + 0.2, -0.45, 0.02), Color("3aa6a8"))
				k.fin(Vector3(s - 0.06, 0.1, 0.02), Vector3(s + 0.2, -0.45, 0.02), Vector3(s + 0.06, 0.1, 0.02), Color("3aa6a8"))
		"rod":
			k.rod(Vector3(-0.35, -0.42, 0), Vector3(0.38, 0.42, 0), 0.04, 0.015, 5, Color("e2604f"))
			k.blob(Vector3(-0.2, -0.3, 0.05), Vector3(0.1, 0.1, 0.07), Color("8d98a8"), 4, 7)
			k.rod(Vector3(0.38, 0.42, 0), Vector3(0.38, -0.1, 0), 0.008, 0.008, 4, Color.WHITE)
			k.blob(Vector3(0.38, -0.15, 0), Vector3.ONE * 0.08, Color("ff4b3e"), 4, 6)
	return k.commit() if not k.verts.is_empty() else ArrayMesh.new()      # something from a mod that is gone looks like nothing
