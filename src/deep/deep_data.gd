class_name DeepData
## What the deep half of the map holds: warm stones between the smokers, wish pearls at
## the bottom of the Well, and what they make. The stones line the Walnut's shell, which
## is what takes it down to the Well.

const STONE := "warm_stone"
const PEARL := "wish_pearl"
const KETTLE := "warm_kettle"
const LAMP := "wish_lamp"
const LURE := "pearl_drop"

const ITEMS := {
	"warm_stone": {"name": "Warm stone", "about": "Still warm from the smokers, and it stays that way"},
	"wish_pearl": {"name": "Wish pearl", "about": "Somebody's wish. It sank to the bottom of the Well and grew a shine"},
}
## Grown back like ore. In Harvest.KINDS.
const STONES := {"name": "Warm stones", "tool": "pick", "hp": 4, "gives": {"warm_stone": 2}, "again": 780.0, "reach": 3.3, "tall": 0.35, "range": 90.0}
const SHELL := {"name": "Wish shell", "tool": "", "hp": 1, "gives": {"wish_pearl": 1}, "again": 900.0, "reach": 3.2, "tall": 0.4, "range": 90.0}

const PIECES := {
	"warm_kettle": {"name": "Warm kettle", "tab": "Power", "slot": "free", "cost": {"warm_stone": 4, "copper": 6, "gear": 2}, "size": Vector3(1.0, 1.25, 1.0), "dry": true, "about": "Boils on warm stones day and night: steady sparks, and a fire that needs no wood. The stones lie by the smokers"},
	"wish_lamp": {"name": "Wish lamp", "tab": "Home", "slot": "free", "cost": {"wish_pearl": 1, "glass": 2, "copper": 1}, "size": Vector3(0.46, 0.66, 0.46), "small": true, "about": "A wish in a jar. Little lights drift round it. The pearl comes from the Well"},
}
const KETTLE_POWER := {"make": 5.0, "port": 1.02}

## The Walnut's third shell, after "shell". In Shipyard.UPGRADES.
const HEARTH := {"name": "Hearth lining", "detail": "Dive to 200 m", "cost": {"warm_stone": 8, "copper": 8, "glass": 4, "gear": 2}}
const SAFE := [60.0, 120.0, 200.0]          # bare, thicker shell, hearth lining

## A lure for the fish that otherwise only take glow bait. Last in Baits.LIST.
const PEARL_LURE := ["Pearl drop", "Glow fish take it, no glow bait needed", "workbench", {"wish_pearl": 2, "copper": 1, "rope": 1}, Color("f3e6ff"), ["lantern_gob", "moonjaw", "echo", "wishpenny"], Vector2(30, 135), "any", "pearl"]

## Two fish that stay in their own zone.
const FISH := [
	{
		"id": "kettlefin", "name": "Kettlefin", "depth": Vector2(76, 102), "count": 0, "zone": "Smoker Field", "lives": 8, "body": -1,
		"school": false, "glow": false, "act": "scare", "stamina": 1.1, "habits": ["rest", "circle", "sulk", "run", "shake", "jump"],
		"weight": Vector2(5.0, 18.0), "value": Vector2(170, 290), "speed": 1.7, "strength": 1.7, "shine": Color("ffcf9a"),
		"length": 1.2, "top": Color("d9764a"), "belly": Color("ffe3b4"), "fin": Color("8d4a48"), "sway": 0.05,
	},
	{
		"id": "wishpenny", "name": "Wishpenny", "depth": Vector2(92, 122), "count": 0, "zone": "The Well", "lives": 7, "body": -1,
		"school": false, "glow": true, "act": "always", "stamina": 0.96, "habits": ["circle", "left", "right", "jump", "circle", "run"],
		"weight": Vector2(7.0, 26.0), "value": Vector2(360, 610), "speed": 2.0, "strength": 1.95, "shine": Color("ffe9a0"),
		"length": 1.35, "top": Color("e6b84a"), "belly": Color("fff3c8"), "fin": Color("b98ee0"), "sway": 0.03,
	},
]


