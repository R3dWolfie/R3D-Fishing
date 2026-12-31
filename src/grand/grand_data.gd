class_name GrandData
extends RefCounted
## The big things for the home that a busy restaurant can pay: a glass tunnel under the sea, furniture for
## a hall, and a lighthouse of your own. Names, prices and sizes; how they look is in the files beside this.

const TUNNEL := ReefHome.TUNNEL
const SOFA := "corner_sofa"
const CHANDELIER := "chandelier"
const PIANO := "grand_piano"
const CLOCK := "tower_clock"
const RUG := "round_rug"
const TOWER := "own_lighthouse"
const FREE := [SOFA, CHANDELIER, PIANO, CLOCK, RUG, TOWER]

const PIECES := {
	TUNNEL: {"name": "Aquarium tunnel", "tab": ReefHome.TAB, "slot": "volume", "cost": {"glass": 5, "copper": 2, "sand": 2}, "about": "Three metres of glass hallway. Put more in a row, or lead it from one room to the next"},
	SOFA: {"name": "Corner sofa", "tab": "Home", "slot": "free", "cost": {"plank": 12, "fibre": 26}, "size": Vector3(3.5, 1.16, 3.5), "seat": 0.51, "dry": true, "about": "Room for four"},
	CHANDELIER: {"name": "Chandelier", "tab": "Home", "slot": "free", "cost": {"glass": 8, "copper": 5, "crystal": 1, "rope": 2}, "size": Vector3(1.4, 0.78, 1.4), "dry": true, "about": "Hangs from a ceiling or in a dome and lights the whole room"},
	PIANO: {"name": "Grand piano", "tab": "Home", "slot": "free", "cost": {"plank": 16, "copper": 6, "rope": 4}, "size": Vector3(1.7, 1.75, 2.6), "seat": 0.5, "dry": true, "about": "Sit down and play. Friends with an instrument join in"},
	CLOCK: {"name": "Grandfather clock", "tab": "Home", "slot": "free", "cost": {"plank": 9, "glass": 2, "gear": 3, "copper": 3}, "size": Vector3(0.95, 2.36, 0.62), "dry": true, "about": "Shows the time and strikes four times a day"},
	RUG: {"name": "Big round rug", "tab": "Home", "slot": "free", "cost": {"fibre": 24}, "size": Vector3(2.8, 0.05, 2.8), "flat": true, "dry": true, "about": "Soft, and big enough for a sofa and a table"},
	TOWER: {"name": "Lighthouse", "tab": "Structure", "slot": "free", "cost": {"stone": 120, "plank": 60, "glass": 16, "copper": 14, "crystal": 2}, "size": Vector3(4.6, 13.0, 4.6), "dry": true,
		"about": "Stairs up to a balcony, and a light you see from far out. Evening guests find you sooner"},
}
const IDEAS := {
	"glass_tunnel": {"name": "Aquarium tunnel", "about": "A round hallway of glass, with the fish over your head", "price": 2500, "needs": "pods", "branch": "Big plans", "card": Vector2i(0, 1), "pieces": [TUNNEL],
		"tip": "Place it like a pod. It joins pods, domes and more tunnel by itself"},
	"grand_things": {"name": "Grand furniture", "about": "A piano you can play, a chandelier and a sofa for four", "price": 2200, "branch": "Big plans", "card": Vector2i(1, 1), "pieces": [PIANO, SOFA, CHANDELIER, CLOCK, RUG],
		"tip": "Sit down at the piano, and the line at the bottom says how to play"},
	"lighthouse": {"name": "Lighthouse", "about": "Your own tower with a light, seen from far out at sea", "price": 9000, "branch": "Big plans", "card": Vector2i(2, 1), "pieces": [TOWER],
		"tip": "It needs level ground or a wide deck. Walk in and up the stairs"},
}
## What nobody has two of.
const ALONE := [TOWER]


static func ours(kind: String) -> bool:
	return kind in FREE
