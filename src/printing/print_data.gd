class_name PrintData
extends RefCounted
## The print shop: what a printed thing is, what printers there are and what they cost. A thing says itself what it
## is, like a jar does: "print:tugboat:3:poppy" is a red tugboat with three stars, "print:whale:2:bluebell+daisy" a
## whale in two colours. So it can go into any pack, chest or world.

const MARK := "print:"
const PRINTER := "shop_printer"
const COUNTER := "print_counter"

## One piece that gets better where it stands: `level` 1 to 3 in its data. All of them need sparks, none goes by hand.
## slow: times a model's seconds. mess: how often a print comes loose. most: the biggest model (`big`).
const LEVELS := {
	1: {"name": "Wobbly printer", "price": 0, "slow": 1.6, "mess": 0.35, "most": 1, "colors": 1, "draw": 2.0},
	2: {"name": "Good printer", "price": 1200, "slow": 1.0, "mess": 0.15, "most": 2, "colors": 1, "draw": 4.0},
	3: {"name": "Rainbow printer", "price": 4000, "slow": 0.6, "mess": 0.06, "most": 3, "colors": 2, "draw": 7.0},
}

## big: which printer it takes. filament, seconds: what one uses. price: at one star, before the colours.
const MODELS := {
	"tugboat": {"name": "Tugboat", "big": 1, "filament": 1, "seconds": 25.0, "price": 16},
	"duck": {"name": "Duck", "big": 1, "filament": 1, "seconds": 22.0, "price": 14},
	"star": {"name": "Star", "big": 1, "filament": 1, "seconds": 18.0, "price": 12},
	"cup": {"name": "Pencil cup", "big": 1, "filament": 1, "seconds": 28.0, "price": 18},
	"octopus": {"name": "Octopus", "big": 2, "filament": 2, "seconds": 40.0, "price": 36},
	"mushroom": {"name": "Mushroom lamp", "big": 2, "filament": 2, "seconds": 45.0, "price": 42},
	"snail": {"name": "Snail", "big": 2, "filament": 2, "seconds": 38.0, "price": 34},
	"whale": {"name": "Whale", "big": 3, "filament": 4, "seconds": 75.0, "price": 95},
	"castle": {"name": "Castle", "big": 3, "filament": 5, "seconds": 90.0, "price": 120},
	"dragon": {"name": "Dragon", "big": 3, "filament": 5, "seconds": 95.0, "price": 130},
}

const PLAIN := "plain"
## A flower beside the spool dyes it. In a sentence, and how it looks.
const COLORS := {
	PLAIN: ["cream", "f3e6cf"], "daisy": ["white", "fbf6ea"], "poppy": ["red", "e2483a"], "tulip": ["pink", "f58fb0"],
	"sunflower": ["yellow", "f7c23a"], "bluebell": ["blue", "5f8fe0"], "lavender": ["purple", "a07fd8"],
	"peachbloom": ["peach", "ee9e82"], "plum_bell": ["plum", "a6659c"], "honey_spire": ["gold", "e1a950"],
}


## A printed model or something made by hand at the lathe and the router (src/brass), {} for neither.
static func info(model: Variant) -> Dictionary:
	return MODELS.get(model, BrassData.THINGS.get(model, {}))


static func id(model: String, stars: int, colors: Array) -> String:
	return "%s%s:%d:%s" % [BrassData.MARK if BrassData.THINGS.has(model) else MARK, model, clampi(stars, 1, 3), "+".join(PackedStringArray(colors))]


## {model, stars, colors}, or {} for anything that isn't one of ours.
static func read(item: Variant) -> Dictionary:
	if item is not String or not (item.begins_with(MARK) or item.begins_with(BrassData.MARK)) or item.length() > 64:
		return {}
	var parts: PackedStringArray = String(item).split(":")
	if parts.size() != 4 or not (BrassData.THINGS if parts[0] == "made" else MODELS).has(parts[1]) or not parts[2] in ["1", "2", "3"]:
		return {}
	var colors := Array(parts[3].split("+"))
	if colors.is_empty() or colors.size() > 2 or not colors.all(func(c: String) -> bool: return COLORS.has(c)):
		return {}
	return {"model": parts[1], "stars": parts[2].to_int(), "colors": colors}


static func is_one(item: Variant) -> bool:
	return not read(item).is_empty()


## "a red tugboat", "a blue and white whale"
static func words(model: String, colors: Array) -> String:
	var said := " and ".join(PackedStringArray(colors.map(func(c: String) -> String: return shade(model, c)))) + " " + String(info(model).name).to_lower()
	return ("an " if said[0] in "aeiou" else "a ") + said


## A colour before the thing's name: "red", and for bare wood "wooden".
static func shade(model: String, c: String) -> String:
	return ("brass" if BrassData.metal(model) else "wooden") if c == PLAIN and BrassData.THINGS.has(model) else COLORS[c][0]


static func color(flower: String) -> Color:
	return Color(COLORS[flower][1])


## What the thing is worth across the counter, before a tip.
static func price(model: String, stars: int, colors: Array) -> int:
	var extra := 0.0
	for c: String in colors:
		extra += 0.0 if c == PLAIN else 0.15
	return roundi(info(model).price * (1.0 + 0.35 * (stars - 1)) * (1.0 + extra))
