class_name Topics
## What shows up only once something leads there. A list of a hundred things you can't use yet
## is no help on the first evening, so farming, cooking, sparks and the others come into the
## lists when the little achievements get there (see DeedList).
##
## Never hidden: what somebody has, has bought or has built, here or in a friend's world, and
## anything from a mod. Settings, Game, "Show everything" turns all of this off, and it's on for
## everybody who played before this came.
##
## [the deed, whether it has to be done or only be in sight]

const DONE := true
const IDEAS := {
	# home
	"windows": [], "wallpaper": ["bed", DONE], "crystal": ["roof", DONE], "glass_floor": ["bed", DONE], "aquariums": ["roof", DONE], "storage": ["roof", DONE],
	"hearth": ["roof", DONE], "pier_life": ["roof", DONE], "deck_days": ["bed", DONE], "cosy_corners": ["bed", DONE],
	# cooking and guests
	"kitchen_craft": ["cook", DONE], "baking": ["cook", DONE], "spark_kitchen": ["sparks", DONE],
	"cafe": ["cafe", false], "cafe_help": ["cafe", DONE], "scoop": ["cafe", DONE],
	# growing and animals
	"flowers": ["farm", DONE], "sauna": ["bed", DONE], "lazy": ["harvest", DONE], "little_friends": ["harvest", DONE], "traps": ["farm", DONE], "sprinkler": ["harvest", DONE],
	"greenhouse": ["harvest", DONE], "orchard": ["harvest", DONE], "farm_stand": ["harvest", DONE],
	"ducks": ["animal", false], "bees": ["animal", false], "otter": ["animal", DONE],
	"company": ["harvest", DONE],
	# work, lines and sparks
	"saw": ["bench", DONE], "zip": ["roof", DONE], "sewing": ["roof", DONE], "sun": ["roof", DONE], "wind": ["sparks", false], "lathe": ["sparks", DONE], "electronics": ["sparks", DONE],
	"printing": ["sparks", DONE], "print_shop": ["sparks", false], "printer_wall": ["sparks", DONE], "wood_and_brass": ["sparks", DONE], "claw_machine": ["sparks", DONE], "cnc": ["sparks", DONE],
	"hired_hands": ["neighbour", DONE], "upstairs": ["cafe", DONE], "delivery_boat": ["neighbour", DONE], "glass_tunnel": ["reef", DONE], "grand_things": ["roof", DONE], "lighthouse": ["boat", DONE], "electric_kitchen": ["cafe", DONE], "lights_music": ["cafe", DONE], "easy_evenings": ["cafe", DONE], "ferris_wheel": ["boat", DONE], "arcade": ["cafe", DONE],
	"little_tractor": ["harvest", DONE], "farm_boxes": ["harvest", DONE],
	"little_helpers": ["helper", false], "tin_snail": ["cans", DONE], "tin_mole": ["gardener", DONE], "sinking_wood": ["helper", DONE], "fish_barrels": ["lines", DONE],
	"first_sparks": ["sparks", false], "sun_sparks": ["sparks", DONE], "tide_sparks": ["sparks", DONE], "filter_water": ["sparks", DONE], "island_cable": ["sparks", DONE],
	"scrap_sparks": ["reef", DONE], "sea_sun": ["reef", DONE], "spring_sparks": ["reef", DONE], "easy_breath": ["reef", DONE],
	# the sea
	"acorn": ["boat", false], "races": ["boat", DONE], "balloon": ["islander", DONE], "crab_pots": ["boat", DONE], "drift_nets": ["boat", DONE], "houseboat": ["islander", DONE],
	"hazelnut": ["hazelnut", false], "sub_fittings": ["hazelnut", DONE], "walnut": ["hazelnut", DONE], "walnut_pool": ["walnut", DONE], "coconut": ["walnut", DONE],
	"goggles_snorkel": [], "rebreather": ["tank", DONE], "deep_walking": ["tank", DONE], "little_lights": ["tank", DONE], "sea_scooter": ["tank", DONE], "air_on_way": ["tank", DONE],
	"pods": ["reef", false], "sea_beds": ["reef", DONE], "sea_shells": ["reef", DONE], "round_pen": ["reef", DONE], "shelf_garden": ["reef", DONE],
	"sea_seat": ["reef", DONE], "dome": ["reef", DONE], "sea_yard": ["reef", DONE], "way_home": ["reef", DONE],
}
## Pieces that need no idea.
const PIECES := {
	"telescope": ["bed", DONE], "hatch": ["roof", DONE], "dug": ["roof", DONE], "half_wall": ["roof", DONE], "gate": ["roof", DONE], "ramp": ["roof", DONE],
	"planter": ["farm", false], "barrel": ["farm", false], "water_tank": ["harvest", DONE], "sun_still": ["harvest", DONE], "compost_bin": ["harvest", DONE], "scarecrow": ["harvest", DONE],
	"parasol": ["bed", DONE], "deck_chair": ["bed", DONE], "stepping_stones": ["harvest", DONE], "picnic_blanket": ["bed", DONE],
	"bed": ["bench", DONE], "trophy": ["ten", DONE], "sofa": ["bed", DONE], "chopping_board": ["cook", DONE], "kitchen": ["cook", DONE], "wall_shelf": ["bed", DONE], "curtains": ["bed", DONE],
	"picture_small": ["bed", DONE], "picture_medium": ["bed", DONE], "wall_plant": ["bed", DONE], "cushion_table": ["bed", DONE], "coat_rack": ["bed", DONE], "book_ledge": ["bed", DONE],
	"keepsake_shelf": ["bed", DONE], "sea_glass_lamp": ["treasure", DONE], "sea_glass_chime": ["treasure", DONE], "tide_stool": ["treasure", DONE], "shell_table": ["treasure", DONE],
	"trophy_shelf": ["ribbon", DONE], "welcome_mat": ["neighbour", false], "picture_box": ["bed", DONE], "wish_lamp": ["neighbour", DONE], "big_bed": ["bed", DONE], "winter_tree": ["present", false], "heart_jar": ["present", DONE],
	"warm_kettle": ["sparks", DONE], "isle_mailbox": ["islander", DONE], "campfire": ["tool", DONE], "kiln": ["bench", DONE],
	"cafe_board": ["cafe", DONE], "cafe_pass": ["cafe", DONE], "cafe_lantern": ["cafe", DONE], "cafe_tank": ["cafe", DONE], "cafe_stage": ["cafe", DONE], "nut_belt": ["cafe", DONE], "nut_belt_long": ["cafe", DONE],
	"set_fishing": ["roof", DONE], "set_shade": ["roof", DONE], "set_harbour": ["roof", DONE], "set_green": ["roof", DONE], "walkway": ["bench", DONE], "rope_rail": ["roof", DONE],
	"flag_post": ["roof", DONE], "rod_holder": ["ten", DONE], "pier_lamp": ["roof", DONE], "cove_chair": ["bed", DONE], "umbrella_shell": ["bed", DONE], "deck_rug": ["bed", DONE],
	"wall": ["bench", DONE], "floor": ["bench", DONE], "door": ["bench", DONE], "rail": ["bench", DONE], "stairs": ["bench", DONE], "roof": ["bench", DONE], "chest": ["bench", DONE], "table": ["bench", DONE], "stool": ["bench", DONE], "lamp": ["bench", DONE],
}
## Things to make that need no idea.
const MAKES := {
	"hoe": ["farm", false], "can": ["farm", false], "bucket": ["tool", DONE], "charm_shell": ["ten", DONE], "brush": ["roof", DONE], "gear": ["roof", DONE], "paint_pot": ["roof", DONE],
	"bread_bead": ["line", DONE], "shell_spinner": ["line", DONE], "reef_shrimp": ["line", DONE], "silk_worm": ["line", DONE], "pearl_drop": ["line", DONE],
	"race_cup": ["boat", DONE], "swim_ring": ["tank", DONE], "candle": ["bed", DONE], "crab_pot": ["boat", DONE],
	"fit_shell": ["hazelnut", DONE], "fit_hearth": ["hazelnut", DONE], "fit_bright": ["hazelnut", DONE], "fit_roomy": ["hazelnut", DONE], "fit_arm": ["walnut", DONE], "fit_drill": ["walnut", DONE], "fit_bowl": ["walnut", DONE],
	"woven_bracelet": ["present", false], "heart_locket": ["present", DONE], "note_paper": ["present", false], "lantern_pair": ["present", DONE], "gift_box": ["present", false],
	"reed_flute": ["music", false], "shell_rattle": ["music", false], "stump_drum": ["music", DONE], "nut_guitar": ["music", DONE], "paper_kite": ["music", false], "rope": ["tool", DONE],
}
## The first few seeds. The shop has the rest once something has been picked.
const FIRST_SEEDS := ["seed_radish", "seed_potato", "seed_carrot", "seed_tomato"]


