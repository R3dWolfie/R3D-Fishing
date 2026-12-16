class_name FishDB
## The fish. `depth` is metres below the surface.
## `glow` fish only take glow bait, which is found by diving. `cave` fish live in caves.

const LIST := [
	{
		"name": "Puddle Sprat", "depth": Vector2(1, 8), "count": 22, "school": true, "glow": false,
		"weight": Vector2(0.1, 0.5), "value": Vector2(4, 9), "speed": 2.6, "strength": 0.25,
		"length": 0.5, "top": Color("5fa8c9"), "belly": Color("e6f5f2"), "fin": Color("3f7fa8"),
	},
	{
		"name": "Butterbelly", "depth": Vector2(3, 14), "count": 12, "school": false, "glow": false,
		"weight": Vector2(0.6, 2.2), "value": Vector2(9, 18), "speed": 2.0, "strength": 0.5,
		"length": 0.8, "top": Color("f2b632"), "belly": Color("fff0b8"), "fin": Color("ef7f32"),
	},
	{
		"name": "Grumpfish", "depth": Vector2(10, 24), "count": 11, "school": false, "glow": false,
		"weight": Vector2(2.0, 7.0), "value": Vector2(20, 38), "speed": 2.2, "strength": 0.95,
		"length": 1.0, "top": Color("b5483f"), "belly": Color("e9a284"), "fin": Color("7a2d35"),
	},
	{
		"name": "Noodle Eel", "depth": Vector2(18, 36), "count": 10, "school": false, "glow": false,
		"weight": Vector2(3.0, 11.0), "value": Vector2(40, 70), "speed": 2.9, "strength": 1.25,
		"length": 2.2, "top": Color("4f8f5b"), "belly": Color("cfe39a"), "fin": Color("2f6650"),
	},
	{
		"name": "Lantern Gob", "depth": Vector2(32, 48), "count": 8, "school": false, "glow": true,
		"weight": Vector2(8.0, 24.0), "value": Vector2(100, 170), "speed": 2.3, "strength": 1.6,
		"length": 1.5, "top": Color("4a3a63"), "belly": Color("7d6796"), "fin": Color("33264a"),
	},
	{
		"name": "Moonjaw", "depth": Vector2(44, 60), "count": 5, "school": false, "glow": true,
		"weight": Vector2(25.0, 80.0), "value": Vector2(240, 420), "speed": 3.2, "strength": 2.1,
		"length": 2.8, "top": Color("8fa3bd"), "belly": Color("dfe9f5"), "fin": Color("5a6f96"),
	},
	{
		"name": "Blind Loach", "depth": Vector2(0, 220), "count": 16, "school": false, "glow": false, "cave": true,
		"weight": Vector2(1.0, 6.0), "value": Vector2(55, 120), "speed": 1.9, "strength": 1.1,
		"length": 1.1, "top": Color("e3b7b4"), "belly": Color("f6e3dd"), "fin": Color("d88f95"),
	},
]


static func get_species(i: int) -> Dictionary:
	return LIST[i]


static func value_of(i: int, weight: float) -> int:
	var s: Dictionary = LIST[i]
	return roundi(remap(weight, s.weight.x, s.weight.y, s.value.x, s.value.y) * Rules.much("prices"))


static func scale_of(i: int, weight: float) -> float:
	var s: Dictionary = LIST[i]
	return remap(weight, s.weight.x, s.weight.y, 0.8, 1.25)
