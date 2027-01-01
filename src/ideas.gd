class_name Ideas
## Ideas are shared by everyone in the world. The host keeps the bought set.

const BRANCHES := ["Home", "Garden", "Workshop", "Gear", "Sea", "Under water", "Power", "Big plans"]
## A row opens with this card. The rest of it shows once somebody bought something in the row.
const FIRST := {"Home": "windows", "Garden": "flowers", "Workshop": "little_helpers", "Gear": "goggles_snorkel", "Sea": "acorn", "Under water": "pods", "Power": "first_sparks", "Big plans": "hired_hands"}

# Each card has a column and a lane within its branch.
static var LIST := {
	"first_sparks": {"name": "First sparks", "about": "Machines work faster on sparks, and lamps light up", "price": 125, "branch": "Power", "card": Vector2i(0, 1), "pieces": ["hand_crank", "spark_jar", "wire_post", "power_cable", "shell_lamp", "power_switch"], "tip": "Put the hand crank by your workbench. Lamps and machines within 7.5 m use its sparks"},
	"sun_sparks": {"name": "Sun flowers", "about": "Sparks from the sun by day, lamps that wait for dusk", "price": 250, "needs": "first_sparks", "branch": "Power", "card": Vector2i(1, 0), "pieces": ["sunflower_panel", "dusk_sensor", "petal_lamp"], "tip": "Sun flowers fill your jars by day. A dusk sensor turns the lamps on at night"},
	"tide_sparks": {"name": "Tide wheels", "about": "Sparks from the tide, and a jar for the whole night", "price": 490, "needs": "first_sparks", "branch": "Power", "card": Vector2i(1, 1), "pieces": ["tide_wheel", "granny_jar"], "tip": "Tide wheels go on the sea floor by your rooms. Deeper is better"},
	"wallpaper": {"name": "Wallpaper", "price": 35, "branch": "Home", "card": Vector2i(0, 1), "pieces": RoomFurniture.LOCKED, "recipes": ["paper_roller", "paper_roll"]},
	"windows": {"name": "Windows", "price": 15, "branch": "Home", "card": Vector2i(0, 0), "pieces": ["window", "round_window", "glass_wall", "skylight"]},
	"pods": {"name": "Rooms under water", "about": "Dry pods of glass, with a way in and out", "price": 60, "needs": "windows", "branch": "Under water", "card": Vector2i(0, 0), "pieces": ["pod", ReefHome.DOOR, ReefHome.CHUTE], "tip": "Place the pod in the water. Swim in through its round door"},
	"aquariums": {"name": "Aquariums", "price": 45, "needs": "windows", "branch": "Home", "card": Vector2i(1, 1), "pieces": ["tank", "aquarium"]},
	"crystal": {"name": "Crystal light", "price": 120, "needs": "windows", "branch": "Home", "card": Vector2i(1, 0), "pieces": ["crystal_lamp"]},
	"acorn": {"name": "Acorn boat", "about": "A sailing boat for four, out to the islands and far reefs", "price": 80, "branch": "Sea", "card": Vector2i(0, 0), "pieces": ["boat_dock"]},
	"walnut": {"name": "Walnut submarine", "about": "A submarine for four, 60 m down and later deeper", "price": 360, "needs": "acorn", "branch": "Sea", "card": Vector2i(1, 0), "pieces": ["boathouse"]},
	"races": {"name": "Boat races", "about": "Lay your own course with a bell and buoys", "price": 45, "branch": "Sea", "card": Vector2i(0, 2), "pieces": RacePieces.FLOATS},
	"walnut_pool": {"name": "Submarine pool", "about": "The Walnut comes up inside your base", "price": 480, "needs": "walnut", "branch": "Sea", "card": Vector2i(2, 0), "pieces": ["walnut_pool"]},
	"kitchen_craft": {"name": "Kitchen craft", "price": 120, "branch": "Home", "card": Vector2i(2, 1), "pieces": ["stove", "dinner_table"], "recipes": [Cookbook.PREP_PAN]},
	"hearth": {"name": "A warm hearth", "price": 160, "branch": "Home", "card": Vector2i(3, 1), "pieces": ["fireplace", "wall_lantern"]},
	"glass_floor": {"name": "Floors of glass", "price": 105, "needs": "windows", "branch": "Home", "card": Vector2i(1, 2), "pieces": ["glass_floor"]},
	"storage": {"name": "Big storage", "price": 40, "branch": "Home", "card": Vector2i(3, 0), "pieces": ["parts_shelf"]},
	"flowers": {"name": "Flower garden", "price": 25, "branch": "Garden", "card": Vector2i(0, 0), "pieces": ["flower_bed", "arch"]},
	"lazy": {"name": "Slow afternoons", "price": 185, "branch": "Garden", "card": Vector2i(0, 1), "pieces": ["hammock", "porch_swing", "hot_tub"]},
	"little_friends": {"name": "Little friends", "price": 145, "branch": "Garden", "card": Vector2i(2, 1), "pieces": ["frog_pond", "bird_house", "rose_trellis", "wind_chime", "garden_light"]},
	"traps": {"name": "Fish traps", "about": "Small fish for the kitchen and the bait hut, by themselves", "price": 35, "branch": "Garden", "card": Vector2i(2, 0), "pieces": ["trap"]},
	"filter_water": {"name": "Water filters", "about": "Fresh water from the sea, by itself on sparks", "price": 475, "needs": "first_sparks", "branch": "Power", "card": Vector2i(1, 2), "pieces": ["water_filter"], "tip": "Put the filter over the sea and give it sparks. It fills a tank by itself"},
	"sprinkler": {"name": "Sprinkler", "about": "Waters the beds round it, and twice as far on sparks", "price": 90, "needs": "flowers", "branch": "Garden", "card": Vector2i(1, 0), "pieces": ["sprinkler"]},
	"saw": {"name": "Saw bench", "price": 30, "branch": "Workshop", "card": Vector2i(0, 1), "pieces": ["sawbench"]},
	"sewing": {"name": "Sewing", "price": 60, "needs": "saw", "branch": "Workshop", "card": Vector2i(1, 0), "pieces": ["sewing"]},
	"sun": {"name": "Sun furnace", "price": 70, "needs": "saw", "branch": "Workshop", "card": Vector2i(1, 2), "pieces": ["sunfurnace"]},
	"wind": {"name": "Wind power", "about": "Sparks from the wind, for a whole workshop", "price": 110, "needs": "saw", "branch": "Workshop", "card": Vector2i(1, 1), "pieces": ["turbine", "tool_wall", "work_light"]},
	"lathe": {"name": "Lathe", "price": 150, "needs": "wind", "branch": "Workshop", "card": Vector2i(2, 0), "pieces": ["lathe"]},
	"electronics": {"name": "Electronics", "price": 170, "needs": "wind", "branch": "Workshop", "card": Vector2i(2, 1), "pieces": ["solder_bench"]},
	"printing": {"name": "3D printing", "price": 320, "needs": "electronics", "branch": "Workshop", "card": Vector2i(3, 1), "pieces": ["winder", "printer"]},
	"cnc": {"name": "CNC router", "price": 450, "needs": "electronics", "branch": "Workshop", "card": Vector2i(3, 2), "pieces": ["cnc"]},
	"rebreather": {"name": "Rebreather", "about": "Air lasts much longer in deep water", "price": 260, "branch": "Gear", "card": Vector2i(0, 1), "recipes": ["rebreather"]},
}

