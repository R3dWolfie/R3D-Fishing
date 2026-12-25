class_name GearPage
## Small shop cards with room for the whole page at once.

static func fill(col: VBoxContainer, panels: Panels) -> void:
	var tabs := UiKit.row(col, 8)
	for title: String in GearSteps.GROUPS:
		var tab := UiKit.button(title, UiKit.SEA if title == panels.gear_group else Color("8a6a5c"))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(func() -> void:
			panels.gear_group = title
			panels._show())
		tabs.add_child(tab)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	col.add_child(grid)
	for id: String in GearSteps.LIST:
		if GearSteps.LIST[id][0] == panels.gear_group:
			grid.add_child(_upgrade(panels, id))
	if panels._ideas_shop:
		panels._tell("Upgrades travel with your pack")
	else:
		panels._tell("Buy gear at the shop")


static func _card(color: Color) -> PanelContainer:
	var card := PanelContainer.new()
	var box := UiKit.box(color, Color("cbb596"), 8)
	box.set_corner_radius_all(11)
	box.set_border_width_all(2)
	card.add_theme_stylebox_override("panel", box)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return card


static func _upgrade(panels: Panels, id: String) -> Control:
	var spec: Array = GearSteps.LIST[id]
	var level := Save.gear_level(id)
	var steps := GearSteps.steps(id)
	var next: Array = steps[level + 1] if level + 1 < steps.size() else []
	var card := _card(Color("eee0bd"))
	var row := UiKit.row(card, 7)
	row.add_child(panels.icons.rect("gear:" + id, 64))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	words.add_child(UiKit.label(spec[1], 23, UiKit.INK, false))
	var count := Control.new()
	count.custom_minimum_size = Vector2(100, 13)
	count.draw.connect(func() -> void:
		for i in steps.size():
			count.draw_circle(Vector2(6 + i * 13, 6.5), 4, UiKit.good() if i <= level else Color("c3ae8a"), true, -1.0, true)
			if i == level + 1:
				count.draw_arc(Vector2(6 + i * 13, 6.5), 4.7, 0.0, TAU, 12, UiKit.INK, 1.2, true))
	words.add_child(count)
	var display: String = spec[2]
	var value := display % steps[level][0]
	if not next.is_empty():
		value = "%s  →  %s" % [display.get_slice(" ", 0) % steps[level][0], display % next[0]]
	words.add_child(UiKit.label(value, 16, UiKit.INK, false))
	var buy := VBoxContainer.new()
	buy.alignment = BoxContainer.ALIGNMENT_CENTER
	buy.add_theme_constant_override("separation", 1)
	row.add_child(buy)
	if next.is_empty():
		buy.add_child(UiKit.label("Fully fitted", 16, UiKit.good(), false))
	else:
		var cost := GearSteps.parts(next)
		var button := UiKit.button("$%d" % next[1])
		button.custom_minimum_size = Vector2(91, 40)
		button.disabled = not panels._ideas_shop or Save.money < int(next[1]) or not Save.has_all(cost)
		button.pressed.connect(func() -> void:
			if panels.world.at_shop(panels.world.me) and Save.buy_gear(id):
				Sfx.play("jingle", -8.0))
		buy.add_child(button)
		if not cost.is_empty():
			var parts := UiKit.row(buy, 2)
			parts.alignment = BoxContainer.ALIGNMENT_CENTER
			for item: String in cost:
				parts.add_child(panels.icons.rect(item, 22))
				parts.add_child(UiKit.label(str(cost[item]), 15, UiKit.INK, false))
			card.mouse_entered.connect(func() -> void: panels._tell(Items.list_text(cost)))
	return card


static func fill_baits(col: VBoxContainer, panels: Panels) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 9)
	grid.add_theme_constant_override("v_separation", 4)
	col.add_child(grid)
	grid.add_child(_bait(panels, ""))
	for id: String in Baits.LIST:
		grid.add_child(_bait(panels, id))
	for id: String in Legends.treats(12 - grid.get_child_count()):
		grid.add_child(_bait(panels, id))
	panels._tell("Lures last. Glow bait can still be added with %s" % Controls.key("bait"))


static func _bait(panels: Panels, id: String) -> Control:
	var bare := id.is_empty()
	var treat := not bare and not Baits.LIST.has(id)
	var owned := bare or treat or Save.tools.has(id)
	var picked := Save.fishing_bait == id
	var card := _card(Color("d6e6d6") if picked else Color("eee0bd"))
	var row := UiKit.row(card, 5)
	var pic := panels.icons.rect("gear:hook" if bare else id, 58)
	row.add_child(pic)
	if not owned:
		pic.modulate.a = 0.76
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 1)
	row.add_child(col)
	var title := "Bare hook" if bare else (Items.name_of(id) if treat else str(Baits.LIST[id][0]))
	var detail := "Any fish at its usual depth" if bare else ("For one very old fish\nIt gets eaten" if treat else str(Baits.LIST[id][1]).replace(", ", "\n"))
	col.add_theme_constant_override("separation", 0)
	col.add_child(UiKit.label(title, 20, UiKit.INK, false))
	var about := UiKit.label(detail, 16, UiKit.INK, false)
	about.add_theme_constant_override("line_spacing", -3)       # four rows of cards have to fit
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(156, 30)
	col.add_child(about)
	if picked:
		var on_hook := UiKit.label("On the hook", 18, UiKit.good(), false)
		on_hook.custom_minimum_size.y = 28
		on_hook.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		col.add_child(on_hook)
	elif owned:
		var b := UiKit.button("Use bare hook" if bare else ("Put it on" if treat else "Use lure"))
		b.add_theme_font_size_override("font_size", 17)
		b.custom_minimum_size.y = 28
		b.pressed.connect(func() -> void:
			Save.pick_bait(id)
			panels._show())
		col.add_child(b)
	else:
		var where: String = Baits.LIST[id][2]
		col.add_child(UiKit.label("Make at the " + where, 17, UiKit.good(), false))
	return card
