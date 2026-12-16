class_name SeaMap
## Names and places on the one fixed map. Heights are baked by tools/make_map.py.

const HOME := Vector2(0, 0)
const LIGHT_ISLE := Vector2(-285, -35)
const EDGE := 470.0              # past this, a current pushes back

## x, z, half-width, half-depth. First match wins.
const ZONES := [
	["The Well", 10, -395, 80, 68],
	["Smoker Field", 245, -285, 120, 100],
	["Ferry Flats", -165, -250, 115, 85],
	["Lurker's Trench", 0, -105, 92, 40],
	["Lighthouse Isle", -285, -35, 85, 85],
	["Home Island", 0, 0, 58, 58],
	["Coral Steps", 215, -15, 120, 160],
	["Kelp Shelf", 10, 165, 210, 135],
]

## The four pieces of the lighthouse lens, each deeper than the last.
const LENS := [
	{"at": Vector2(238, 30), "hint": "Where the coral goes down in steps"},
	{"at": Vector2(-150, -262), "hint": "In the belly of the ferry"},
	{"at": Vector2(262, -300), "hint": "Between the smoking chimneys"},
	{"at": Vector2(10, -395), "hint": "At the bottom of the Well"},
]


static func zone_at(x: float, z: float) -> String:
	for z_: Array in ZONES:
		if Vector2((x - z_[1]) / z_[3], (z - z_[2]) / z_[4]).length() < 1.0:
			return z_[0]
	return "Open sea"


static func zone_rect(zone: String) -> Array:
	for z_: Array in ZONES:
		if z_[0] == zone:
			return z_
	return []