static var bought: Dictionary = {}

## Ideas that are gone, and what does their job now. A world that had one has these.
const MOVED := {"wind_sparks": ["wind"], "home_sparks": ["sprinkler", "cosy_corners"], "kettle_water": ["sprinkler"]}


static func _static_init() -> void:
	LIST.merge(AnimalHome.IDEAS)
	LIST.merge(FindData.IDEAS)
	LIST.merge(DiveGear.IDEAS)
	LIST.merge(HouseboatDock.IDEAS)
	LIST.merge(CocoDock.IDEAS)
	LIST.merge(BalloonStage.IDEAS)
	LIST.merge(Greenhouse.IDEAS)
	LIST.merge(Baking.IDEAS)
	LIST.merge(SparkMill.IDEAS)
	LIST.merge(SeaPower.IDEAS)
	LIST.merge(Orchard.IDEAS)
	LIST.merge(FarmStand.IDEAS)
	LIST.merge(TidyData.IDEAS)
	LIST.merge(DeckData.IDEAS)
	LIST.merge(SubFittings.IDEAS)
	LIST.merge(SeaAnimals.IDEAS)
	LIST.merge(CafeData.IDEAS)
	LIST.merge(CafeLoft.IDEAS)
	LIST.merge(ScoopData.IDEAS)
	LIST.merge(Goods.IDEAS)
	LIST.merge(Sauna.IDEAS)
	LIST.merge(ZipLines.IDEAS)
	LIST.merge(ReefHome.IDEAS)
	LIST.merge(CosyCorner.IDEAS)
	LIST.merge(HiredData.IDEAS)
	LIST.merge(DeliveryData.IDEAS)
	LIST.merge(GrandData.IDEAS)
	LIST.merge(PrintShopData.IDEAS)
	LIST.merge(ElectricData.IDEAS)
	LIST.merge(LivelyData.IDEAS)
	LIST.merge(CableData.IDEAS)
	LIST.merge(FieldData.IDEAS)
	LIST.merge(BrassData.IDEAS)
	LIST.merge(ClawData.IDEAS)
	LIST.merge(FairData.IDEAS)


