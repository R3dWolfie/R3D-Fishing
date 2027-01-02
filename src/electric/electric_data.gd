class_name ElectricData
extends RefCounted
## The electric kitchen: a stove, a fryer, a coffee machine and a waffle iron, and a bar to have coffee
## at. All the machines run on sparks alone. Without sparks they are cold and whatever is in them waits.
## Heat is counted like the clay stove's, in seconds, so a pause never spoils anything.

const STOVE := "electric_stove"
const FRYER := "fryer"
const COFFEE := "coffee_machine"
const IRON := "waffle_iron"
const KINDS := [STOVE, FRYER, COFFEE, IRON]
## Everything but the stove shares the oven's and the mixing bowl's code paths, like the spark mill.
const SMALL := [COFFEE, IRON]
const BAKES := [FRYER, COFFEE, IRON]
const IDEA := "electric_kitchen"
const BAR := "coffee_bar"          # a counter for the coffee machine, with stools in front: coffee_bar.gd
const FOAM_JUG := "foam_jug"       # hand it to a neighbour and they make the coffee: barista.gd

const PIECES := {
	STOVE: {"name": "Electric stove", "tab": "Home", "slot": "free", "cost": {"copper": 8, "glass": 4, "stone": 6, "circuit": 2}, "size": Vector3(1.86, 1.42, 1.24), "dry": true,
		"about": "Two hot plates and an oven. Needs sparks, no wood, and cooks 1.4× as fast"},
	FRYER: {"name": "Fryer", "tab": "Home", "slot": "free", "cost": {"copper": 7, "glass": 2, "circuit": 1}, "size": Vector3(0.94, 1.30, 0.94), "dry": true,
		"about": "Fries, fish and chips, crispy shrimps and tempura. Needs sparks"},
	COFFEE: {"name": "Coffee machine", "tab": "Home", "slot": "free", "cost": {"copper": 6, "glass": 4, "circuit": 1}, "size": Vector3(0.58, 0.66, 0.40), "small": true, "dry": true,
		"about": "Put it on a table or counter. Needs sparks and coffee beans"},
	IRON: {"name": "Waffle iron", "tab": "Home", "slot": "free", "cost": {"copper": 7, "circuit": 1}, "size": Vector3(0.70, 0.40, 0.40), "small": true, "dry": true,
		"about": "Put it on a table or counter. Needs sparks, flour and an egg"},
	BAR: {"name": "Coffee bar", "tab": "Home", "slot": "free", "cost": {"plank": 10, "copper": 3, "glass": 1}, "size": Vector3(2.60, 0.887, 0.86), "dry": true,
		"about": "A coffee machine goes on it and stools in front. Guests come just for a coffee"},
}
const IDEAS := {
	IDEA: {"name": "Electric kitchen", "about": "On sparks: a fast stove, a fryer, waffles and a coffee bar", "price": 2500, "needs": "cafe", "branch": "Big plans", "card": Vector2i(0, 2), "pieces": KINDS + [BAR], "recipes": [FOAM_JUG],
		"tip": "The machines need sparks. A wind turbine close by runs the stove and one or two others"},
}

## Sparks a second while it works, and nothing while it doesn't.
const DRAW := {STOVE: 4.0, FRYER: 3.0, COFFEE: 2.0, IRON: 2.0}
const POWER := {
	STOVE: {"draw": 4.0, "external": true}, FRYER: {"draw": 3.0, "external": true},
	COFFEE: {"draw": 2.0, "external": true}, IRON: {"draw": 2.0, "external": true},
}
## How fast heat gathers, against a fire of wood.
const RATE := {STOVE: 1.4, FRYER: 1.0, COFFEE: 1.0, IRON: 1.0}

# ------------------------------------------------------------------ where to aim, in the piece's own space

const KNOBS := Vector3(0, 0.80, 0.60)
const DOOR := Vector3(0, 0.42, 0.58)
const LANES := {
	STOVE: {"fire": KNOBS, "bake": DOOR, "card": KitchenRules.CARD, "pan": KitchenRules.PAN, "pot": KitchenRules.POT},
	FRYER: {"fry": Vector3(0, 0.98, 0.05)},
	COFFEE: {"cup": Vector3(0, 0.26, 0.05)},
	IRON: {"iron": Vector3(-0.02, 0.18, 0)},
}

# ------------------------------------------------------------------ the fryer

const BASKET := 2                  # things in it
const FRY_RAW := 2.5
const FRY_GOLD := 7.0
const FRY_DARK := 13.0
const FRY_STOP := 24.0             # as dark as it gets
## What makes tempura, any one or two of them.
const GREENS := ["carrot", "pumpkin", "kale", "sweetcorn", "pea", "tomato", "radish", "glowcap"]

# ------------------------------------------------------------------ the waffle iron

const STEAM := 5.0                 # seconds each side steams
const SIDE_DARK := 12.0
const WAFFLE_SET := 1.5            # before that it's still batter
const JUG := 4                     # waffles' worth of batter
const POURS := 2                   # out of one flour and one egg
const TOPS := {"cherry": "cherry", "apple": "apple", "lemon": "lemon", "honey": "honey", "coconut": "coconut cream", "chocolate": "chocolate"}
const TOP_MOST := 2

# ------------------------------------------------------------------ coffee

const BEANS := "coffee_beans"
const CROP := "coffee"
const HOPPER := 12
const MILK := "coconut"
const MILK_EACH := 3               # cups of foam out of one coconut
const MILK_MOST := 6
const POUR := 3.4                  # seconds for a full cup
const FULL := 0.86
const HALF := 0.55
const OVER := 1.07                 # from here it runs into the saucer
const BRIM := 1.12
const ICE_NEAR := 9.0
const ICE_FROM := ["cafe_icebox", "big_fridge", "cafe_pass", "scoop_bar"]

const CROP_SPEC := {"name": "Coffee", "days": 0.58, "gives": {BEANS: 6}}
const SEED_PRICE := 16
const ITEMS := {
	BEANS: {"name": "Coffee beans", "crop": CROP, "shop": "For the coffee machine, likes damp soil", "about": "For the coffee machine. Plant some to grow more"},
	FOAM_JUG: {"name": "Foam jug", "hold": true, "about": "Hold it out to a neighbour and they make the coffee in your restaurant"},
}
## Appended after every other recipe, so older recipe numbers keep their meaning.
const RECIPES := [{"at": "workbench", "gives": FOAM_JUG, "cost": {"copper": 2}}]
