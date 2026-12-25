class_name DeckData
extends RefCounted
## Decks and piers: every piece, what it costs, what it is for, and the numbers worth tuning.
## The models are in DeckModels, how they are drawn in DeckBatches, the host's rules in DeckLife
## and what your paws do with them in DeckHands.

const TAB := "Deck"
const DRIED := "dried_fish"

## The Deck tab is short on purpose. What differs only in looks is one entry: R shows the next look
## (FAMILIES), or it varies by itself. Small things have no entry of their own, they come with the
## sets in DeckSets. Free pieces face their own -Z.
const PIECES := {
	# Along the water
	"walkway": {"name": "Walkway", "tab": TAB, "slot": "plane", "cost": {"plank": 2}, "about": "A narrow pier on legs. Turns, joins and ropes itself. Hold to lay a row"},
	"landing": {"name": "Low landing", "tab": TAB, "slot": "volume", "cost": {"plank": 5, "rope": 1}, "about": "Steps and a ladder down to the water. Goes on open water beside a floor"},
	"rope_rail": {"name": "Deck rail", "tab": TAB, "slot": "edge", "cost": {"plank": 1, "rope": 1}, "about": "R changes it: ropes, floats or flower boxes. Hold to do a whole side"},
	"flag_post": {"name": "Flag post", "tab": TAB, "slot": "free", "cost": {"wood": 1, "fibre": 1}, "size": Vector3(0.34, 2.5, 0.34), "about": "Flies a flag. Two within 6 m string flags or lanterns between them, E changes it"},
	# For fishing
	"rod_holder": {"name": "Rod holder", "tab": TAB, "slot": "free", "cost": {"wood": 1, "fibre": 2}, "size": Vector3(0.34, 0.9, 0.34), "about": "Keeps your line in the water while you sit down. A bite rings its bell"},
	"pier_lamp": {"name": "Pier lamp", "tab": TAB, "slot": "free", "cost": {"wood": 2, "fibre": 2}, "size": Vector3(0.5, 2.5, 0.5), "about": "Lights itself at dusk. Fish within 12 m bite sooner by its light"},
	"bait_hut": {"name": "Bait hut", "tab": TAB, "slot": "free", "cost": {"plank": 7, "fibre": 6, "rope": 1}, "size": Vector3(1.5, 2.2, 1.4), "about": "Put small fish in. While it has bait, fish within 18 m bite sooner"},
	"drying_rack": {"name": "Drying rack", "tab": TAB, "slot": "free", "cost": {"wood": 3, "rope": 2}, "size": Vector3(2.0, 1.75, 0.7), "about": "Hang up to six fish. Sun and wind make dried fish: food that steadies your hands"},
	"pier_bell": {"name": "Pier bell", "tab": TAB, "slot": "free", "cost": {"wood": 2, "copper": 2, "rope": 1}, "size": Vector3(0.6, 1.8, 0.5), "about": "Ring it to call everyone. It also rings when a rod in a holder gets a bite"},
	# To sit, lie and stay in the shade
	"cove_chair": {"name": "Cove chair", "tab": TAB, "slot": "free", "cost": {"plank": 2, "fibre": 2}, "size": Vector3(0.82, 1.05, 0.8), "seat": 0.46, "about": "E to sit. You can fish from it"},
	"cove_picnic": {"name": "Picnic table", "tab": TAB, "slot": "free", "cost": {"plank": 6}, "size": Vector3(1.9, 0.82, 1.75), "about": "A table with two benches. Look at a place and press E, there are four"},
	"deck_bed": {"name": "Deck bed", "tab": TAB, "slot": "free", "cost": {"plank": 5, "fibre": 8}, "size": Vector3(1.7, 0.7, 2.1), "about": "For lying in the sun, with room for a friend. E to lie down"},
	"umbrella_shell": {"name": "Umbrella", "tab": TAB, "slot": "free", "cost": {"plank": 2, "fibre": 6}, "size": Vector3(0.6, 2.4, 0.6), "about": "R changes it: striped, straw or a flower. E opens and closes it"},
	"deck_rug": {"name": "Deck rug", "tab": TAB, "slot": "free", "cost": {"fibre": 5}, "size": Vector3(2.0, 0.04, 1.5), "flat": true, "about": "Hold and drag to make it as big or as long as you like. E changes the pattern"},
	# The other looks of a rail and an umbrella
	"buoy_rail": {"name": "Deck rail", "slot": "edge", "cost": {"plank": 1, "rope": 1}},
	"flower_rail": {"name": "Deck rail", "slot": "edge", "cost": {"plank": 1, "rope": 1}},
	"umbrella_straw": {"name": "Umbrella", "slot": "free", "cost": {"plank": 2, "fibre": 6}, "size": Vector3(0.6, 2.4, 0.6)},
	"umbrella_petal": {"name": "Umbrella", "slot": "free", "cost": {"plank": 2, "fibre": 6}, "size": Vector3(0.6, 2.4, 0.6)},
	# What the sets bring
	"cove_stool": {"name": "Cove stool", "slot": "free", "cost": {"plank": 1, "fibre": 1}, "size": Vector3(0.5, 0.5, 0.5), "seat": 0.47},
	"cove_table": {"name": "Cove table", "slot": "free", "cost": {"plank": 2}, "size": Vector3(0.95, 0.72, 0.95)},
	"floor_cushions": {"name": "Floor cushions", "slot": "free", "cost": {"fibre": 5}, "size": Vector3(1.3, 0.34, 1.2), "seat": 0.26},
	"sun_sail": {"name": "Sun sail", "slot": "free", "cost": {"wood": 3, "fibre": 9, "rope": 2}, "size": Vector3(3.3, 2.6, 3.3)},
	"crate_stack": {"name": "Harbour clutter", "slot": "free", "cost": {"plank": 3, "rope": 1}, "size": Vector3(1.4, 1.1, 1.1)},
	"net_rack": {"name": "Net rack", "slot": "free", "cost": {"wood": 2, "rope": 3}, "size": Vector3(1.9, 1.6, 0.5)},
	"pot_group": {"name": "Pots and plants", "slot": "free", "cost": {"stone": 3, "fibre": 3}, "size": Vector3(1.1, 0.9, 0.8)},
	"hanging_pot": {"name": "Hanging basket", "slot": "free", "cost": {"wood": 1, "fibre": 3, "rope": 1}, "size": Vector3(0.7, 1.95, 0.5)},
	"surfboard": {"name": "Surfboard", "slot": "free", "cost": {"plank": 3, "fibre": 1}, "size": Vector3(0.7, 2.1, 0.5)},
	"deck_lanterns": {"name": "Floor lanterns", "slot": "free", "cost": {"wood": 1, "fibre": 2}, "size": Vector3(0.9, 0.7, 0.6)},
}
## One entry in the menu, several looks for the same price. R goes to the next one.
const FAMILIES := {
	"rope_rail": ["rope_rail", "buoy_rail", "flower_rail"],
	"umbrella_shell": ["umbrella_shell", "umbrella_straw", "umbrella_petal"],
}

