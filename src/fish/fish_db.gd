class_name FishDB
## The fish. `depth` is metres below the surface.
## `glow` fish only take glow bait, which is found by diving. `cave` fish live in caves.

static var LIST := [
	{
		"id": "sprat", "name": "Puddle Sprat", "depth": Vector2(1, 8), "count": 22, "school": true, "glow": false,
		"stamina": 0.86, "habits": ["rest", "left", "right", "shake", "jump"],
		"weight": Vector2(0.1, 0.5), "value": Vector2(4, 9), "speed": 2.6, "strength": 0.25,
		"length": 0.5, "top": Color("5fa8c9"), "belly": Color("e6f5f2"), "fin": Color("3f7fa8"),
	},
	{
		"id": "butterbelly", "name": "Butterbelly", "depth": Vector2(3, 14), "count": 12, "school": false, "glow": false,
		"stamina": 1.04, "habits": ["rest", "circle", "right", "jump", "jump"],
		"weight": Vector2(0.6, 2.2), "value": Vector2(9, 18), "speed": 2.0, "strength": 0.5,
		"length": 0.8, "top": Color("f2b632"), "belly": Color("fff0b8"), "fin": Color("ef7f32"), "sway": 0.07, "flap": 0.45,
	},
	{
		"id": "grumpfish", "name": "Grumpfish", "depth": Vector2(10, 24), "count": 11, "school": false, "glow": false,
		"stamina": 1.13, "habits": ["dive", "dive", "sulk", "run", "shake", "jump"],
		"weight": Vector2(2.0, 7.0), "value": Vector2(20, 38), "speed": 2.2, "strength": 0.95,
		"length": 1.0, "top": Color("b5483f"), "belly": Color("e9a284"), "fin": Color("7a2d35"),
	},
	{
		"id": "noodle_eel", "name": "Noodle Eel", "depth": Vector2(18, 36), "count": 10, "school": false, "glow": false,
		"stamina": 1.07, "habits": ["left", "dive", "right", "circle", "circle"],
		"weight": Vector2(3.0, 11.0), "value": Vector2(40, 70), "speed": 2.9, "strength": 1.25,
		"length": 2.2, "top": Color("4f8f5b"), "belly": Color("cfe39a"), "fin": Color("2f6650"), "sway": 0.10, "coils": 9.5,
	},
	{
		"id": "lantern_gob", "name": "Lantern Gob", "depth": Vector2(32, 48), "count": 8, "school": false, "glow": true,
		"stamina": 0.98, "habits": ["dive", "sulk", "shake", "right", "run"],
		"weight": Vector2(8.0, 24.0), "value": Vector2(100, 170), "speed": 2.3, "strength": 1.6,
		"length": 1.5, "top": Color("4a3a63"), "belly": Color("7d6796"), "fin": Color("33264a"),
	},
	{
		"id": "moonjaw", "name": "Moonjaw", "depth": Vector2(44, 60), "count": 5, "school": false, "glow": true,
		"stamina": 1.02, "habits": ["run", "left", "right", "jump", "shake", "jump"],
		"weight": Vector2(25.0, 80.0), "value": Vector2(180, 300), "speed": 3.2, "strength": 2.1,
		"length": 2.8, "top": Color("8fa3bd"), "belly": Color("dfe9f5"), "fin": Color("5a6f96"), "flap": 0.3,
	},
	{
		"id": "blind_loach", "name": "Blind Loach", "depth": Vector2(0, 220), "count": 16, "school": false, "glow": false, "cave": true,
		"stamina": 0.93, "habits": ["dive", "sulk", "right", "circle", "sulk"],
		"weight": Vector2(1.0, 6.0), "value": Vector2(55, 120), "speed": 1.9, "strength": 1.1,
		"length": 1.1, "top": Color("e3b7b4"), "belly": Color("f6e3dd"), "fin": Color("d88f95"),
	},
	# These do something. `act` is when they come apart or open: "scare" when startled,
	# hooked or called, "night" in the dark, "always" now and then by themselves.
	{
		"id": "twain", "name": "Twain", "depth": Vector2(4, 18), "count": 10, "school": false, "glow": false, "act": "scare", "twice": true,
		"stamina": 1.05, "habits": ["left", "right", "shake", "shake", "jump"],
		"weight": Vector2(0.6, 2.6), "value": Vector2(12, 24), "speed": 2.6, "strength": 0.6, "shine": Color("ffc98a"),
		"length": 0.85, "top": Color("2c4a5e"), "belly": Color("ffb067"), "fin": Color("3d6b7a"), "sway": 0.07,
	},
	{
		"id": "nightbloom", "name": "Nightbloom", "depth": Vector2(6, 26), "count": 9, "school": false, "glow": false, "act": "night",
		"stamina": 1.00, "habits": ["circle", "circle", "rest", "jump", "left"],
		"weight": Vector2(0.8, 3.2), "value": Vector2(18, 36), "speed": 1.5, "strength": 0.55, "shine": Color("ff9fd0"),
		"length": 1.0, "top": Color("3c4a3a"), "belly": Color("ffe08a"), "fin": Color("ff7fc0"), "sway": 0.05,
	},
	{
		"id": "prismit", "name": "Prismit", "depth": Vector2(22, 44), "count": 8, "school": false, "glow": false, "act": "scare",
		"stamina": 0.91, "habits": ["run", "jump", "jump", "right", "shake"],
		"weight": Vector2(4.0, 14.0), "value": Vector2(60, 110), "speed": 3.0, "strength": 1.3, "shine": Color("b9a0ff"),
		"length": 1.25, "top": Color("7b5bd6"), "belly": Color("f4d8ff"), "fin": Color("4fd0d8"), "sway": 0.05,
	},
	{
		"id": "beadle", "name": "Beadle", "depth": Vector2(12, 32), "count": 9, "school": false, "glow": false, "act": "scare",
		"stamina": 1.15, "habits": ["dive", "sulk", "circle", "left", "right"],
		"weight": Vector2(1.0, 4.5), "value": Vector2(26, 52), "speed": 2.4, "strength": 0.8, "shine": Color("a8ffb0"),
		"length": 1.3, "top": Color("24525a"), "belly": Color("c9ff8a"), "fin": Color("5fe0c0"), "sway": 0.12,
	},
	{
		"id": "lampion", "name": "Lampion", "depth": Vector2(2, 12), "count": 11, "school": false, "glow": false, "act": "scare",
		"stamina": 0.89, "habits": ["rest", "rest", "shake", "jump", "left"],
		"weight": Vector2(0.2, 0.9), "value": Vector2(6, 13), "speed": 1.3, "strength": 0.3, "shine": Color("ffd08a"),
		"length": 0.6, "top": Color("7a3b4a"), "belly": Color("ffd98a"), "fin": Color("ff8a5c"), "sway": 0.02,
	},
	{
		"id": "echo", "name": "Echo", "depth": Vector2(70, 135), "count": 7, "school": false, "glow": true, "act": "always",
		"stamina": 0.95, "habits": ["run", "dive", "circle", "shake", "jump", "jump"],
		"weight": Vector2(18.0, 60.0), "value": Vector2(300, 520), "speed": 3.4, "strength": 2.3, "shine": Color("9fe0ff"),
		"length": 2.6, "top": Color("0c1830"), "belly": Color("bff2ff"), "fin": Color("6a7dff"), "sway": 0.08,
	},
]


## Saves hold fish by number, and mods can change the numbers. So they also hold
## this list, and `renumber` puts things right when it has changed.
static func ids() -> Array:
	return LIST.map(func(f: Dictionary) -> String: return f.id)


static func renumber(was: Array, n: int) -> int:
	return ids().find(was[n]) if n >= 0 and n < was.size() else n


static func get_species(i: int) -> Dictionary:
	return LIST[i]


static func value_of(i: int, weight: float) -> int:
	var s: Dictionary = LIST[i]
	return roundi(remap(weight, s.weight.x, s.weight.y, s.value.x, s.value.y) * Rules.much("prices"))


static func scale_of(i: int, weight: float) -> float:
	var s: Dictionary = LIST[i]
	return remap(weight, s.weight.x, s.weight.y, 0.8, 1.25)