static func has(id: String) -> bool:
	return id.is_empty() or bought.has(id) or Rules.on("free_ideas") or Rules.on("free_building")


## The idea a piece belongs to. A few come with either of two: then it's one that was bought, else the first.
static func for_piece(piece: String) -> String:
	var first := ""
	for id: String in LIST:
		if piece in LIST[id].get("pieces", []):
			if bought.has(id):
				return id
			if first.is_empty():
				first = id
	return first


static func for_recipe(item: String) -> String:
	for id: String in LIST:
		if item in LIST[id].get("recipes", []):
			return id
	return ""


static func row_open(branch: String) -> bool:
	if branch == "Big plans" and has("cafe"):          # something to save up for
		return true
	return not FIRST.has(branch) or LIST.keys().any(func(id: String) -> bool: return LIST[id].branch == branch and has(id))


## The cards of a row nobody has bought anything in: its first, and the ones the next steps are about.
static func first_cards(branch: String, asked: Array) -> Array:
	var out := LIST.keys().filter(func(id: String) -> bool: return LIST[id].branch == branch and (id == FIRST.get(branch) or id in asked))
	out.sort_custom(func(a: String, b: String) -> bool: return LIST[a].price < LIST[b].price)
	return out


static func needs(id: String) -> String:
	return LIST[id].get("needs", "")


## Works on sparks, but does its job without them as well.
const NO_SPARKS := ["sprinkler", "boathouse", "walnut_pool", HazelDock.KIND, CocoDock.KIND, "aquarium", "tank", "pod", "big_dome", "glass_tunnel", "scooter_stand", "spark_mill", LivelyData.POPCORN, GrowShelf.KIND, TidyData.CRAB, TidyData.SNAIL, TidyData.MOLE]


