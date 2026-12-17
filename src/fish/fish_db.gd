class_name FishDB
## The fish. `depth` is metres below the surface.
## `glow` fish only take glow bait, which is found by diving. `cave` fish live in caves.

static var LIST := [
	{
		"id": "sprat", "name": "Puddle Sprat", "depth": Vector2(1, 8), "count": 22, "school": true, "glow": false,
		"weight": Vector2(0.1, 0.5), "value": Vector2(4, 9), "speed": 2.6, "strength": 0.25,
		"length": 0.5, "top": Color("5fa8c9"), "belly": Color("e6f5f2"), "fin": Color("3f7fa8"),
	},
	{
		"id": "butterbelly", "name": "Butterbelly", "depth": Vector2(3, 14), "count": 12, "school": false, "glow": false,
		"weight": Vector2(0.6, 2.2), "value": Vector2(9, 18), "speed": 2.0, "strength": 0.5,
		"length": 0.8, "top": Color("f2b632"), "belly": Color("fff0b8"), "fin": Color("ef7f32"), "sway": 0.07, "flap": 0.45,
	},
	{
		"id": "grumpfish", "name": "Grumpfish", "depth": Vector2(10, 24), "count": 11, "school": false, "glow": false,
		"weight": Vector2(2.0, 7.0), "value": Vector2(20, 38), "speed": 2.2, "strength": 0.95,
		"length": 1.0, "top": Color("b5483f"), "belly": Color("e9a284"), "fin": Color("7a2d35"),
	},
	{
		"id": "noodle_eel", "name": "Noodle Eel", "depth": Vector2(18, 36), "count": 10, "school": false, "glow": false,
		"weight": Vector2(3.0, 11.0), "value": Vector2(40, 70), "speed": 2.9, "strength": 1.25,
		"length": 2.2, "top": Color("4f8f5b"), "belly": Color("cfe39a"), "fin": Color("2f6650"), "sway": 0.16,
	},
	{
		"id": "lantern_gob", "name": "Lantern Gob", "depth": Vector2(32, 48), "count": 8, "school": false, "glow": true,
		"weight": Vector2(8.0, 24.0), "value": Vector2(100, 170), "speed": 2.3, "strength": 1.6,
		"length": 1.5, "top": Color("4a3a63"), "belly": Color("7d6796"), "fin": Color("33264a"),
	},
	{
		"id": "moonjaw", "name": "Moonjaw", "depth": Vector2(44, 60), "count": 5, "school": false, "glow": true,
		"weight": Vector2(25.0, 80.0), "value": Vector2(240, 420), "speed": 3.2, "strength": 2.1,
		"length": 2.8, "top": Color("8fa3bd"), "belly": Color("dfe9f5"), "fin": Color("5a6f96"), "flap": 0.3,
	},
	{
		"id": "blind_loach", "name": "Blind Loach", "depth": Vector2(0, 220), "count": 16, "school": false, "glow": false, "cave": true,
		"weight": Vector2(1.0, 6.0), "value": Vector2(55, 120), "speed": 1.9, "strength": 1.1,
		"length": 1.1, "top": Color("e3b7b4"), "belly": Color("f6e3dd"), "fin": Color("d88f95"),
	},
	{
		"id": "pinwheel", "name": "Pinwheel", "depth": Vector2(6, 20), "count": 9, "school": false, "glow": false,
		"weight": Vector2(0.8, 3.5), "value": Vector2(14, 30), "speed": 1.6, "strength": 0.6,
		"length": 0.85, "top": Color("a8404f"), "belly": Color("f6e3c4"), "fin": Color("d8495c"), "sway": 0.04, "spin": 0.22,
	},
	{
		"id": "saucer", "name": "Saucer", "depth": Vector2(3, 16), "count": 11, "school": false, "glow": false,
		"weight": Vector2(0.4, 1.6), "value": Vector2(8, 16), "speed": 3.2, "strength": 0.45,
		"length": 0.7, "top": Color("3f6fd0"), "belly": Color("c9b8f0"), "fin": Color("2f4796"), "sway": 0.14,
	},
	{
		"id": "veinwing", "name": "Veinwing", "depth": Vector2(22, 42), "count": 8, "school": false, "glow": false,
		"weight": Vector2(4.0, 13.0), "value": Vector2(60, 110), "speed": 3.3, "strength": 1.35,
		"length": 1.3, "top": Color("8a3b46"), "belly": Color("b9c3d4"), "fin": Color("6b2a44"), "sway": 0.06, "flap": 0.5,
	},
	{
		"id": "puffling", "name": "Puffling", "depth": Vector2(2, 11), "count": 10, "school": false, "glow": false,
		"weight": Vector2(0.2, 0.9), "value": Vector2(6, 13), "speed": 1.5, "strength": 0.3,
		"length": 0.42, "top": Color("6fcfb0"), "belly": Color("fdf3da"), "fin": Color("f58f6a"), "sway": 0.05,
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
