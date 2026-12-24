class_name ShipLooks
extends RefCounted
## How a ship looks: hull colours and a pattern, the sail, a figurehead, a flag and little extras.
## Every choice is a small number. 0 is always the ship as it was first built, so old ships stay the same.
## Chosen at the dock, kept with the ship and baked into its meshes once when something changes.

const COLOUR := "colour"

## Warm paints. Colour choices store index + 1.
const PALETTE := [
	["Cream", Color("f6e6c4")], ["Butter", Color("f4d27a")], ["Honey", Color("e2a860")], ["Apricot", Color("f0a878")],
	["Coral", Color("e8806e")], ["Poppy", Color("d65f4f")], ["Rose", Color("f0a6b2")], ["Berry", Color("b4586c")],
	["Plum", Color("8c5c8a")], ["Lavender", Color("a993d4")], ["Sky", Color("8cbde0")], ["Harbour", Color("4f86b0")],
	["Sea", Color("5f9d92")], ["Moss", Color("8fae5a")], ["Sage", Color("b2c99c")], ["Walnut", Color("8a5a3c")],
	["Cocoa", Color("5a3d30")], ["Snow", Color("fbf8f0")],
]
const PATTERNS := ["Plain", "Stripes", "Dots", "Waves", "Scales", "Stars", "Planks"]
const LEAVES := ["Linden", "Oak", "Maple", "Ginkgo", "Lotus pad", "Fern"]
const LEAF_TINTS := ["Spring", "Summer", "Autumn red", "Autumn gold", "Silver"]
const FIGURES := ["None", "Duck", "Fish", "Star", "Sleeping cat", "Frog", "Lantern bird"]
const FLAGS := ["Pennant", "Swallowtail", "Stripe", "Dot", "Star", "Fish"]
const LANTERNS := ["Brass", "Paper", "Globe", "Star"]
const HATS := ["None", "Bobble hat", "Straw hat", "Sailor cap", "Flower crown"]
const NOSES := ["Lantern", "Bulb", "Star", "Fish"]
const FITTED := ["None", "Fitted"]
const QUILTS := ["Patchwork", "Stripes", "Rings", "Swirl", "Checks"]

## What each kind of ship lets you change, in the order the dock shows it: [part, title, choices].
## A new kind of ship adds its own list here and reads the numbers in its model.
static var PARTS := {
	"acorn": [
		["hull", "Hull", COLOUR], ["trim", "Trim", COLOUR], ["pattern", "Pattern", PATTERNS],
		["leaf", "Sail leaf", LEAVES], ["leaf_tint", "Leaf colour", LEAF_TINTS],
		["figure", "Figurehead", FIGURES], ["flag", "Flag", FLAGS], ["flag_main", "Flag colour", COLOUR],
		["flag_trim", "Flag second colour", COLOUR], ["flowers", "Flower boxes", FITTED], ["bunting", "Bunting", FITTED],
		["bell", "Bell", FITTED], ["cushions", "Cushions", COLOUR], ["lantern", "Lantern", LANTERNS],
	],
	"walnut": [
		["hull", "Shell", COLOUR], ["trim", "Rim", COLOUR], ["pattern", "Pattern", PATTERNS],
		["porthole", "Window frame", COLOUR], ["fins", "Fins", COLOUR], ["periscope", "Periscope", HATS],
		["nose", "Nose light", NOSES],
	],
	"hazelnut": [
		["hull", "Shell", COLOUR], ["trim", "Face", COLOUR], ["pattern", "Pattern", PATTERNS],
		["fins", "Leaves", COLOUR], ["periscope", "Periscope", HATS],
	],
	"coconut": [
		["hull", "Husk", COLOUR], ["pattern", "Pattern", PATTERNS], ["trim", "Pattern colour", COLOUR],
		["porthole", "Window rings", COLOUR], ["fins", "Leaves", COLOUR], ["cushions", "Cushions", COLOUR],
	],
	"balloon": [
		["quilt", "Patches", QUILTS], ["hull", "First colour", COLOUR], ["trim", "Second colour", COLOUR], ["third", "Third colour", COLOUR],
		["basket", "Basket", COLOUR], ["cushions", "Rim", COLOUR], ["bunting", "Bunting", FITTED],
	],
}