const IDEAS := {
	"pier_life": {"name": "Bait hut and bell", "about": "Small things for the pier: a bait hut, a bell, a drying rack, a low landing", "price": 40, "branch": "Home", "card": Vector2i(0, 2), "pieces": ["landing", "bait_hut", "drying_rack", "pier_bell"], "tip": "Small fish in the bait hut bring bigger ones. Dried fish steadies your hands"},
	"deck_days": {"name": "Days on the deck", "about": "A lazy corner under a sun sail, a deck bed and a picnic table", "price": 55, "branch": "Home", "card": Vector2i(0, 3), "pieces": ["set_lazy", "deck_bed", "cove_picnic"], "tip": "New pieces copy the colour beside them. Hold the brush to paint a whole set"},
}

const ITEMS := {
	DRIED: {"name": "Dried fish", "food": 24, "buff": "grip", "buff_seconds": 240.0, "about": "Keeps for ever. The line takes more strain for a while"},
}

## What there is to choose from with E, and how many looks each has.
const LOOKS := {"crate_stack": 8, "pot_group": 6, "surfboard": 4, "net_rack": 2, "buoy_rail": 4, "flower_rail": 4,
	"hanging_pot": 4, "floor_cushions": 3, "deck_rug": 6, "flag_post": 5}
const LOOK_WORDS := {"crate_stack": "Pack it another way", "pot_group": "Other plants", "surfboard": "Another board",
	"deck_rug": "Another pattern"}