static func everything() -> bool:
	return Settings.now.show_all or Rules.on("free_ideas") or Rules.on("free_building")


static func _open(world: World, rule: Array) -> bool:
	return rule.is_empty() or (world.deeds.is_done(rule[0]) if rule[1] else world.deeds.in_sight(rule[0]))


static func idea(world: World, id: String) -> bool:
	return everything() or Ideas.bought.has(id) or _open(world, IDEAS.get(id, []))


static func piece(world: World, kind: String) -> bool:
	if everything() or Save.count("piece:" + kind) > 0 or Save.hotbar.has("piece:" + kind) or world.deeds.stands(kind):
		return true
	var of := Ideas.for_piece(kind)
	return idea(world, of) if of else _open(world, PIECES.get(kind, []))


static func recipe(world: World, gives: String) -> bool:
	if gives.begins_with("piece:"):
		return piece(world, gives.trim_prefix("piece:"))
	if everything() or Save.count(gives) > 0 or Save.tools.has(gives):
		return true
	var of := Ideas.for_recipe(gives)
	return idea(world, of) if of else _open(world, MAKES.get(gives, []))


## What a campfire offers somebody new: the simple things, and whatever they have something for.
static func dish(world: World, r: Dictionary) -> bool:
	if r.at != "campfire" or everything() or world.deeds.is_done("harvest") or r.gives in ["grilled_fish", "baked_potato"]:
		return true
	return r.cost.keys().any(func(item: String) -> bool: return not item.begins_with("fish:") and Save.count(item) > 0)


static func seed(world: World, item: String) -> bool:
	return everything() or Save.count(item) > 0 or world.deeds.in_sight("farm") and (item in FIRST_SEEDS or world.deeds.is_done("harvest"))


## A row of the ideas window with nothing in it yet isn't there.
static func branch(world: World, name: String) -> bool:
	return Ideas.LIST.keys().any(func(id: String) -> bool: return Ideas.LIST[id].branch == name and idea(world, id))


## What such a row shows before anything in it is bought: up to three that can be had right now.
static func cards(world: World, branch_: String) -> Array:
	var out := Ideas.LIST.keys().filter(func(id: String) -> bool: return Ideas.LIST[id].branch == branch_ and idea(world, id) and Ideas.has(Ideas.needs(id)))
	out.sort_custom(func(a: String, b: String) -> bool: return Ideas.LIST[a].price < Ideas.LIST[b].price)
	return out.slice(0, 3)
