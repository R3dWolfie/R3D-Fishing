extends Node3D
## What a body costs a frame, in thousandths of a millisecond: standing, walking, far away, hidden.
##   godot --headless --path . res://tests/alive_speed.tscn -- --save=x.json

const LOOKS := ["fox", "rabbit", "human", "sheep", "dragon", "otter", "cat", "dog"]


func _ready() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 2, 8)
	var all: Array[Critter] = []
	for i in 52:
		var c := Critter.new()
		c.look = Wardrobe.of_animal(LOOKS[i % LOOKS.size()])
		c.look.wear = {"neck": ["scarf", i % 9], "hat": ["straw_hat", i % 7]} if i % 2 else {"back": ["cape", i % 9]}
		c.position = Vector3((i % 13 - 6) * 1.1, 0, -floorf(i / 13.0) * 1.2)
		if "steered" in c:
			c.steered = i % 2 == 0
		add_child(c)
		c.set_process(false)
		all.append(c)
	await get_tree().process_frame
	for how: String in ["standing", "walking", "far", "hidden", "eight right in front, standing", "eight right in front, walking"]:
		cam.position = Vector3(0, 2, 8 if how != "far" else 60)
		var few := how.begins_with("eight")
		if few:
			while all.size() > 8:
				all.pop_back().free()
			cam.position.z = 4
			for i in 8:
				all[i].position = Vector3(i * 0.6 - 2.1, 0, -float(i % 2))
		for c in all:
			c.visible = how != "hidden"
			c.pace = 3.4 if how.ends_with("walking") else 0.0
		var used := 0
		var frames := 240
		for frame in frames + 30:
			Clock.now += 1.0 / 60.0
			if how.ends_with("walking"):
				for c in all:
					c.position.x += 3.4 / 60.0 * (1.0 if frame % 120 < 60 else -1.0)
					c.rotation.y = -PI / 2 if frame % 120 < 60 else PI / 2
			for c in all:
				c.force_update_transform()
			var began := Time.get_ticks_usec()
			for c in all:
				c._process(1.0 / 60.0)
			if frame >= 30:
				used += Time.get_ticks_usec() - began
			await get_tree().process_frame
		print("NOTE  %s: %.1f us a body a frame" % [how, float(used) / frames / all.size()])
	print("RESULT ok")
	get_tree().quit()
