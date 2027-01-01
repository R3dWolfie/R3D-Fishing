class_name BrassData
extends RefCounted
## Things made by hand on the lathe and the CNC router, for the print shop's counter and for home. One says itself
## what it is, like a print: "made:top:3:poppy" is a red spinning top with three stars, "made:bell:2:plain" a bell.
## Brass comes from copper and keeps its colour. Wood can have a flower's.

const MARK := "made:"
const IDEA := "wood_and_brass"
const LATHE := "lathe"
const ROUTER := "cnc"
const BENCHES := [LATHE, ROUTER]

const IDEAS := {
	IDEA: {"name": "Wood and brass orders", "about": "People ask for turned and carved things too. Brings the lathe and the CNC router", "price": 2000, "needs": "print_shop", "branch": "Big plans", "card": Vector2i(3, 1),
		"pieces": [LATHE, ROUTER], "tip": "Look at the lathe. It lets you make something by hand, and that's what people ask for"},
}

## at: the machine. cost: what goes in. price: at one star, before the colour. seconds: how long the router carves.
## On the lathe: curve, [how far along, how thick] from the foot to the top, as a part of the thickest. long and
## thick are the size of the piece that spins, in metres. does: what it does at home.
const THINGS := {
	"top": {"name": "Spinning top", "at": LATHE, "big": 1, "cost": {"plank": 1}, "price": 17, "does": "spin", "long": 0.52, "thick": 0.135,
		"curve": [[0.0, 0.30], [0.16, 0.36], [0.44, 0.90], [0.58, 0.90], [0.78, 0.36], [1.0, 0.32]]},
	"pawn": {"name": "Chess piece", "at": LATHE, "big": 1, "cost": {"plank": 1}, "price": 20, "does": "", "long": 0.66, "thick": 0.125,
		"curve": [[0.0, 0.94], [0.12, 0.90], [0.34, 0.42], [0.58, 0.36], [0.68, 0.60], [0.84, 0.66], [1.0, 0.34]]},
	"eggcup": {"name": "Egg cup", "at": LATHE, "big": 1, "cost": {"plank": 1}, "price": 16, "does": "", "long": 0.48, "thick": 0.130,
		"curve": [[0.0, 0.80], [0.14, 0.72], [0.36, 0.34], [0.50, 0.38], [0.74, 0.84], [1.0, 0.88]]},
	"bowl": {"name": "Bowl", "at": LATHE, "big": 1, "cost": {"plank": 2}, "price": 27, "does": "", "long": 0.36, "thick": 0.160,
		"curve": [[0.0, 0.46], [0.20, 0.44], [0.52, 0.78], [0.80, 0.94], [1.0, 0.94]]},
	"holder": {"name": "Candle holder", "at": LATHE, "big": 1, "metal": true, "cost": {"copper": 2}, "price": 32, "does": "light", "long": 0.58, "thick": 0.130,
		"curve": [[0.0, 0.94], [0.16, 0.86], [0.36, 0.34], [0.54, 0.56], [0.70, 0.34], [0.86, 0.66], [1.0, 0.70]]},
	"bell": {"name": "Bell", "at": LATHE, "big": 1, "metal": true, "cost": {"copper": 3}, "price": 36, "does": "ring", "long": 0.44, "thick": 0.155,
		"curve": [[0.0, 0.94], [0.16, 0.88], [0.40, 0.60], [0.68, 0.50], [0.86, 0.38], [1.0, 0.30]]},
	"rocker": {"name": "Rocking duck", "at": ROUTER, "big": 1, "cost": {"plank": 2}, "price": 30, "does": "rock", "seconds": 30.0},
	"fishsign": {"name": "Fish sign", "at": ROUTER, "big": 1, "cost": {"plank": 2}, "price": 26, "does": "", "seconds": 24.0},
	"box": {"name": "Button box", "at": ROUTER, "big": 1, "cost": {"plank": 3}, "price": 38, "does": "open", "seconds": 36.0},
	"number": {"name": "Door number", "at": ROUTER, "big": 1, "metal": true, "cost": {"copper": 2}, "price": 24, "does": "", "seconds": 20.0},
}
const WOOD := ["plain wood", "dcae74"]
const BRASS := ["brass", "e0ab4c"]


static func metal(model: String) -> bool:
	return THINGS.get(model, {}).get("metal", false)


static func color(model: String, flower: String) -> Color:
	if flower != PrintData.PLAIN:
		return PrintData.color(flower)
	return Color(BRASS[1] if metal(model) else WOOD[1])


static func is_bench(p: Base.Piece) -> bool:
	return p != null and p.kind in BENCHES


static func at(kind: String) -> Array:
	return THINGS.keys().filter(func(m: String) -> bool: return THINGS[m].at == kind)


## What goes in, or {} for something this machine can't make.
static func cost(kind: String, model: Variant, colors: Variant) -> Dictionary:
	if model is not String or not THINGS.has(model) or THINGS[model].at != kind or colors is not Array or colors.size() != 1:
		return {}
	var flower: Variant = colors[0]
	if flower is not String or not PrintData.COLORS.has(flower) or metal(model) and flower != PrintData.PLAIN:
		return {}
	var out: Dictionary = THINGS[model].cost.duplicate()
	if flower != PrintData.PLAIN:
		out[flower] = 1
	return out


## What people here can ask for: only what a machine that stands somewhere can make.
static func able(world: World) -> Array:
	if not Ideas.has(IDEA):
		return []
	world.neighbours.rooms.index()
	var out: Array = []
	for kind: String in BENCHES:
		if not world.neighbours.rooms.kinds.get(kind, []).is_empty():
			out.append_array(at(kind))
	return out


static func has_bench(world: World, kind: String) -> bool:
	return Ideas.has(IDEA) and not world.neighbours.rooms.kinds.get(kind, []).is_empty()
