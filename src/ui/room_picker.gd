class_name RoomPicker
## The same window as the brush, with live samples from the paper shader.


static func paper(panel: Panels) -> void:
	var room := panel.world.me.hands.room
	var index := RoomHands.PAGES.find(room.page)
	var finish := RoomHands.chosen(index)
	var p := RoomFinishes.pattern(finish)
	var colors := RoomFinishes.colors(finish)
	var col := panel._window(room.page, "", RoomHands.PAGES)
	col.add_theme_constant_override("separation", 8)
	var row := UiKit.row(col, 8)
	if room.palette_slot >= 0:
		var back := UiKit.button("Patterns")
		back.pressed.connect(func() -> void:
			room.palette_slot = -1
			panel._show())
		row.add_child(back)
	for i in 3:
		var title: String = ["Ground", "Pattern", "Accent"][i]
		var button := _color_button(title, colors[i])
		if room.palette_slot == i:
			button.add_theme_stylebox_override("normal", UiKit.box(RoomFinishes.COLORS[colors[i]], UiKit.GOLD))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void:
			room.palette_slot = -1 if room.palette_slot == i else i
			panel._show())
		row.add_child(button)
	if room.palette_slot >= 0:
		_palette(panel, col, index, finish, room.palette_slot)
	else:
		_patterns(panel, col, index, p)
	panel._tell("%s   ·   %d rolls in your pack" % [_name(p), Save.count("paper_roll")])


static func _name(id: int) -> String:
	return RoomFinishes.WALL_NAMES[id] if id < 16 else RoomFinishes.FLOOR_NAMES[id - 16]


static func _grid(col: VBoxContainer) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 7)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(grid)
	return grid


static func _patterns(panel: Panels, col: VBoxContainer, index: int, selected: int) -> void:
	var grid := _grid(col)
	for id in (range(16, 31) if index == 1 else range(16)):
		var finish := RoomHands.chosen(index) if selected == id else RoomFinishes.pack(id, RoomFinishes.PALETTES[id])
		var button := UiKit.button("", UiKit.SEA if selected == id else Color("947761"))
		button.custom_minimum_size = Vector2(191, 88)
		button.tooltip_text = _name(id)
		grid.add_child(button)
		var contents := VBoxContainer.new()
		contents.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contents.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		contents.add_theme_constant_override("separation", 1)
		button.add_child(contents)
		contents.add_child(_swatch(finish, 53))
		var name := UiKit.label(_name(id), 21, Color("fff1d3"))
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contents.add_child(name)
		button.pressed.connect(func() -> void:
			RoomHands.choose(index, finish)
			panel._show())


static func _swatch(finish: int, height: float) -> ColorRect:
	var pic := ColorRect.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.custom_minimum_size.y = height
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/room_swatch.gdshader")
	material.set_shader_parameter("style", RoomFinishes.pattern(finish))
	material.set_shader_parameter("palette", (finish - 1) >> 5)
	pic.material = material
	return pic


static func _color_button(title: String, id: int) -> Button:
	var color: Color = RoomFinishes.COLORS[id]
	var button := UiKit.button(title, color)
	var ink := Color("3b2c30") if color.get_luminance() > 0.53 else Color("fff1da")
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, ink)
	button.custom_minimum_size.y = 44
	button.tooltip_text = RoomFinishes.COLOR_NAMES[id]
	return button


static func _palette(panel: Panels, col: VBoxContainer, index: int, finish: int, slot: int) -> void:
	col.add_child(_swatch(finish, 125))
	var grid := _grid(col)
	for id in RoomFinishes.COLORS.size():
		var button := _color_button(RoomFinishes.COLOR_NAMES[id], id)
		button.custom_minimum_size.x = 191
		grid.add_child(button)
		button.pressed.connect(func() -> void:
			var colors := RoomFinishes.colors(finish)
			colors[slot] = id
			RoomHands.choose(index, RoomFinishes.pack(RoomFinishes.pattern(finish), colors))
			panel._show())


static func brush(panel: Panels, col: VBoxContainer) -> void:
	var room := panel.world.me.hands.room
	var row := UiKit.row(col, 8)
	for i in 2:
		var button := UiKit.button("Trim" if i == 1 else "Main", UiKit.SEA if room.brush_trim == bool(i) else Color("8a6a5c"))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
		button.pressed.connect(func() -> void:
			room.brush_trim = bool(i)
			panel._show())