## Colours are free. Everything else costs this each time it is put on; going back to 0 is free.
static var PRICES := {
	"pattern": {"paint_pot": 1},
	"leaf": {"fibre": 6},
	"quilt": {"fibre": 6},
	"flag": {"fibre": 2},
	"flowers": {"plank": 2, "compost": 1},
	"bunting": {"bunting": 1},
	"bell": {"copper": 3},
	"lantern": {"glass": 1, "copper": 1},
	"periscope": {"copper": 3, "glass": 1, "fibre": 2},
	"nose": {"glass": 1, "copper": 1},
}
const FIGURE_ITEMS := ["", "figure_duck", "figure_fish", "figure_star", "figure_cat", "figure_frog", "figure_bird"]

const ITEMS := {
	"paint_pot": {"name": "Pot of paint", "about": "Paints a pattern on a ship at its dock"},
	"figure_duck": {"name": "Duck figurehead", "about": "Goes on the bow of an Acorn, at its dock"},
	"figure_fish": {"name": "Fish figurehead", "about": "Goes on the bow of an Acorn, at its dock"},
	"figure_star": {"name": "Star figurehead", "about": "Goes on the bow of an Acorn, at its dock"},
	"figure_cat": {"name": "Sleeping cat figurehead", "about": "Goes on the bow of an Acorn, at its dock"},
	"figure_frog": {"name": "Frog figurehead", "about": "Goes on the bow of an Acorn, at its dock"},
	"figure_bird": {"name": "Lantern bird figurehead", "about": "Goes on the bow of an Acorn, at its dock. Found in buried chests"},
}
## Added after every older recipe, so saved queues keep their numbers.
const RECIPES := [
	{"at": "workbench", "gives": "paint_pot", "count": 2, "cost": {"plank": 1, "poppy": 1, "bluebell": 1}},
	{"at": "lathe", "gives": "figure_duck", "cost": {"plank": 3, "sunflower": 1}, "seconds": 16.0},
	{"at": "lathe", "gives": "figure_fish", "cost": {"plank": 3, "poppy": 1}, "seconds": 16.0},
	{"at": "lathe", "gives": "figure_frog", "cost": {"plank": 3, "fibre": 2}, "seconds": 16.0},
	{"at": "cnc", "gives": "figure_star", "cost": {"plank": 2, "copper": 1}, "seconds": 14.0},
	{"at": "cnc", "gives": "figure_cat", "cost": {"plank": 3, "fibre": 2}, "seconds": 18.0},
]
## What buried chests can hold now and then.
const FOUND := ["figure_bird", "paint_pot", "figure_star", "paint_pot", "figure_cat"]


static func parts(kind: String) -> Array:
	return PARTS.get(kind, [])


static func part_spec(kind: String, part: String) -> Array:
	for spec: Array in parts(kind):
		if spec[0] == part:
			return spec
	return []


static func choices(kind: String, part: String) -> int:
	var spec := part_spec(kind, part)
	if spec.is_empty():
		return 0
	return PALETTE.size() + 1 if spec[2] is String else (spec[2] as Array).size()


static func choice_name(kind: String, part: String, pick: int) -> String:
	var spec := part_spec(kind, part)
	if spec.is_empty() or pick < 0 or pick >= choices(kind, part):
		return ""
	if spec[2] is String:
		return "As built" if pick == 0 else str(PALETTE[pick - 1][0])
	return str(spec[2][pick])


