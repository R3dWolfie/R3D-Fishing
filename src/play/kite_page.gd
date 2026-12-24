class_name KitePage
## Six shapes and six papers for the kite in the paw. A click takes it.


static func fill(panel: Panels) -> void:
	var col := panel._window("Your kite")
	var book: Dictionary = Save.play_book
	var colour := int(book.get("colour", 0)) % KiteLooks.COLOURS.size()
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	col.add_child(grid)
	for i in KiteLooks.NAMES.size():
		var b := UiKit.button(KiteLooks.NAMES[i], UiKit.SEA if i == int(book.get("shape", 0)) else Color("c9a468"))
		b.custom_minimum_size = Vector2(272, 136)
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var pic := panel.icons.rect("kite:%d:%d" % [i, colour], 116)
		pic.position = Vector2(10, 10)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
		b.pressed.connect(func() -> void:
			Save.play_book["shape"] = i
			Save.touch()
			Sfx.play("wrap", -14.0, 1.4)
			panel.close())
		grid.add_child(b)
	var papers := HBoxContainer.new()
	papers.add_theme_constant_override("separation", 10)
	col.add_child(papers)
	for i in KiteLooks.COLOURS.size():
		var row: Array = KiteLooks.COLOURS[i]
		var b := UiKit.button(row[0], row[1])
		b.custom_minimum_size = Vector2(131, 52)
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(state, UiKit.INK)
		if i == colour:
			for state: String in ["normal", "hover", "pressed"]:
				var box: StyleBox = b.get_theme_stylebox(state).duplicate()
				if box is StyleBoxFlat:
					box.set_border_width_all(9)          # the one you have: a paper rim looked like no rim at all
				b.add_theme_stylebox_override(state, box)
		b.pressed.connect(func() -> void:
			Save.play_book["colour"] = i
			Save.touch()
			panel._show())
		papers.add_child(b)
	panel._tell("Pick a paper, then a shape. The kite in your paw takes both")
