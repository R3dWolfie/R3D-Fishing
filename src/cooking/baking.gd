class_name Baking
## Wheat, flour, the mixing bowl and the oven. Every bake is one row in BAKES, so more can join later.

const CROP := "wheat"
const SEED := "seed_wheat"
const FLOUR := "flour"
const PRICE := 10
const HAND_PIECES := ["oven", "flour_mill", "mixing_bowl"]
## Everything the kitchen code treats as baking, the spark mill too.
const PIECES := HAND_PIECES + [SparkMill.KIND] + ElectricData.BAKES
## These stand on a table or counter, like the chopping board.
const ON_TABLE := ["flour_mill", "mixing_bowl", SparkMill.KIND] + ElectricData.SMALL
const SLICES := 6
const TRAY := 4
const FALLBACK := "odd_buns"
## Fish pies take any fish you've caught.
const ANY_FISH := "catch:any"
## Things that go in a bowl besides fresh food.
const PANTRY := {"flour": Color("f7efdf"), "chocolate": Color("6b3f2c"), "cocoa_beans": Color("7a4a33")}

const ITEMS := {
	"wheat": {"name": "Wheat", "hold": true, "about": "Pour it into a hand mill and turn the stone for flour"},
	"seed_wheat": {"name": "Wheat seeds", "crop": "wheat", "about": "Likes a dry bed. Golden in about half a day"},
	"flour": {"name": "Flour", "hold": true, "about": "Goes into a mixing bowl"},
}
const CROP_SPEC := {"name": "Wheat", "days": 0.45, "liking": "dry", "gives": {"wheat": 5, "seed_wheat": 1}}

const PIECE_LIST := {
	"oven": {"name": "Clay oven", "tab": "Home", "slot": "free", "cost": {"stone": 14, "sand": 4, "copper": 2}, "size": Vector3(1.56, 1.92, 1.56), "dry": true, "about": "Bake over wood or charcoal"},
	"flour_mill": {"name": "Hand mill", "tab": "Home", "slot": "free", "cost": {"stone": 4, "plank": 1}, "size": Vector3(0.62, 0.42, 0.38), "small": true, "dry": true, "about": "Put it on a table or counter"},
	"mixing_bowl": {"name": "Mixing bowl", "tab": "Home", "slot": "free", "cost": {"plank": 2, "sand": 2, "copper": 1}, "size": Vector3(0.73, 0.30, 0.41), "small": true, "dry": true, "about": "Put it on a table or counter"},
}
const IDEAS := {
	"baking": {"name": "Baking", "price": 150, "needs": "kitchen_craft", "branch": "Home", "card": Vector2i(2, 2), "pieces": HAND_PIECES},
}

