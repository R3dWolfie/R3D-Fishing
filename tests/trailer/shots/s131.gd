extends "res://tests/trailer/shot.gd"
## Not for the film: the wool from all sides, with and without a hat, and curls on others.


func _init() -> void:
	still = 1.0
	part = 0.40
	runs_up = 10
	path = [[0.0, Vector3(0, 41.1, 5.6), Vector3(0, 40.72, 0), 38.0]]


func build() -> void:
	for i in 14:
		var look_ := Wardrobe.of_animal("sheep" if i < 10 else ["cat", "human", "fox", "otter"][i - 10])
		if i >= 7 and i < 10:
			look_.wear = {"hat": [["straw_hat", "beanie", "cap"][i - 7], i]}
		if i >= 10:
			look_["hair"] = "curls"
		var c := Critter.new()
		c.look = Wardrobe.tidy(look_)
		c.add_to_group("trailer")
		world.add_child(c)
		c.position = Vector3(-3.0 + (i % 7) * 1.0, 41.0 if i < 7 else 39.5, 0.0)
		c.rotation.y = PI + (TAU * i / 7.0 if i < 7 else 1.1)