static func install(list: Dictionary) -> void:
	list.merge(ITEMS)


## With the islanders' fish and the festival's, after them so older numbers stay.
static func install_fish() -> void:
	if FishDB.ids().has(FISH[0].id):
		return
	for f: Dictionary in FISH:
		FishDB.LIST.append(f.duplicate(true))


## How deep a ship is safe with what's fitted.
static func safe_depth(ship: Ship) -> float:
	var safe: Array = ship.spec.get("safe", SAFE)
	return safe[2] if ship.hearth else (safe[1] if ship.shell else safe[0])


## Extra things to gather, after everything from the baked map so saved numbers keep
## their meaning. Same shape as places.json: kind, x, z, turn, size.
static func nodes(terrain: Terrain, chimneys: Array[Transform3D], rocks: Array[Transform3D]) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var out: Array = []
	var taken := PackedVector2Array([SeaMap.LENS[2].at, SeaMap.LENS[3].at])
	# Stones roll off the chimneys and lie at their feet.
	for i in chimneys.size():
		if out.size() >= 30:
			break
		var foot := chimneys[(i * 7) % chimneys.size()]
		var size := foot.basis.x.length()
		for attempt in 8:
			var a := rng.randf() * TAU
			var r := size * 1.25 + rng.randf_range(0.9, 1.7)
			var at := Vector2(foot.origin.x + cos(a) * r, foot.origin.z + sin(a) * r)
			if terrain.slope(at.x, at.y) > 0.8 or terrain.is_cut(at.x, at.y) or _near(taken, at, 5.0):
				continue
			if chimneys.any(func(c: Transform3D) -> bool: return Vector2(c.origin.x, c.origin.z).distance_to(at) < c.basis.x.length() * 1.2 + 0.7) or in_rock(rocks, at, 0.5):
				continue
			taken.append(at)
			out.append([STONE, at.x, at.y, rng.randf() * TAU, rng.randf_range(0.9, 1.25)])
			break
	# Shells sit in a loose ring on the floor of the Well.
	var middle: Vector2 = SeaMap.LENS[3].at
	for i in 9:
		for attempt in 12:
			var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / 9.0
			var at := middle + Vector2(cos(a), sin(a)) * rng.randf_range(12.0, 25.0)
			if terrain.slope(at.x, at.y) > 0.5 or _near(taken, at, 6.0) or in_rock(rocks, at, 0.7):
				continue
			taken.append(at)
			out.append([PEARL_NODE, at.x, at.y, atan2(at.x - middle.x, at.y - middle.y) + rng.randf_range(-0.7, 0.7), rng.randf_range(1.0, 1.3)])
			break
	return out


const PEARL_NODE := "wish_shell"
## A shell opens for a while, then thinks it over. Everybody's clock says the same.
const SHELL_PERIOD := 22.0
const SHELL_OPEN := 9.0


## How far open the shell at that place is, 0 to 1.
static func shell_open(at: Vector3, now := Clock.now) -> float:
	var t := fposmod(now + (at.x * 1.7 + at.z * 2.3), SHELL_PERIOD)
	return smoothstep(0.0, 1.6, t) * (1.0 - smoothstep(SHELL_OPEN, SHELL_OPEN + 1.6, t))


## Under one of the loose rocks that are only there to look at?
static func in_rock(rocks: Array[Transform3D], at: Vector2, room: float) -> bool:
	for r: Transform3D in rocks:
		if Vector2(r.origin.x, r.origin.z).distance_to(at) < r.basis.x.length() * 1.1 + room:
			return true
	return false


static func _near(list: PackedVector2Array, at: Vector2, r: float) -> bool:
	for p in list:
		if p.distance_to(at) < r:
			return true
	return false