## Open at first. The host keeps {"shut": true, "at": time} when it isn't.
const FOLDS := ["umbrella_shell", "umbrella_straw", "umbrella_petal"]
const GLOWS := ["pier_lamp", "deck_lanterns"]
const LINES := ["flags", "lanterns", "leaves"]                 # what a row of tall posts carries
const LINE_WORDS := {"flags": "lanterns", "lanterns": "leaves", "leaves": "flags"}
const POST_REACH := 6.1
const RAILS := ["rope_rail", "buoy_rail", "flower_rail"]
## Held down, the hammer keeps laying these as you look along.
const SWEEP := ["walkway", "rope_rail", "buoy_rail", "flower_rail", "floor", "rail"]
## Cloth and cushions: painted together, and new ones take the colour of their neighbours.
const CLOTH := ["cove_chair", "cove_stool", "deck_bed", "floor_cushions", "umbrella_shell", "umbrella_petal", "sun_sail",
	"deck_rug", "flag_post", "surfboard", "cove_picnic", "cove_table"]
const JOIN := 6.5                  # how near a coloured piece has to stand to be joined
const SET_REACH := 9.0             # how far round the brush a whole set goes
const SET_MOST := 24
## Light enough to go on the deck of the Willow, too.
const ABOARD := ["cove_chair", "cove_stool", "cove_table", "floor_cushions", "crate_stack", "pot_group", "deck_lanterns"]
const FLOWERY := ["flower_rail", "hanging_pot", "pot_group"]

const RUG_STEP := 0.5
const RUG_LEAST := Vector2(1.0, 1.0)
const RUG_MOST := Vector2(9.0, 9.0)
const RUG_AREA := 27.0             # square metres
const RUG_FIBRE := 0.8             # fibre for each square metre

const RACK_ROOM := 6
const DRY_DAYS := 0.45             # of a fine, breezy day
const BAIT_FISH := 100.0           # seconds of biting one small fish is good for
const BAIT_MOST := 900.0
const BAIT_KILOS := 1.5            # bigger ones are worth more at the shop
const HUT_REACH := 18.0
const HUT_BITE := 1.4
const LAMP_REACH := 12.0
const LAMP_BITE := 1.25
const LINE_REACH := 26.0           # how far you can wander from a rod in its holder
const HOLDER_BITE := 14.0          # seconds you have to get back to it
const BELL_REACH := 24.0           # a bite rings bells this near
const BELL_HEARD := 90.0


static func install_items(list: Dictionary) -> void:
	list.merge(ITEMS)


## Edge pieces that work as a rail: the same height, and you can't walk through them.
static func railing(kind: String) -> bool:
	return kind in RAILS


## A rug costs what its cloth weighs.
static func rug_cost(size: Vector2) -> Dictionary:
	return {"fibre": maxi(3, ceili(size.x * size.y * RUG_FIBRE))}


static func rug_size(size: Vector2) -> Vector2:
	var s := size.snappedf(RUG_STEP).clamp(RUG_LEAST, RUG_MOST)
	while s.x * s.y > RUG_AREA:
		if s.x > s.y:
			s.x -= RUG_STEP
		else:
			s.y -= RUG_STEP
	return s


static func size_of(kind: String, d: Dictionary) -> Vector3:
	if kind == "deck_rug" and d.get("w") is float and d.get("d") is float:
		return Vector3(d.w, 0.04, d.d)
	return PIECES[kind].get("size", Vector3(3, 1, 0.2))


## Which of its looks a piece wears: its own number until somebody chooses.
static func look_of(kind: String, id: int, d: Dictionary) -> int:
	var many: int = LOOKS.get(kind, 1)
	return posmod(int(d.get("look", id * 5 + id / 3)), many)
