class_name FairData
extends RefCounted
## A ferris wheel by the sea, and two arcade cabinets with small games of our own. Names, prices, sizes
## and every number that is tuned. How they look and what they do is in the files beside this.

const WHEEL := "ferris_wheel"
const HOOK := "arcade_hook"
const CRABS := "arcade_crabs"
const CABINETS := [HOOK, CRABS]
const KINDS := [WHEEL, HOOK, CRABS]
## What nobody has two of.
const ONE := [WHEEL]

const BIG := "ferris_wheel"
const ARCADE := "arcade"

const PIECES := {
	WHEEL: {"name": "Ferris wheel", "tab": "Structure", "slot": "free", "cost": {"plank": 50, "copper": 24, "glass": 14, "gear": 8, "rope": 6, "circuit": 2}, "size": Vector3(6.4, 12.0, 5.8), "dry": true,
		"about": "Eight acorns for two. People pay for a round. Needs sparks, and level ground near the water"},
	HOOK: {"name": "Deep hook cabinet", "tab": "Home", "slot": "free", "cost": {"plank": 6, "copper": 3, "glass": 3, "circuit": 2}, "size": Vector3(1.04, 1.96, 0.96), "dry": true,
		"about": "A game for one: a hook, fish and jellyfish. People put coins in. Needs sparks"},
	CRABS: {"name": "Crab castle cabinet", "tab": "Home", "slot": "free", "cost": {"plank": 7, "copper": 4, "glass": 3, "circuit": 2}, "size": Vector3(1.44, 1.96, 0.96), "dry": true,
		"about": "A game for two: push the other crab off the castle. People put coins in. Needs sparks"},
}
const IDEAS := {
	BIG: {"name": "Ferris wheel", "about": "A big wheel by the sea, with lights at night. Runs on sparks", "price": 7500, "branch": "Big plans", "card": Vector2i(3, 3), "pieces": [WHEEL],
		"tip": "Put it near the water. Pull its lever, and let people in when an acorn stops"},
	ARCADE: {"name": "Arcade corner", "about": "On sparks: two cabinets with games, for you and for guests", "price": 2000, "branch": "Big plans", "card": Vector2i(2, 3), "pieces": [HOOK, CRABS],
		"tip": "They need sparks. Put them in the restaurant or on the beach, with room in front"},
}

## Sparks a second while they work. The wheel's lights alone are a part of it.
const TURNS := 5.0
const LIGHTS := 1.5
const SCREEN := 0.8
const POWER := {
	WHEEL: {"draw": TURNS, "external": true, "rank": 2},
	HOOK: {"draw": SCREEN, "external": true, "rank": 3}, CRABS: {"draw": SCREEN, "external": true, "rank": 3},
}

# ------------------------------------------------------------------ people and coins, tuned with tests/fair.gd PART=econ

const NEAR := 45.0                  # people only come while somebody is this close
const FIRST := 0.035                # share of the day
const LAST := 0.84                  # the wheel is nicest in the evening
const SEASON := [0.85, 0.72, 1.0, 1.5]
const RAIN := 2.0
const EVENING := 0.75
const MOST := 14                    # people of ours in the whole world, at the wheel and the cabinets together
const PATIENT := 100.0

const TICKET := 14
const TIPS := [0, 4, 8, 12, 16]     # by how they liked it
const GAP_HAND := 15.0              # seconds between two groups while somebody works the lever
const GAP_ALONE := 46.0             # and when it's left to itself
const PAIRS := 0.65

const COIN := 11                    # one game, each
const BOX := 220                    # the coin box is full then, and nobody can put one in
const GAP_GAME := 34.0              # seconds between two who'd like to play
const GAP_KEEN := 20.0              # while somebody plays well
const GOOD := 20                    # more from somebody who played against you
const AFTER_DINNER := 0.34          # of the restaurant's guests stop at a cabinet on their way out

const TOP := 5                      # best scores on a cabinet
const NAME_MOST := 24


static func open_now() -> bool:
	return Clock.part() > FIRST and Clock.part() < LAST


## More come when it's warm, fewer in the rain, and most of all when the sun goes down.
static func rush(world: World) -> float:
	var g: float = SEASON[Seasons.now()]
	if world.weather.is_raining():
		g *= RAIN
	if Clock.part() > 0.48:
		g *= EVENING
	return g


static func draw_of(p: Base.Piece) -> float:
	if p.kind != WHEEL:
		return SCREEN
	return TURNS if FairWheel.speed(p, Clock.now) > 0.001 or float(FairWheel.spin(p).v1) > 0.0 else LIGHTS


## The best scores of a cabinet, whatever the save says: [[score, name], ...], the best one first.
static func best(p: Base.Piece) -> Array:
	var out: Array = []
	var list: Variant = p.data.get("top")
	for row: Variant in list if list is Array else []:
		if row is Array and row.size() == 2 and (row[0] is int or row[0] is float) and row[1] is String and out.size() < TOP:
			out.append([clampi(int(row[0]), 0, 9999), (row[1] as String).left(NAME_MOST)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return out


static func coins(p: Base.Piece) -> int:
	var n: Variant = p.data.get("coins", 0)
	return clampi(int(n), 0, 9999) if n is int or n is float else 0
