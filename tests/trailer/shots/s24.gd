extends "res://tests/trailer/shot.gd"
## Not for the film: everybody's glad face, with hats and glasses, to look at closely.

const ANIMALS := ["otter", "cat", "dog", "fox", "wolf", "coyote", "sheep", "rabbit", "lion", "cheetah", "rhino", "dragon", "human"]
var row := 0
var crew: Array[Critter] = []


func _init() -> void:
	still = 1.0
	part = 0.36
	path = [[0.0, Vector3(0, 41.05, 5.9), Vector3(0, 40.78, 0), 36.0]]


func build() -> void:
	var hats := Wardrobe.CLOTHES.keys().filter(func(c: String) -> bool: return Wardrobe.CLOTHES[c].slot == "hat")
	var faces := Wardrobe.CLOTHES.keys().filter(func(c: String) -> bool: return Wardrobe.CLOTHES[c].slot == "face")
	for i in 14:
		var look := Wardrobe.of_animal(ANIMALS[i % ANIMALS.size()])
		if row >= 1:
			look.wear = {"face": [faces[(i + row * 3) % faces.size()], (i * 5 + row) % 12]}
		if row >= 2:
			look.wear["hat"] = [hats[(i + row * 14) % hats.size()], (i * 3) % 14]
			look["mouth"] = ["cat", "smile", "open", "tongue", "fang", "teeth", "oh", "flat", "grin"][i % 9]
			look["eye_style"] = ["button", "sparkly", "big", "dots", "lashes", "sleepy", "happy", "wink", "slit", "grumpy", "worried", "stars", "hearts", "googly"][i % 14]
		if i == 13:
			look = Wardrobe.of_animal("cat")
			look.fur = 6                    # a black one
		var c := Critter.new()
		c.look = Wardrobe.tidy(look)
		world.add_child(c)
		c.position = Vector3(-3.0 + (i % 7) * 1.0, 41.0 if i < 7 else 39.45, 0.0)
		c.rotation.y = PI + 0.12 * (3 - i % 7)
		crew.append(c)


func play(_t: float, _delta: float) -> void:
	for i in crew.size():
		CritterMoods.of(crew[i]).be_glad(0.2)
