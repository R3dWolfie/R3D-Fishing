class_name TidyData
extends RefCounted
## What gathers and puts away by itself: the pieces, the ideas that open them, what a
## wind-up crab does beside each thing in the world, and what sinks into a cradle.

const CRAB := "windup_crab"
const SNAIL := "windup_snail"
const MOLE := "windup_mole"
const TOYS := [CRAB, SNAIL, MOLE]          # what one winds up: src/tidy/toys.gd
const CRADLE := "drift_cradle"
const LINE := "basket_line"
const POST := "line_post"
const BARREL := "fish_barrel"
const GATHERERS := [CRAB, SNAIL, MOLE, CRADLE]

const PIECES := {
	"windup_crab": {"name": "Wind-up crab", "tab": "Work", "slot": "free", "cost": {"wood": 3, "stone": 2, "fibre": 3}, "size": Vector3(0.9, 0.86, 0.94),
		"about": "Set it beside a rock, ore, sand, kelp, a tree or a garden bed. Wound up, it works until evening"},
	"windup_snail": {"name": "Wind-up snail", "tab": "Work", "slot": "free", "cost": {"plank": 1, "copper": 3, "rope": 1}, "size": Vector3(0.74, 0.96, 1.1),
		"about": "Set it beside a garden bed, a rain barrel close by. Wound up, it waters until evening"},
	"windup_mole": {"name": "Wind-up mole", "tab": "Work", "slot": "free", "cost": {"plank": 3, "copper": 1, "fibre": 4}, "size": Vector3(0.86, 0.95, 0.86),
		"about": "Set it beside a garden bed and give it seeds. It plants again what stood there"},
	"basket_line": {"name": "Basket line", "tab": "Work", "slot": "cable", "cost": {"fibre": 3},
		"about": "Click a crab, then a chest: what it has goes there by itself. Up to 16 m"},
	"line_post": {"name": "Line post", "tab": "Work", "slot": "free", "cost": {"wood": 2}, "size": Vector3(0.6, 2.2, 0.6),
		"about": "Takes a basket line round a corner or further away. Up to four lines"},
	"drift_cradle": {"name": "Wood cradle", "tab": "Work", "slot": "free", "cost": {"wood": 4, "fibre": 6}, "size": Vector3(1.7, 1.5, 1.7), "wet": true,
		"about": "Set it on the sea floor. Wood and other things sink into it, more in the rain"},
	"fish_barrel": {"name": "Fish barrel", "tab": "Work", "slot": "free", "cost": {"plank": 6, "glass": 4, "copper": 2}, "size": Vector3(1.24, 1.5, 1.24),
		"about": "Fish traps on a basket line send their fish here. Holds 20 until you take them"},
}

## The first one is meant for the first days: cheap, and with the line that brings things home.
const IDEAS := {
	"little_helpers": {"name": "Little helpers", "about": "A crab that digs for you, and a line that brings it home", "price": 20, "branch": "Workshop", "card": Vector2i(0, 0), "pieces": [CRAB, LINE, POST],
		"tip": "Set a wind-up crab beside a rock, ore, sand or kelp. Wind it up again every morning"},
	"tin_snail": {"name": "A snail that waters", "about": "For whoever has carried enough cans to the garden", "price": 40, "branch": "Workshop", "card": Vector2i(0, 3), "pieces": [SNAIL],
		"tip": "Set a wind-up snail beside a garden bed, with a rain barrel close by"},
	"tin_mole": {"name": "A mole that plants", "about": "For whoever has planted enough by paw", "price": 40, "branch": "Workshop", "card": Vector2i(1, 3), "pieces": [MOLE],
		"tip": "Set a wind-up mole beside a garden bed. It plants what stood there before, with seeds you give it"},
	"sinking_wood": {"name": "Wood cradle", "about": "Wood and other things sink into a cradle on the sea floor", "price": 30, "branch": "Workshop", "card": Vector2i(0, 2), "pieces": [CRADLE],
		"tip": "Set a wood cradle on the sea floor under open water. It fills by itself, faster in the rain"},
	"fish_barrels": {"name": "Fish barrel", "about": "Traps on a line keep their fish fresh in one barrel", "price": 60, "branch": "Workshop", "card": Vector2i(3, 0), "pieces": [BARREL]},
}

## Sparks a second a toy takes by day instead of being wound up. It shares them like a lamp, within 7.5 m.
const POWER := {"draw": 0.5, "external": true}

const BASKET := {CRAB: 20, MOLE: 20, SNAIL: 0, CRADLE: 20}
const DIG_PACE := 1.5              # they sleep at night, so a day's digging is what it always was
const NEAR_NODE := 3.4             # how far from the look a crab still finds something to stand by
const CRADLE_APART := 5.0
const CRADLE_SECONDS := 30.0
const BED_SECONDS := 5.0           # one ripe place in a garden bed
const ENOUGH := 100                # a machine that keeps going stops when the chests around hold this many
const RAIN := 1.0                  # how much faster a cradle fills in full rain

