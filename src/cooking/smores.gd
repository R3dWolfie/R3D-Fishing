class_name Smores
## Cocoa, chocolate, marshmallows and biscuits: a small sweet loop around the fire.

const CROP := "cocoa"
const BEANS := "cocoa_beans"
const RAW := "marshmallow"
const TOASTED := "toasted_marshmallow"
const BURNT := "burnt_marshmallow"
const SMORE := "smore"
## What a golden marshmallow takes with it when you have the rest.
const SQUISH := {"chocolate": 1, "honey_biscuit": 1}

## Seconds over the flames: white until GOLDEN, golden until BROWN, toasty until BLACK.
const GOLDEN := 2.6
const BROWN := 5.2
const BLACK := 8.0

const ITEMS := {
	"cocoa_beans": {"name": "Cocoa beans", "crop": "cocoa", "shop": "wants a greenhouse", "about": "Grow them under glass, in a greenhouse or under a skylight. In the open they grow very slowly. Or melt them into chocolate at a campfire"},
	"chocolate": {"name": "Chocolate", "food": 8},
	"marshmallow": {"name": "Marshmallow", "food": 4, "about": "Hold it by a fire and hold left mouse to toast it"},
	"honey_biscuit": {"name": "Honey biscuit", "food": 9},
	"toasted_marshmallow": {"name": "Toasted marshmallow", "food": 10, "buff": "legs", "buff_seconds": 90.0, "about": "Warm and gooey. Quick legs for a little while"},
	"burnt_marshmallow": {"name": "Burnt marshmallow", "food": 8, "about": "A little crunchy, still sweet inside"},
	"smore": {"name": "S'more", "food": 34, "buff": "legs", "buff_seconds": 300.0, "about": "Quick legs for a good while"},
}
## A bit slower than potatoes, and it wants water. Away from glass it creeps (Greenhouse.pace).
const CROP_SPEC := {"name": "Cocoa", "days": 0.62, "liking": "thirsty", "gives": {"cocoa_beans": 6}}
const PRICE := 20
## Appended after every other recipe, so older recipe numbers keep their meaning.
const RECIPES := [
	{"at": "campfire", "gives": "chocolate", "count": 2, "cost": {"cocoa_beans": 2, "honey": 1}, "seconds": 9.0},
	{"at": "campfire", "gives": "marshmallow", "count": 3, "cost": {"egg": 1, "honey": 1}, "seconds": 8.0},
	{"at": "campfire", "gives": "honey_biscuit", "count": 3, "cost": {"coconut": 1, "honey": 1}, "seconds": 8.0},
	{"at": "campfire", "gives": "smore", "cost": {"toasted_marshmallow": 1, "chocolate": 1, "honey_biscuit": 1}, "seconds": 4.0},
]


static func install(list: Dictionary, crops: Dictionary, prices: Dictionary) -> void:
	list.merge(ITEMS)
	crops[CROP] = CROP_SPEC.duplicate(true)
	prices[BEANS] = PRICE


## What you hold when you pull the stick back, "" if it never got warm enough.
static func outcome(seconds: float) -> String:
	if seconds < GOLDEN:
		return ""
	return BURNT if seconds >= BLACK else TOASTED


static func golden(seconds: float) -> bool:
	return seconds >= GOLDEN and seconds < BROWN


static func word(seconds: float) -> String:
	if seconds < GOLDEN * 0.55:
		return "Warming up"
	if seconds < GOLDEN:
		return "Nearly golden"
	if seconds < BROWN:
		return "Golden"
	return "Toasty brown" if seconds < BLACK else "Burnt"


## The marshmallow's colour after this long over the flames.
static func tint(seconds: float) -> Color:
	var stops := [[0.0, Color("fbf7ef")], [GOLDEN * 0.6, Color("f8e8c6")], [GOLDEN, Color("f3c76d")],
		[(GOLDEN + BROWN) * 0.5, Color("e6a24b")], [BROWN, Color("c47d3e")], [BLACK - 0.5, Color("8a5130")], [BLACK, Color("3d2d2a")]]
	for i in range(1, stops.size()):
		if seconds < stops[i][0]:
			var from: Array = stops[i - 1]
			return (from[1] as Color).lerp(stops[i][1], (seconds - from[0]) / (stops[i][0] - from[0]))
	return stops[-1][1]
