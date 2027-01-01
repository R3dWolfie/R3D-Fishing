class_name LivelyData
extends RefCounted
## Things for a restaurant's evenings. "Lights and music": a sushi train on rails you lay yourself, a
## popcorn cart, a neon sign and a jukebox. "Easy evenings": a dishwasher and a big fridge.
## Every one keeps what it knows in its piece's data, and without sparks it only stands there.

const STATION := "train_station"
const RAIL := "train_rail"
const CORNER := "train_corner"
const RAILS := [STATION, RAIL, CORNER]
const POPCORN := "popcorn_cart"
const NEON := "neon_sign"
const JUKEBOX := "jukebox"
const WASHER := "dishwasher"
const FRIDGE := "big_fridge"
const MACHINES := [STATION, POPCORN, NEON, JUKEBOX, WASHER, FRIDGE]
const KINDS := RAILS + [POPCORN, NEON, JUKEBOX, WASHER, FRIDGE]
## Rails are laid one after the other. Of the rest one is enough.
const ONE := [STATION, POPCORN, NEON, JUKEBOX, WASHER, FRIDGE]

const LIVELY := "lights_music"
const EASY := "easy_evenings"

const TOP := 0.80                  # the wood beside the rails
const PIECES := {
	STATION: {"name": "Sushi train", "tab": "Home", "slot": "free", "cost": {"plank": 4, "copper": 4, "gear": 2, "circuit": 1}, "size": Vector3(1.50, 1.16, 1.00), "top": TOP, "table": true, "dry": true,
		"about": "A small train with three wagons for plates. Lay rails from it. Needs sparks"},
	RAIL: {"name": "Train rail", "tab": "Home", "slot": "free", "cost": {"plank": 2, "copper": 1}, "size": Vector3(1.50, 0.92, 1.00), "top": TOP, "table": true, "dry": true,
		"about": "Joins the sushi train's rails. Guests can sit at it"},
	CORNER: {"name": "Train corner", "tab": "Home", "slot": "free", "cost": {"plank": 2, "copper": 1}, "size": Vector3(1.25, 0.92, 1.25), "top": TOP, "table": true, "dry": true,
		"about": "A bend for the sushi train. R turns it left or right"},
	POPCORN: {"name": "Popcorn cart", "tab": "Home", "slot": "free", "cost": {"plank": 3, "copper": 5, "glass": 4}, "size": Vector3(1.20, 1.96, 0.86), "dry": true,
		"about": "Put sweetcorn in. It pops on sparks, or when you turn the crank"},
	NEON: {"name": "Neon sign", "tab": "Home", "slot": "free", "cost": {"glass": 6, "copper": 3, "circuit": 1}, "size": Vector3(1.62, 2.02, 0.34), "dry": true,
		"about": "Draw it yourself. It goes on at dusk, on a wall or on two feet. Needs sparks"},
	JUKEBOX: {"name": "Jukebox", "tab": "Home", "slot": "free", "cost": {"plank": 5, "copper": 4, "glass": 3, "circuit": 1}, "size": Vector3(1.06, 1.62, 0.72), "dry": true,
		"about": "Five songs. Guests put coins in, and some of them dance. Needs sparks"},
	WASHER: {"name": "Dishwasher", "tab": "Home", "slot": "free", "cost": {"copper": 6, "glass": 2, "stone": 4, "circuit": 1}, "size": Vector3(0.94, 1.10, 0.84), "dry": true,
		"about": "Takes the plates of a whole table at once. Needs sparks"},
	FRIDGE: {"name": "Big fridge", "tab": "Home", "slot": "free", "cost": {"copper": 8, "glass": 6, "stone": 4, "circuit": 1}, "size": Vector3(1.26, 2.10, 0.86), "store": true, "dry": true,
		"about": "Holds three times what an icebox does, and keeps today's fish for a day more. Needs sparks"},
}
const IDEAS := {
	LIVELY: {"name": "Lights and music", "about": "On sparks: a sushi train, popcorn, a neon sign and a jukebox", "price": 3000, "needs": "cafe", "branch": "Big plans", "card": Vector2i(1, 2), "pieces": [STATION, RAIL, CORNER, POPCORN, NEON, JUKEBOX],
		"tip": "They need sparks. One wind turbine close by runs all four"},
	EASY: {"name": "Easy evenings", "about": "On sparks: a dishwasher and a big fridge with a glass door", "price": 1800, "needs": "cafe", "branch": "Big plans", "card": Vector2i(2, 2), "pieces": [WASHER, FRIDGE],
		"tip": "They need sparks. The fridge is an icebox too, for everybody who cooks"},
}

## Sparks a second while it works.
const DRAW := {STATION: 1.5, POPCORN: 2.0, NEON: 0.8, JUKEBOX: 1.2, WASHER: 2.0, FRIDGE: 0.6}
const POWER := {
	STATION: {"draw": 1.5, "external": true, "rank": 2}, POPCORN: {"draw": 2.0, "external": true, "rank": 2},
	NEON: {"draw": 0.8, "external": true, "rank": 2}, JUKEBOX: {"draw": 1.2, "external": true, "rank": 3},
	WASHER: {"draw": 2.0, "external": true, "rank": 2}, FRIDGE: {"draw": 0.6, "external": true, "rank": 1},
}

## What changes hands goes through the kitchen's receipts, in these lanes.
const WAGON := "wagon"
const CORN := "corn"
const LANES := [WAGON, CORN]

const FRIDGE_SLOTS := 72

const BAG := "popcorn"
const ITEMS := {
	BAG: {"name": "Popcorn", "food": 9, "about": "A bag from the cart. Eat it, or give it to a guest who waits"},
}


static func install(list: Dictionary) -> void:
	list.merge(ITEMS)