## Only known parts with numbers in range, from saves and from the host.
static func tidy(kind: String, value: Variant) -> Dictionary:
	var out := {}
	if value is not Dictionary:
		return out
	for part: Variant in value:
		var pick: Variant = value[part]
		if part is String and (pick is int or pick is float) and int(pick) > 0 and int(pick) < choices(kind, part):
			out[part] = int(pick)
	return out


static func pick_of(looks: Dictionary, part: String) -> int:
	return int(looks.get(part, 0))


static func colour(pick: int, fallback: Color) -> Color:
	return fallback if pick <= 0 or pick > PALETTE.size() else PALETTE[pick - 1][1]


## What putting this choice on costs, before free building.
static func cost(kind: String, part: String, pick: int) -> Dictionary:
	if pick <= 0 or part_spec(kind, part).is_empty():
		return {}
	if part == "figure":
		return {FIGURE_ITEMS[pick]: 1} if pick < FIGURE_ITEMS.size() else {}
	return PRICES.get(part, {})


static func price(kind: String, part: String, pick: int) -> Dictionary:
	return Shipyard.price(cost(kind, part, pick))


## Why the host turns a change down, or "".
static func why_not(kind: String, looks: Dictionary, part: Variant, pick: Variant) -> String:
	if part is not String or pick is not int or part_spec(kind, part).is_empty():
		return "Choose something for the ship"
	if pick < 0 or pick >= choices(kind, part):
		return "Choose something for the ship"
	if pick_of(looks, part) == pick:
		return "That's already on"
	return ""


static func changed(looks: Dictionary, part: String, pick: int) -> Dictionary:
	var out := looks.duplicate()
	if pick == 0:
		out.erase(part)
	else:
		out[part] = pick
	return out


## Puts the looks on a dressed model: swaps meshes for ones built with the choices and sets the hull paint.
## Cheap when nothing changed, so it can run on every look_finished.
static func wear(model: Dictionary, kind: String, looks: Dictionary, paint := Color(1, 1, 1, 0)) -> void:
	var key := "%s %s" % [kind, var_to_str(looks)]
	if model.get("worn", "") != key:
		model["worn"] = key
		if kind == Ship.ACORN:
			ShipParts.wear_acorn(model, looks)
		elif kind == Ship.WALNUT:
			ShipParts.wear_walnut(model, looks)
		elif kind == Ship.HAZELNUT:
			HazelnutModel.wear(model, looks)
		elif kind == Ship.COCONUT:
			CocoModel.wear(model, looks)
		elif kind == Ship.BALLOON:
			BalloonModel.wear(model, looks)
	var main := colour(pick_of(looks, "hull"), Color.WHITE)
	var trim := colour(pick_of(looks, "trim"), Color.WHITE)
	main.a = 1.0 if looks.has("hull") else 0.0
	trim.a = 1.0 if looks.has("trim") else 0.0
	for node: MeshInstance3D in model.get("hulls", []):
		node.set_instance_shader_parameter("hull_main", main)
		node.set_instance_shader_parameter("hull_trim", trim)
		node.set_instance_shader_parameter("pattern", pick_of(looks, "pattern"))
		node.set_instance_shader_parameter("paint", paint)
	# The flower paint stays on what the new choices leave alone.
	if model.has("sail"):
		model.sail.set_instance_shader_parameter("paint", Color(1, 1, 1, 0) if looks.has("leaf_tint") else paint)
	for fin: MeshInstance3D in model.get("fins", []):
		fin.set_instance_shader_parameter("paint", Color(1, 1, 1, 0) if looks.has("fins") else paint)


static func item_mesh(id: String) -> ArrayMesh:
	var k := MeshKit.new()
	var figure := FIGURE_ITEMS.find(id)
	if figure > 0:
		ShipParts.figure(k, figure, Transform3D(Basis(Vector3.UP, PI) * Basis.from_scale(Vector3.ONE * 2.6), Vector3.ZERO), true)
	else:
		ShipParts.paint_pot(k)
	return k.commit()
