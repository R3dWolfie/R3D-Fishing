class_name DiveGear
## Equipment, recipes and the few preferences that travel with a pack.

const FIELDS := ["dive_gear"]
const MASK := 1
const SNORKEL := 2
const HEAD_LAMP := 4
const SUIT := 8
const BELT := 16
const WATCH := 32
const LINE := 64
const FILLED := 128
const MOTOR := 256
const RING_SHIFT := 9
const RING_BITS := 7 << RING_SHIFT
const ROLL_LEFT := 1 << 12
const ROLL_RIGHT := 1 << 13
const ON_BEAT := 1 << 14
const LIT := 1 << 15
const REST := 1 << 16
const NEEDS_AIR := 1 << 17
const GRIP := 1 << 18
const ALL := (1 << 19) - 1
const WEAR_BITS := LINE * 2 - 1
const WORN := {"dive_mask": MASK, "snorkel": SNORKEL, "head_lamp": HEAD_LAMP, "glow_suit": SUIT,
	"weight_belt": BELT, "dive_watch": WATCH, "home_line": LINE}
const SHAPES := ["Duck", "Frog", "Seal", "Swan"]
const SPRING := 38.0
const BOTTLE_AIR := 22.0
const BELL_AIR := 80.0
const TOOLS := {
	"dive_mask": {"name": "Dive mask", "worn": true, "about": "Round goggles for clearer water and glinting finds"},
	"snorkel": {"name": "Snorkel", "worn": true, "about": "Breathe just under the surface"},
	"sea_scooter": {"name": "Sea scooter", "about": "A wind-up seahorse that pulls you through the water"},
	"weight_belt": {"name": "Weight belt", "worn": true, "about": "Fill with water to walk and jump on the sea floor"},
	"head_lamp": {"name": "Head lamp", "worn": true, "about": "Warm light with both paws free"},
	"glow_suit": {"name": "Glow suit", "worn": true, "about": "Soft stripes in your own colour"},
	"swim_ring": {"name": "Swim ring", "worn": true, "about": "Float and fish, with room for a friend to hold on"},
	"home_line": {"name": "Home line", "worn": true, "about": "Clip to a boat, pier or pod and follow it back"},
	"dive_watch": {"name": "Dive watch", "worn": true, "about": "Look at your left paw for depth, air and the way home"},
}
# This order is part of the held-tool packet.
const HOTBAR := ["dive_mask", "snorkel", "sea_scooter", "weight_belt", "head_lamp", "glow_suit",
	"swim_ring", "home_line", "dive_watch"]
const ITEMS := {"air_bottle": {"name": "Air bottle", "hold": true, "about": "One breath for you or a friend"}}
const PIECES := {
	"air_bell": {"name": "Air bell", "tab": "Home", "slot": "free", "cost": {"glass": 5, "copper": 3, "plank": 3, "rope": 2}, "size": Vector3(2.62, 2.24, 2.38), "wet": true, "about": "Air and a bench for two, at any depth"},
	"scooter_stand": {"name": "Scooter stand", "tab": "Power", "slot": "free", "cost": {"plank": 3, "copper": 2, "gear": 1}, "size": Vector3(1.09, 1.02, 0.76), "dry": true, "about": "Hold Use with a scooter to wind its spring"},
}
const RECIPES := [
	{"at": "workbench", "gives": "dive_mask", "cost": {"glass": 2, "fibre": 3, "copper": 1}},
	{"at": "workbench", "gives": "snorkel", "cost": {"wood": 1, "fibre": 2, "copper": 1}},
	{"at": "workbench", "gives": "weight_belt", "cost": {"rope": 2, "copper": 2, "glass": 1}},
	{"at": "workbench", "gives": "home_line", "cost": {"rope": 3, "copper": 1, "crystal": 1}},
	{"at": "printer", "gives": "dive_watch", "cost": {"filament": 2, "glass": 1, "copper": 1}, "seconds": 15.0},
	{"at": "workbench", "gives": "head_lamp", "cost": {"glass": 1, "copper": 2, "crystal": 1}},
	{"at": "sewing", "gives": "glow_suit", "cost": {"fibre": 7, "rope": 1, "crystal": 1}, "seconds": 14.0},
	{"at": "workbench", "gives": "sea_scooter", "cost": {"plank": 6, "copper": 3, "gear": 3, "glass": 1}},
	{"at": "workbench", "gives": "air_bottle", "cost": {"glass": 1, "copper": 1}},
	{"at": "workbench", "gives": "swim_ring", "cost": {"fibre": 5, "rope": 1}},
]
const IDEAS := {
	"goggles_snorkel": {"name": "Goggles and snorkel", "about": "See clearly under water and breathe at the top", "price": 35, "branch": "Gear", "card": Vector2i(0, 1), "recipes": ["dive_mask", "snorkel"]},
	"deep_walking": {"name": "Deep walking", "about": "Sink and walk the sea floor, and find your way back", "price": 95, "branch": "Gear", "card": Vector2i(1, 1), "recipes": ["weight_belt", "home_line", "dive_watch"]},
	"little_lights": {"name": "Little lights", "about": "A lamp on your head and a suit that glows", "price": 70, "branch": "Gear", "card": Vector2i(2, 1), "recipes": ["head_lamp", "glow_suit"]},
	"sea_scooter": {"name": "Sea scooter", "about": "A wind-up seahorse pulls you where you look", "price": 240, "branch": "Gear", "card": Vector2i(3, 0), "needs": "flippers", "recipes": ["sea_scooter"], "pieces": ["scooter_stand"]},
	"air_on_way": {"name": "Air on the way", "about": "Bottles of air to share and a bell to rest in", "price": 130, "branch": "Gear", "card": Vector2i(3, 1), "recipes": ["air_bottle"], "pieces": ["air_bell"]},
}


static func tidy(data: Variant) -> Dictionary:
	var clean := {"off": 0, "ring": 0, "spring": SPRING, "bottle_held": false}
	if data is Dictionary:
		clean.off = int(number(data.get("off"), WEAR_BITS, 0.0))
		clean.ring = int(number(data.get("ring"), SHAPES.size() - 1, 0.0))
		clean.spring = number(data.get("spring"), SPRING, SPRING)
		clean.bottle_held = data.get("bottle_held") == true
	return clean


static func number(value: Variant, high: float, fallback: float) -> float:
	return clampf(float(value), 0.0, high) if (value is int or value is float) and is_finite(float(value)) else fallback