## tin: loaf, cake, pie or tray. Loaves, cakes and pies come out whole and cut into SLICES on a
## table; a tray gives TRAY pieces. crust and crumb colour the bake, top the icing or filling,
## deco picks a little decoration in BakeLooks (a new pie can use "lattice" with its own top).
const BAKES := {
	"bread_loaf": {"name": "Bread loaf", "slice": "Slice of bread", "tin": "loaf", "needs": ["flour", "egg"], "buff": "full",
		"crust": "d48f4b", "crumb": "f8e7c4", "top": "e9b26b", "deco": "score"},
	"potato_bread": {"name": "Potato bread", "slice": "Slice of potato bread", "tin": "loaf", "needs": ["flour", "potato"], "buff": "full",
		"crust": "c9864c", "crumb": "f3dcab", "top": "f7efdf", "deco": "dust"},
	"honey_cake": {"name": "Honey cake", "slice": "Slice of honey cake", "tin": "cake", "needs": ["flour", "egg", "honey"], "buff": "legs",
		"crust": "c47f45", "crumb": "f5cf86", "top": "f4aa1e", "deco": "bee"},
	"carrot_cake": {"name": "Carrot cake", "slice": "Slice of carrot cake", "tin": "cake", "needs": ["flour", "carrot", "egg", "honey"], "buff": "eyes",
		"crust": "c57a43", "crumb": "e6a56a", "top": "fff2e0", "deco": "carrots"},
	"chocolate_cake": {"name": "Chocolate cake", "slice": "Slice of chocolate cake", "tin": "cake", "needs": ["flour", "egg", "chocolate"], "buff": "full",
		"crust": "6e4230", "crumb": "8c5a40", "top": "54301f", "deco": "cocoa"},
	"pumpkin_pie": {"name": "Pumpkin pie", "slice": "Slice of pumpkin pie", "tin": "pie", "needs": ["flour", "pumpkin", "egg"], "buff": "legs",
		"crust": "e0a660", "crumb": "f09a45", "top": "ef8f3c", "deco": "cream"},
	"fish_pie": {"name": "Fish pie", "slice": "Slice of fish pie", "tin": "pie", "needs": ["flour", "potato", ANY_FISH], "buff": "lungs",
		"crust": "e5ad63", "crumb": "f5e2bb", "top": "ebba6c", "deco": "fish"},
	"honey_buns": {"name": "Honey buns", "one": "Honey bun", "tin": "tray", "needs": ["flour", "honey"], "buff": "legs",
		"crust": "dc9442", "crumb": "f6d79c", "top": "f2ad2c", "deco": "glaze"},
	"cocoa_cookies": {"name": "Cocoa cookies", "one": "Cocoa cookie", "tin": "tray", "needs": ["flour", "chocolate", "honey"], "buff": "grip",
		"crust": "a06a43", "crumb": "c48d5c", "top": "4f2c1d", "deco": "chips"},
	"coconut_macaroons": {"name": "Coconut macaroons", "one": "Coconut macaroon", "tin": "tray", "needs": ["coconut", "egg", "honey"], "buff": "lungs",
		"crust": "e6b878", "crumb": "fff4e2", "top": "fffaf0", "deco": "toasted"},
	# Fruit from the orchard and corn from the summer beds.
	"apple_pie": {"name": "Apple pie", "slice": "Slice of apple pie", "tin": "pie", "needs": ["flour", "apple", "honey"], "buff": "full",
		"crust": "e2a85e", "crumb": "f3d58c", "top": "f2c070", "deco": "lattice"},
	"cherry_tart": {"name": "Cherry tart", "slice": "Slice of cherry tart", "tin": "pie", "needs": ["flour", "cherry", "egg"], "buff": "eyes",
		"crust": "e4ad66", "crumb": "c23a4a", "top": "b3223a", "deco": "lattice"},
	"lemon_cake": {"name": "Lemon cake", "slice": "Slice of lemon cake", "tin": "cake", "needs": ["flour", "egg", "lemon", "honey"], "buff": "lungs",
		"crust": "d9a24f", "crumb": "fbe9a0", "top": "fff1a8", "deco": "lemons"},
	"corn_bread": {"name": "Corn bread", "slice": "Slice of corn bread", "tin": "loaf", "needs": ["flour", "sweetcorn"], "buff": "full",
		"crust": "d99a3c", "crumb": "f6d468", "top": "e8b04a", "deco": "score"},
	"odd_buns": {"name": "Odd buns", "one": "Odd bun", "tin": "tray", "needs": [], "buff": "full",
		"crust": "cf9a5e", "crumb": "eccb93", "top": "d9aa6e", "deco": "lumps"},
}
const TIN_NAMES := {"loaf": "loaf tin", "cake": "round cake tin", "pie": "pie dish", "tray": "baking tray"}
const ADORED_THANKS := "Honey cake. With a little bee on top. I'm going to sit down and have this slowly."


static func install(list: Dictionary, crops: Dictionary, prices: Dictionary) -> void:
	list.merge(ITEMS)
	crops[CROP] = CROP_SPEC.duplicate(true)
	prices[SEED] = PRICE
	for bake: String in BAKES:
		var spec: Dictionary = BAKES[bake]
		list[tin_item(bake)] = {"name": spec.name + " tin", "hold": true, "tin": bake,
			"about": "Batter in a %s. Put it in a lit oven" % TIN_NAMES[spec.tin]}
		for n in range(1, 4):
			var stars := "%d %s" % [n, "star" if n == 1 else "stars"]
			if spec.tin == "tray":
				list[item(bake, n)] = {"name": spec.one, "dish": dish_id("piece", bake, n), "stars": n, "bake": bake,
					"food": 12 + n * 5, "buff": spec.buff, "buff_seconds": 120.0 + 70.0 * n, "about": stars}
			else:
				list[item(bake, n)] = {"name": spec.name, "dish": dish_id("whole", bake, n), "stars": n, "bake": bake, "whole": true,
					"hold": true, "about": "%s. Set it on a table to share six slices" % stars}
				list[slice_item(bake, n)] = {"name": spec.slice, "dish": dish_id("slice", bake, n), "stars": n, "bake": bake,
					"food": 15 + n * 6, "buff": spec.buff, "buff_seconds": 140.0 + 80.0 * n, "about": stars}