## What else has to be there before this idea is any use, and the idea that brings it: a material only
## a machine makes that nobody here can build yet, and sparks. [[what, idea], ...], without what has to
## be bought before it anyway.
static func also(id: String) -> Array:
	var before := [id]
	while not needs(before[-1]).is_empty():
		before.append(needs(before[-1]))
	var out := {}
	var pieces: Array = LIST[id].get("pieces", [])
	var costs: Array = pieces.map(func(p: String) -> Dictionary: return Pieces.cost_of(p, 0))
	for item: String in LIST[id].get("recipes", []):
		var ways := Items.RECIPES.filter(func(r: Dictionary) -> bool: return r.gives == item)
		var from := _missing(ways, before)
		if not from.is_empty():
			out[LIST[from].name] = ["", from]
		costs.append_array(ways.slice(0, 1).map(func(r: Dictionary) -> Dictionary: return r.cost))
	for cost: Dictionary in costs:
		for item: String in cost:
			var from := _missing(Items.RECIPES.filter(func(r: Dictionary) -> bool: return r.gives == item), before)
			if not from.is_empty():
				out[item] = [Items.name_of(item).to_lower() + ("s" if item == "circuit" else ""), from]
	var wants := pieces.any(func(p: String) -> bool:
		var k: Dictionary = Power.KINDS.get(p, {})
		return k.has("draw") and not k.has("speed") and not p in NO_SPARKS)
	if wants and not LIST.keys().any(func(other: String) -> bool:
			return (other in before or has(other)) and LIST[other].get("pieces", []).any(func(p: String) -> bool: return Power.KINDS.get(p, {}).has("make"))):
		out["sparks"] = ["sparks", "wind"]
	return out.values()


## The idea without which none of these can be made, "" when one of them can.
static func _missing(ways: Array, before: Array) -> String:
	var first := ""
	for r: Dictionary in ways:
		var idea := for_piece(r.at)
		if idea.is_empty() or has(idea) or idea in before:
			return ""
		if first.is_empty() or LIST[idea].price < LIST[first].price:
			first = idea
	return first


## `short`: only the names of those ideas.
static func also_text(id: String, short := false) -> String:
	var parts := PackedStringArray()
	for row: Array in also(id):
		parts.append("%s (%s)" % [row[0], LIST[row[1]].name] if row[0] and not short else String(LIST[row[1]].name))
	return "" if parts.is_empty() else "Also takes " + (parts[0] if parts.size() == 1 else "%s and %s" % [", ".join(parts.slice(0, -1)), parts[-1]])


## What comes along for whoever buys an idea: the first thing it opens, so money always turns into
## something you can hold. Mostly that's the first of its pieces, these know better.
const ALONG := {"goggles_snorkel": {"dive_mask": 1, "snorkel": 1}, "sea_scooter": {"sea_scooter": 1}, "zip": {"piece:zip_post": 2}, "wallpaper": {"paper_roller": 1, "paper_roll": 6}}


static func comes_along(id: String) -> Dictionary:
	var out := {}
	var pieces: Array = LIST[id].get("pieces", [])
	if ALONG.has(id):
		out = ALONG[id].duplicate()
	elif not pieces.is_empty():
		out[PieceItems.id(pieces[0])] = 1
	elif not LIST[id].get("recipes", []).is_empty():
		out[LIST[id].recipes[0]] = 1
	for item: String in out.keys():
		if PieceItems.is_one(item) and not (Controls.block() and PieceItems.fits(PieceItems.kind_of(item))):
			var n: int = out[item]
			out.erase(item)                     # with the classic keys no piece is a thing in the pack: what it costs instead
			var cost := Pieces.cost_of(PieceItems.kind_of(item), 0)
			for part: String in cost:
				out[part] = int(out.get(part, 0)) + int(cost[part]) * n
	return out


static func price_text(id: String) -> String:
	return "Idea: %s, $%d" % [LIST[id].name, LIST[id].price]


## Host, after loading: whoever paid for an idea that's gone has what took its place.
static func settle() -> void:
	for old: String in MOVED:
		if bought.erase(old):
			for id: String in MOVED[old]:
				grant(id)


## Used for old worlds so a piece or tool can bring its whole branch with it.
static func grant(id: String) -> void:
	while LIST.has(id) and not bought.has(id):
		bought[id] = true
		id = needs(id)
