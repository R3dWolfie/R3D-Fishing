extends Node
## Render the real rod models and the in-game picker on the hidden display.


class StagePanels extends Panels:
	func _ready() -> void:
		# The picker only needs the icons and save to draw its cards.
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		theme = UiKit.theme()


func _ready() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	if out.is_empty():
		get_tree().quit(1)
		return
	var scene := Node3D.new()
	add_child(scene)
	_lineup(scene)
	await wait(1.0)
	await _photo(out.path_join("rods-lineup.png"))
	var large: Label = scene.get_node("Heading")
	large.text = "Rod details"
	for n: Node in scene.get_children():
		if not n is Camera3D and not n is WorldEnvironment and not n is DirectionalLight3D and n != large:
			n.queue_free()
	_closeups(scene)
	await wait(0.8)
	await _photo(out.path_join("rods-details.png"))
	scene.queue_free()

	var paper := ColorRect.new()
	paper.color = Color("355d68")
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(paper)
	var panels := StagePanels.new()
	var icons := Icons.new()
	add_child(icons)
	panels.icons = icons
	Save.money = 800
	Save.buy_rod("bamboo")
	Save.give(Rods.LIST.bloomwood.cost)
	Save.craft_rod("bloomwood")
	Save.equip_rod("bamboo")
	add_child(panels)
	panels.open("rod")
	await wait(0.35)
	await _photo(out.path_join("rods-window.png"))
	panels.close()
	get_tree().quit()


func _lineup(scene: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("efdcb6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("eef7ff")
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	scene.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, 28, 0)
	sun.light_energy = 1.05
	scene.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 6.1
	cam.position.z = 10.0
	scene.add_child(cam)
	var title := UiKit.label("Rods at rest and under pull", 34, UiKit.INK, false)
	title.name = "Heading"
	title.position = Vector2(28, 10)
	scene.add_child(title)
	var i := 0
	for id: String in Rods.LIST:
		var x := (i - 4.5) * 1.055
		for row in 2:
			var y := 0.25 - row * 2.49
			var model := _display_rod(scene, id, Vector3(x, y, 0), 0.85 if row == 1 else 0.0)
			if row == 1:
				model.scale = Vector3.ONE * 0.92
			_name_rod(scene, Rods.LIST[id].name, Vector3(x, y - 0.55, 0))
		i += 1


func _closeups(scene: Node3D) -> void:
	var ids := ["bloomwood", "bloomwood", "lantern", "glass", "bone"]
	for i in ids.size():
		var x := (i - 2) * 2.07
		var id: String = ids[i]
		var model := _display_rod(scene, id, Vector3(x, -1.5, 0), 0.25 if i % 2 else 0.0, 0 if i == 0 else 2)
		model.scale = Vector3.ONE * 1.62
		if i == 1:
			model.dress({"rod": id, "growth": 2, "charms": ["charm_shell", "charm_moon", "charm_heart"]})
		_name_rod(scene, "Before a catch" if i == 0 else Rods.LIST[id].name, Vector3(x, -2.4, 0))


func _display_rod(scene: Node3D, id: String, at: Vector3, bend: float, growth := 0) -> RodModel:
	var model := RodModel.new()
	model.basis = Basis(Vector3.UP, deg_to_rad(55)) * Basis(Vector3.RIGHT, PI / 2)
	model.position = at
	scene.add_child(model)
	model.dress({"rod": id, "growth": growth})
	model.bend = bend
	return model


func _name_rod(scene: Node3D, title: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.font = UiKit.FONT
	label.text = title
	label.font_size = 50
	label.modulate = UiKit.INK
	label.outline_size = 0
	label.pixel_size = 0.003
	label.position = at
	scene.add_child(label)


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _photo(path: String) -> void:
	await RenderingServer.frame_post_draw
	if get_viewport().get_texture().get_image().save_png(path) != OK:
		push_error("Could not save " + path)
	else:
		print("Wrote ", path)