## What the table says about a bake, or about one somebody thought of.
static func spec(bake: String) -> Dictionary:
	return BAKES[bake] if BAKES.has(bake) else (OwnDish.bake_spec(bake) if OwnDish.is_key(bake) else {})


static func tin_item(bake: String) -> String:
	return "tin_" + bake


static func item(bake: String, stars: int) -> String:
	if bake.begins_with(OwnDish.MARK):
		return Cookbook.meal(bake, stars)
	return "bake_%s_%d" % [bake, stars]


static func slice_item(bake: String, stars: int) -> String:
	return "slice_%s_%d" % [bake, stars]


## The look of a bake on a plate: "whole:honey_cake:3", "slice:...", "piece:...".
static func dish_id(form: String, bake: String, stars: int) -> String:
	return "%s:%s:%d" % [form, bake, stars]


static func whole(id: String) -> bool:
	return Items.LIST.get(id, {}).get("whole", false)


static func slice_of(whole_id: String) -> String:
	var info: Dictionary = Items.LIST.get(whole_id, {})
	return slice_item(info.get("bake", ""), info.get("stars", 1)) if info.get("whole", false) else ""


## Which bake an item belongs to, "" for anything else.
static func family(id: String) -> String:
	return Items.LIST.get(id, {}).get("bake", "")


## The one place that decides what an ingredient counts as in a bowl.
static func kind_of(id: String) -> String:
	if id.begins_with("catch:"):
		return ANY_FISH
	return Honey.plain(Items.LIST.get(id, {}).get("ingredient", id))


static func bowl_food(id: String) -> bool:
	var raw: String = Honey.plain(Items.LIST.get(id, {}).get("ingredient", id))
	return PANTRY.has(raw) or Cookbook.fresh(raw)


static func pick(contents: Array) -> String:
	if contents.is_empty():
		return ""
	var have: Array = contents.map(func(f: Dictionary) -> String: return kind_of(f.id))
	have.sort()
	for key: String in BAKES:
		var need: Array = BAKES[key].needs.duplicate()
		if need.is_empty() or need.size() != have.size():
			continue
		need.sort()
		if need == have:
			return key
	var own := OwnDish.key_for("oven", contents.map(func(f: Dictionary) -> String: return f.id))
	return own if not own.is_empty() else FALLBACK


static func color_of(id: String) -> Color:
	var raw: String = Items.LIST.get(id, {}).get("ingredient", id)
	return PANTRY.get(raw, Cookbook.food_color(raw))


## Batter takes its colour from what went in. Flour pales it the way it does in a real bowl.
static func batter(contents: Array) -> Color:
	if contents.is_empty():
		return Color("f3e2c2")
	var sum := Color(0, 0, 0)
	var weight := 0.0
	for f: Dictionary in contents:
		var w := 1.2 if kind_of(f.id) == FLOUR else 1.0
		var c := color_of(f.id)
		sum += Color(c.r * w, c.g * w, c.b * w)
		weight += w
	var mixed := Color(sum.r / weight, sum.g / weight, sum.b / weight)
	return mixed.lerp(Color("fbf1dc"), 0.12)


static func learned_key(bake: String) -> String:
	return "bake:" + bake


static func known(bake: String) -> bool:
	return Save.kitchen_learned.has(learned_key(bake))


## Bakes in a neighbour's "adores" family that sit in the pack, for their present choices.
static func pack_family(bake: String) -> Array:
	var out: Array = []
	for n in [3, 2, 1]:
		for id: String in [item(bake, n), slice_item(bake, n)]:
			if Items.LIST.has(id) and Save.count(id) > 0:
				out.append(id)
	return out
