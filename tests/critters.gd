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
	var of := func(animal: String, more := {}) -> Dictionary:
		var l := Wardrobe.of_animal(animal)
		l.merge(more, true)
		return l
	if page == 0:
		for id: String in Wardrobe.ANIMALS:
			looks.append(of.call(id))
		looks.append(of.call("dragon", {"turned": true}))
		looks.append(of.call("human", {"fur": 12, "hair_color": 6, "hair": "twin", "wear": {"top": ["overalls", 13], "neck": ["scarf", 1]}}))
	elif page >= 10 and page < 20:
		# All the shapes of one kind, on an animal where you can see them.
		var keys: Array = Wardrobe.SHAPES.keys()
		var key: String = keys[page - 10]
		var on: String = {"ears": "cat", "tail": "cat", "hair": "rabbit", "horns": "sheep", "eye_style": "cat", "mouth": "dog", "pattern": "cat", "cheeks": "dog", "body": "otter"}[key]
		for id: String in Wardrobe.SHAPES[key]:
			looks.append(of.call(on, {key: id, "eyes": 2, "turned": key == "tail"}))
	elif page == 20:
		# Swimming, riding, sitting, asleep and running, from the side.
		for pose: String in ["swimming", "riding", "sitting", "asleep", "running"]:
			for animal: String in ["cat", "dragon", "rabbit"]:
				looks.append(of.call(animal, {"pose": pose,
					"wear": {"top": ["big_hoodie", 9], "bottom": ["pleated_skirt", 6], "feet": ["long_socks", 9], "hat": ["straw_hat", 10]} if animal != "dragon" else {"neck": ["scarf", 1], "back": ["cape", 17]} if pose == "riding" else {"neck": ["scarf", 1]}}))
	elif page == 9:
		looks = [
			of.call("cat", {"eyes": 2, "wear": {"top": ["big_hoodie", 9], "bottom": ["pleated_skirt", 6], "feet": ["long_socks", 9], "neck": ["bell_ribbon", 9], "hat": ["big_bow", 9]}}),
			of.call("fox", {"eyes": 3, "wear": {"top": ["short_sweater", 16], "bottom": ["plaid_skirt", 17], "feet": ["long_socks", 6], "neck": ["heart_choker", 6], "face": ["blush", 9]}}),
			of.call("rabbit", {"eyes": 1, "wear": {"top": ["sailor_top", 13], "bottom": ["pleated_skirt", 13], "feet": ["knee_socks", 7], "face": ["heart_glasses", 9]}}),
			of.call("dog", {"eyes": 12, "wear": {"top": ["raincoat", 10], "feet": ["rain_boots", 1], "hat": ["bucket_hat", 3]}}),
			of.call("dragon", {"eyes": 10, "wear": {"top": ["suit", 6], "bottom": ["jeans", 6], "face": ["monocle", 10], "hat": ["crown", 10]}}),
			of.call("wolf", {"eyes": 10, "wear": {"top": ["flannel", 1], "bottom": ["jeans", 13], "feet": ["boots", 12], "hat": ["beanie", 13]}}),
			of.call("sheep", {"eyes": 10, "wear": {"top": ["cafe_apron", 6], "feet": ["long_socks", 7], "hat": ["flower_crown", 9]}}),
			of.call("lion", {"eyes": 12, "wear": {"top": ["hoodie", 4], "bottom": ["cargo_pants", 3], "feet": ["sneakers", 7], "hat": ["headphones", 9]}}),
			of.call("human", {"eyes": 2, "wear": {"top": ["big_hoodie", 16], "bottom": ["tutu", 9], "feet": ["leg_warmers", 4], "hat": ["frog_hat", 3]}}),
			of.call("otter", {"eyes": 6, "wear": {"top": ["fish_sweater", 14], "hat": ["diving_helmet", 11], "back": ["fish_bag", 2]}}),
			of.call("coyote", {"eyes": 11, "wear": {"neck": ["bandana", 1], "hat": ["straw_hat", 10], "bottom": ["shorts", 12], "back": ["cape", 17]}}),
			of.call("cheetah", {"eyes": 11, "wear": {"top": ["tshirt", 1], "bottom": ["swim_trunks", 2], "face": ["sunglasses", 6], "feet": ["sneakers", 1]}}),
			of.call("rhino", {"eyes": 12, "wear": {"top": ["striped_shirt", 13], "bottom": ["long_skirt", 14], "hat": ["party_hat", 2], "feet": ["slippers", 9]}}),
			of.call("cat", {"eyes": 3, "wear": {"hat": ["witch_hat", 6], "back": ["moth_wings", 5], "neck": ["bow_tie", 4]}}),
			of.call("rabbit", {"eyes": 4, "wear": {"back": ["light_wings", 2], "top": ["tshirt", 7], "bottom": ["tutu", 2], "hat": ["manta_hood", 13]}}),
		]
	else:
		# One slot at a time, on different animals, in its own colour.
		var slot: String = Wardrobe.SLOTS.keys()[page - 1]
		var who := ["cat", "otter", "human", "fox", "rabbit", "wolf", "dragon", "sheep"]
		for id: String in Wardrobe.CLOTHES:
			if Wardrobe.CLOTHES[id].slot == slot:
				looks.append(of.call(who[looks.size() % who.size()], {"eyes": 2, "wear": {slot: [id, Wardrobe.CLOTHES[id].dye]}}))
	for i in mini(looks.size(), 16):
		var c := Critter.new()
		c.look = Wardrobe.tidy(looks[i])
		c.position = Vector3(3.85 - (i % 8) * 1.1, 0.35 if i < 8 else -2.1, 0)
		c.rotation.y = 0.5 if not looks[i].get("turned", false) else PI + 0.6
		if page in [1, 2, 3, 4, 5, 6, 7, 8] and Wardrobe.SLOTS.keys()[page - 1] == "back":
			c.rotation.y = PI + 0.55
		if looks[i].has("pose"):
			c.rotation.y = 1.1
			if looks[i].pose == "running":
				c.pace = 5.0
			else:
				c.set(looks[i].pose, true)
		add_child(c)
		c.set_process(looks[i].has("pose"))
	for i in (6 if page != 20 else 90):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("critters_%d.png" % page))
	get_tree().quit()
