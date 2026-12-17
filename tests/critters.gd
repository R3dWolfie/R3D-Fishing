extends Node3D
## Everybody you can be and everything you can wear, up close: tools/critters.sh /folder


func _ready() -> void:
	var out := "/tmp"
	var page := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--page="):
			page = arg.trim_prefix("--page=").to_int()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("d9cba2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfe0ea")
	env.ambient_light_energy = 0.75
	env.glow_enabled = true
	env.glow_intensity = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 205, 0)
	sun.light_energy = 1.1
	add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 5.1
	cam.position = Vector3(0, 0, -10)
	cam.rotation.y = PI
	add_child(cam)
	var looks: Array = []
	if page == 0:
		for id: String in Wardrobe.ANIMALS:
			var a: Dictionary = Wardrobe.ANIMALS[id]
			looks.append({"animal": id, "fur": a.fur, "mark": a.mark, "eyes": [14, 3, 12, 10, 2, 11, 12, 1, 12, 11, 12, 1, 2][looks.size()], "wear": {}})
		looks.append({"animal": "dragon", "fur": 14, "mark": 10, "eyes": 1, "wear": {}, "back": true})
		looks.append({"animal": "human", "fur": 12, "mark": 6, "eyes": 12, "wear": {"top": ["overalls", 13], "neck": ["scarf", 1]}})
	elif page == 8:
		# Swimming, riding, sitting, asleep and running, from the side.
		for pose: String in ["swimming", "riding", "sitting", "asleep", "running"]:
			for animal: String in ["cat", "dragon", "rabbit"]:
				looks.append({"animal": animal, "fur": 11 if animal == "cat" else 14, "mark": 7, "eyes": 2, "pose": pose,
					"wear": {"top": ["big_hoodie", 9], "bottom": ["pleated_skirt", 6], "feet": ["long_socks", 9], "hat": ["straw_hat", 10]} if animal != "dragon" else {"neck": ["scarf", 1], "back": ["cape", 17]} if pose == "riding" else {"neck": ["scarf", 1]}})
	elif page == 9:
		looks = [
			{"animal": "cat", "fur": 7, "mark": 9, "eyes": 2, "wear": {"top": ["big_hoodie", 9], "bottom": ["pleated_skirt", 6], "feet": ["long_socks", 9], "neck": ["bell_ribbon", 9], "hat": ["big_bow", 9]}},
			{"animal": "fox", "fur": 11, "mark": 7, "eyes": 3, "wear": {"top": ["short_sweater", 16], "bottom": ["plaid_skirt", 17], "feet": ["long_socks", 6], "neck": ["heart_choker", 6], "face": ["blush", 9]}},
			{"animal": "rabbit", "fur": 5, "mark": 7, "eyes": 1, "wear": {"top": ["sailor_top", 13], "bottom": ["pleated_skirt", 13], "feet": ["knee_socks", 7], "face": ["heart_glasses", 9]}},
			{"animal": "dog", "fur": 12, "mark": 5, "eyes": 12, "wear": {"top": ["raincoat", 10], "feet": ["rain_boots", 1], "hat": ["bucket_hat", 3]}},
			{"animal": "dragon", "fur": 4, "mark": 10, "eyes": 10, "wear": {"top": ["suit", 6], "bottom": ["jeans", 6], "face": ["monocle", 10], "hat": ["crown", 10]}},
			{"animal": "wolf", "fur": 8, "mark": 7, "eyes": 10, "wear": {"top": ["flannel", 1], "bottom": ["jeans", 13], "feet": ["boots", 12], "hat": ["beanie", 13]}},
			{"animal": "sheep", "fur": 7, "mark": 6, "eyes": 10, "wear": {"top": ["cafe_apron", 6], "feet": ["long_socks", 7], "hat": ["flower_crown", 9]}},
			{"animal": "lion", "fur": 10, "mark": 12, "eyes": 12, "wear": {"top": ["hoodie", 4], "bottom": ["cargo_pants", 3], "feet": ["sneakers", 7], "hat": ["headphones", 9]}},
			{"animal": "human", "fur": 5, "mark": 9, "eyes": 2, "wear": {"top": ["big_hoodie", 16], "bottom": ["tutu", 9], "feet": ["leg_warmers", 4], "hat": ["frog_hat", 3]}},
			{"animal": "otter", "fur": 0, "mark": 5, "eyes": 6, "wear": {"top": ["fish_sweater", 14], "hat": ["diving_helmet", 11], "back": ["fish_bag", 2]}},
			{"animal": "coyote", "fur": 0, "mark": 5, "eyes": 11, "wear": {"neck": ["bandana", 1], "hat": ["straw_hat", 10], "bottom": ["shorts", 12], "back": ["cape", 17]}},
			{"animal": "cheetah", "fur": 10, "mark": 6, "eyes": 11, "wear": {"top": ["tshirt", 1], "bottom": ["swim_trunks", 2], "face": ["sunglasses", 6], "feet": ["sneakers", 1]}},
			{"animal": "rhino", "fur": 8, "mark": 7, "eyes": 12, "wear": {"top": ["striped_shirt", 13], "bottom": ["long_skirt", 14], "hat": ["party_hat", 2], "feet": ["slippers", 9]}},
			{"animal": "cat", "fur": 6, "mark": 7, "eyes": 3, "wear": {"hat": ["witch_hat", 6], "back": ["moth_wings", 5], "neck": ["bow_tie", 4]}},
			{"animal": "rabbit", "fur": 9, "mark": 7, "eyes": 4, "wear": {"back": ["light_wings", 2], "top": ["tshirt", 7], "bottom": ["tutu", 2], "hat": ["manta_hood", 13]}},
		]
	else:
		# One slot at a time, on different animals, in its own colour.
		var slot: String = Wardrobe.SLOTS.keys()[page - 1]
		var who := ["cat", "otter", "human", "fox", "rabbit", "wolf", "dragon", "sheep"]
		for id: String in Wardrobe.CLOTHES:
			if Wardrobe.CLOTHES[id].slot == slot:
				var a: Dictionary = Wardrobe.ANIMALS[who[looks.size() % who.size()]]
				looks.append({"animal": who[looks.size() % who.size()], "fur": a.fur, "mark": a.mark, "eyes": 2, "wear": {slot: [id, Wardrobe.CLOTHES[id].dye]}})
	for i in mini(looks.size(), 16):
		var c := Critter.new()
		c.look = Wardrobe.tidy(looks[i])
		c.position = Vector3(3.85 - (i % 8) * 1.1, 0.35 if i < 8 else -2.1, 0)
		c.rotation.y = 0.5 if not looks[i].has("back") else PI + 0.6
		if page == 7:
			c.rotation.y = PI + 0.55
		if looks[i].has("pose"):
			c.rotation.y = 1.1
			if looks[i].pose == "running":
				c.pace = 5.0
			else:
				c.set(looks[i].pose, true)
		add_child(c)
		c.set_process(looks[i].has("pose"))
	for i in (6 if page != 8 else 90):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("critters_%d.png" % page))
	get_tree().quit()
