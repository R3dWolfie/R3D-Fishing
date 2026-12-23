class_name SeaFood
## What the sea farm brings to the kitchen. The first dish needs no window and no stove:
## hold noodle kelp over a fire, like a marshmallow, and it's noodles. Three more are on
## the stove (Cookbook.DISHES), which burns wild kelp too.

const ITEMS := {
	"roe": {"name": "Roe", "food": 6, "about": "Little golden eggs your fish left for you"},
	"kelp_noodles": {"name": "Kelp noodles", "food": 14, "drink": 4, "buff": "warm", "buff_seconds": 240.0, "about": "Warm inside for 4 min: cold won't slow you"},
	# The pets' list has it too and comes later. The stove wants to know it now.
	"kelp": {"name": "Kelp", "hold": true},
}
## What becomes of things held over a fire, apart from marshmallows. For Toasting.
const OVER_FIRE := {"noodle_kelp": "kelp_noodles"}


static func install(list: Dictionary) -> void:
	list.merge(ITEMS)