## What a crab does beside a thing in the world: seconds for one, what it brings (first the
## usual, then what comes every few), how far off its middle stands and the tool in its claw.
## Enough that a few crabs keep a home in stone, sand, copper and wood; by hand is still
## far quicker for a while. What is rare stays slow.
const WORK := {
	"boulder": {"seconds": 20.0, "gives": ["stone"], "away": 1.85, "tool": "pick"},
	"pebble": {"seconds": 20.0, "gives": ["stone"], "away": 0.75, "tool": "pick"},
	"copper": {"seconds": 35.0, "gives": ["copper_ore"], "away": 1.52, "tool": "pick"},
	"scrap": {"seconds": 60.0, "gives": ["scrap"], "away": 1.45, "tool": "pick"},
	"crystal": {"seconds": 90.0, "gives": ["crystal"], "away": 1.30, "tool": "pick"},
	"warm_stone": {"seconds": 110.0, "gives": ["warm_stone"], "away": 1.35, "tool": "pick"},
	"sandpile": {"seconds": 20.0, "gives": ["sand"], "away": 1.25, "tool": "scoop"},
	"kelp": {"seconds": 22.0, "gives": ["fibre", "fibre", "fibre", "kelp"], "away": 1.05, "tool": "snip"},
	"tuft": {"seconds": 25.0, "gives": ["fibre"], "away": 0.75, "tool": "snip"},
	"driftwood": {"seconds": 35.0, "gives": ["wood"], "away": 0.95, "tool": "snip"},
	"palm": {"seconds": 30.0, "gives": ["wood", "wood", "wood", "coconut"], "away": 1.0, "tool": "snip"},
	"pine": {"seconds": 28.0, "gives": ["wood"], "away": 1.05, "tool": "snip"},
	"glowcap": {"seconds": 45.0, "gives": ["glowcap"], "away": 0.85, "tool": "snip"},
	"daisy": {"seconds": 50.0, "gives": ["daisy"], "away": 0.75, "tool": "snip"},
	"poppy": {"seconds": 50.0, "gives": ["poppy"], "away": 0.75, "tool": "snip"},
	"tulip": {"seconds": 50.0, "gives": ["tulip"], "away": 0.75, "tool": "snip"},
	"sunflower": {"seconds": 50.0, "gives": ["sunflower"], "away": 0.75, "tool": "snip"},
	"bluebell": {"seconds": 50.0, "gives": ["bluebell"], "away": 0.75, "tool": "snip"},
	"lavender": {"seconds": 50.0, "gives": ["lavender"], "away": 0.75, "tool": "snip"},
}
## With nothing beside it a crab rakes the ground for pebbles. That is the stone of a home
## on the sea floor, where no pebbles lie about.
const RAKE := {"seconds": 30.0, "gives": ["stone", "stone", "sand"], "away": 0.0, "tool": "scoop"}

## What sinks from the waves, and how often. Wood first: nothing grows it down there.
const SINKS := [["wood", 60], ["fibre", 14], ["driftwood", 5], ["coconut", 5], ["rope", 4], ["seed", 5], ["sapling_palm", 3], ["sapling_pine", 2], ["sea_glass_blue", 1], ["sea_glass_fern", 1]]
const SEEDS := ["seed_potato", "seed_carrot", "seed_pea", "seed_flax", "seed_tomato"]

## Where a basket line hooks on, above the middle of a piece. Chests get theirs from their
## size, machines too. Other parts of the game add their own kinds here before a world opens.
static var PORTS := {
	"mussel_rope": Vector3(0.86, 2.6, 0), "fish_pen": Vector3(1.6, 2.1, 0),      # the sea farm
	CRAB: Vector3(0, 1.32, -0.78),         # on a stick of its own behind it, so it can walk about
	MOLE: Vector3(-0.4, 1.3, -0.32),       # beside its tub
	"spark_mill": Vector3(0.42, 1.12, -0.1), "flour_mill": Vector3(0.42, 1.12, -0.1),      # beside it on the table
	CRADLE: Vector3(0.65, 2.0, 0.355),     # on top of one arm
	POST: Vector3(0, 2.05, 0),
	BARREL: Vector3(0, 2.05, 0),
	"trap": Vector3(0.66, 1.5, 0),         # on a stick of its own beside the wicker
	"campfire": Vector3(0.42, 1.36, -0.66),        # well behind the spit
	"chest": Vector3(0, 1.88, 0),          # over the opening, high enough for a shell to rest over the sign
	"parts_shelf": Vector3(0.56, 2.42, -0.12),
	"cafe_icebox": Vector3(0, 2.32, 0),
	"big_fridge": Vector3(0, 2.62, 0.10),
	"popcorn_cart": Vector3(0.62, 2.45, -0.34),
	"delivery_crate": Vector3(-0.05, 2.05, 0),
	"goods_pot": Vector3(0.70, 1.75, -0.22),       # src/trade
	"goods_barrel": Vector3(0, 1.80, 0),
}
## What the foot of the mast stands on, above the ground, for those with a mast right under the hook.
static var FEET := {CRAB: 0.0, MOLE: 0.02, CRADLE: 1.33, "parts_shelf": 1.80, "trap": 0.0, "campfire": 0.0}

