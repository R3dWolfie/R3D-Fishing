class_name ReefHome
## The home on the sea floor: what its parts are called, what they cost and how deep they
## may stand. Rooms that touch open up to each other, whatever they are, so parts go
## together in any order. ReefRooms has the rules and the solid parts, ReefShape the
## curves, ReefLooks the pictures and ReefLife what moves in and around it.

const POD := "pod"
const DOME := "big_dome"
const TUNNEL := "glass_tunnel"                   # src/grand/
const WINDOW := "bubble_window"
const DOOR := "sea_door"
const CHUTE := "splash_chute"
const LANTERN := "home_lantern"
const FEEDER := "fish_feeder"
const LIFT := "bell_line"

const GLASS := [POD, DOME, TUNNEL]                       # rooms with the sea behind their walls
const SKINS := [WINDOW, DOOR, CHUTE]             # go into a side with nothing behind it
const CORAL_POT := "coral_pot"
const HEDGE := "kelp_hedge"
const PATH := "shell_path"
const YARD := [CORAL_POT, HEDGE, PATH]
const TAB := "Under water"

const LOWEST := -76                              # the floor of the Well
const PLATED := -5                               # from here down rooms need ship scrap
const LINED := -19                               # and from here warm stones instead
const SHARE := {POD: 1, DOME: 4, TUNNEL: 1}                 # of what a pod needs that deep

const PIECES := {
	"big_dome": {"name": "Big dome", "tab": TAB, "slot": "volume", "cost": {"copper": 10, "glass": 16, "rope": 2}, "about": "A great hall, as wide as three pods. Brings its own way in"},
	"sea_door": {"name": "Sea door", "tab": TAB, "slot": "edge", "cost": {"copper": 2, "rope": 1}, "about": "One more way in. Swim right through it"},
	"splash_chute": {"name": "Splash chute", "tab": TAB, "slot": "edge", "cost": {"copper": 2, "glass": 3, "rope": 1}, "about": "Slides you out into the sea, and draws you back in"},
	"bubble_window": {"name": "Bubble window", "tab": TAB, "slot": "edge", "cost": {"copper": 1, "glass": 3, "fibre": 4}, "seat": 0.46, "about": "A soft seat for two out among the fish"},
	"fish_feeder": {"name": "Fish feeder", "tab": TAB, "slot": "free", "cost": {"plank": 2, "rope": 1, "copper": 1}, "size": Vector3(0.9, 1.7, 0.9), "wet": true, "about": "Put food in and fish come. Traps near it fill faster"},
	"home_lantern": {"name": "Home lantern", "tab": TAB, "slot": "free", "cost": {"glass": 1, "copper": 1, "rope": 1}, "size": Vector3(0.6, 2.6, 0.6), "wet": true, "about": "A light on a line. Put a few on your way home"},
	"bell_line": {"name": "Bell line", "tab": TAB, "slot": "free", "cost": {"copper": 6, "glass": 4, "rope": 6, "gear": 2}, "size": Vector3(1.9, 2.5, 1.9), "wet": true, "about": "A bell of air that rides up to the surface and back"},
	"coral_pot": {"name": "Coral pot", "tab": "Garden", "slot": "free", "cost": {"stone": 2, "sand": 1}, "size": Vector3(0.7, 0.9, 0.7), "wet": true, "about": "Corals settle in it. Stands under water too"},
	"kelp_hedge": {"name": "Kelp hedge", "tab": "Garden", "slot": "free", "cost": {"fibre": 4}, "size": Vector3(2.4, 1.3, 0.6), "wet": true, "about": "Sways with the swell. For the sea floor"},
	"shell_path": {"name": "Shell path", "tab": "Garden", "slot": "free", "cost": {"sand": 2, "stone": 1}, "size": Vector3(1.4, 0.09, 2.4), "flat": true, "wet": true, "about": "Round shells to follow. Lies under water too"},
}
const IDEAS := {
	"sea_seat": {"name": "A seat in the sea", "about": "A bubble window to sit in, and a feeder for the fish", "price": 85, "needs": "pods", "branch": "Under water", "card": Vector2i(1, 1), "pieces": [WINDOW, FEEDER], "tip": "Put a bubble window in the side of a pod and a feeder outside it"},
	"dome": {"name": "The big dome", "about": "A great hall of glass, as wide as three pods", "price": 260, "needs": "pods", "branch": "Under water", "card": Vector2i(1, 0), "pieces": [DOME], "tip": "Place it like a pod, on its own or beside your rooms"},
	"sea_yard": {"name": "A garden outside", "about": "Pretty things for round the house", "price": 40, "needs": "sea_seat", "branch": "Under water", "card": Vector2i(3, 1), "pieces": YARD, "tip": "Stand outside and place them on the sand"},
	"way_home": {"name": "The way home", "about": "Lanterns to follow, and a bell that rides to the surface", "price": 140, "needs": "sea_seat", "branch": "Under water", "card": Vector2i(2, 1), "pieces": [LANTERN, LIFT], "tip": "Put lanterns along your way. Their lights run towards your door"},
}


static func is_room(kind: String) -> bool:
	return kind in GLASS


## How a room at that storey looks: 0 bare, 1 plated, 2 lined with warm stones.
static func tier(level: int) -> int:
	return 2 if level <= LINED else (1 if level <= PLATED else 0)


## Deeper rooms take one thing more: ship scrap, and past 45 m warm stones instead.
static func extra(kind: String, level: int) -> Dictionary:
	if not SHARE.has(kind) or level > PLATED:
		return {}
	var share: int = SHARE[kind]
	if level <= LINED:
		return {"warm_stone": (1 + (LINED - level) / 12) * share}
	return {"scrap": (1 + (PLATED - level) / 4) * share}


## Metres under the sea to the floor of a room at that storey.
static func deep(level: int) -> int:
	return roundi(-Pieces.level_y(level))


## One line for whoever holds the hammer: why not, what the depth adds, or how deep it is.
static func site_words(kind: String, level: int, why: String) -> String:
	if why:
		return why
	var more := extra(kind, level)
	for item: String in more:
		if not Rules.on("free_building"):
			return "This deep it takes %d %s more" % [more[item], Items.name_of(item).to_lower() + ("s" if item == "warm_stone" and more[item] > 1 else "")]
	return "%s, %d m down" % [Pieces.LIST[kind].name, deep(level)] if SHARE.has(kind) else str(Pieces.LIST[kind].name)