## Around these a pole stands on its own foot, clear of whatever opens, and reaches over with an
## arm. The first place nothing else stands in is taken. The last one is always free: in front.
static var POLES := {
	"chest": [Vector3(0.67, 0, -0.05), Vector3(-0.67, 0, -0.05), Vector3(0, 0, -0.68), Vector3(0.47, 0, 0.47)],
	"delivery_crate": [Vector3(-0.96, 0, 0), Vector3(0, 0, -0.76), Vector3(0.98, 0, 0), Vector3(0.6, 0, 0.72)],
	"big_fridge": [Vector3(0.78, 0, -0.05), Vector3(-0.78, 0, -0.05), Vector3(0, 0, -0.80), Vector3(0.78, 0, 0.60)],
	"popcorn_cart": [Vector3(0.74, 0, -0.34), Vector3(0.10, 0, -0.62), Vector3(-0.74, 0, -0.34), Vector3(0.10, 0, -0.62)],
	"cafe_icebox": [Vector3(0.76, 0, -0.05), Vector3(-0.76, 0, -0.05), Vector3(0, 0, -0.78), Vector3(0.54, 0, 0.56)],
	BARREL: [Vector3(0.74, 0, 0), Vector3(-0.74, 0, 0), Vector3(0, 0, -0.74), Vector3(0, 0, 0.74)],
	"goods_barrel": [Vector3(0.74, 0, 0), Vector3(-0.74, 0, 0), Vector3(0, 0, -0.74), Vector3(0, 0, 0.74)],
}


## One thing that sank into a cradle.
static func sunk(roll: float, again: float) -> String:
	var all := 0
	for row: Array in SINKS:
		all += int(row[1])
	var at := roll * all
	for row: Array in SINKS:
		at -= int(row[1])
		if at < 0.0:
			return SEEDS[clampi(int(again * SEEDS.size()), 0, SEEDS.size() - 1)] if row[0] == "seed" else row[0]
	return "wood"


## Beside a garden bed it picks what is ripe and pulls weeds, with scissors on a long arm. Fruit
## trees and nests it can reach from where it stands.
const TEND := {"seconds": BED_SECONDS, "gives": [], "away": 0.0, "tool": "arm"}
const REAPS := {"seconds": BED_SECONDS, "gives": [], "away": 0.0, "tool": "snip"}


static func work_at(harvest: Harvest, node: int) -> Dictionary:
	return WORK.get(harvest.kinds[node], RAKE) if node >= 0 and node < harvest.kinds.size() else RAKE


## How far apart line ends may be, and how many hang on one.
const SPAN := 16.0
const MOVED := 1.6                 # a line that's up already may be longer: hooks moved a little since
const LINES_PER_END := 4
const MOST_LINES := 400
const END_REACH := 8.5


static func has_end(kind: String) -> bool:
	return PORTS.has(kind) or Base.is_store(kind) or Base.is_machine(kind) or kind in Works.kinds()


static func hook(kind: String) -> Vector3:
	if PORTS.has(kind):
		return PORTS[kind]
	# Over the back corner of a machine.
	var size: Vector3 = Pieces.LIST[kind].get("size", Vector3.ONE)
	return Vector3(size.x * 0.42, size.y + 0.64, -size.z * 0.5 + 0.12)


## Where the pole of this piece may stand, best first, or nothing: then it's right under the hook.
static func poles(kind: String) -> Array:
	if POLES.has(kind) or PORTS.has(kind) or not Base.is_machine(kind):
		return POLES.get(kind, [])
	var size: Vector3 = Pieces.LIST[kind].size
	return [Vector3(size.x * 0.42, 0, -size.z * 0.5 - 0.1), Vector3(size.x * 0.5 + 0.1, 0, -size.z * 0.3), Vector3(-size.x * 0.5 - 0.1, 0, -size.z * 0.3), Vector3(size.x * 0.42, 0, -size.z * 0.5 - 0.1)]


## How much longer than its shape the mast is drawn, so it reaches what it stands on.
static func mast_reach(kind: String) -> float:
	return hook(kind).y - 0.66 - float(FEET.get(kind, 0.0))


## Where the line hangs on this piece, in the world.
static func pin(p: Base.Piece) -> Vector3:
	# A crab on a slope leans with it, and its hook with the crab.
	return p.pos + (p.node.basis.orthonormalized() * hook(p.kind) if p.node != null else hook(p.kind).rotated(Vector3.UP, p.yaw))
