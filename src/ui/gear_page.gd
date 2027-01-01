class_name GearPage
## Small shop cards with room for the whole page at once.

const FEW := 6                       # on the page of somebody new, besides what they can pay
const NEW_MONEY := 150.0            # who never had this much at once is new here
const TOOLS := ["can", "axe", "pick"]


static func fill(col: VBoxContainer, panels: Panels) -> void:
	# How it was when the window was opened, and it stays like that: after buying one the next click must not hit another.
	var kept := panels._gear_order
	if not kept.has("new"):
		kept["new"] = _is_new()
	var one_page: bool = kept["new"]
	if not one_page:
		var tabs := UiKit.row(col, 8)
		for title: String in GearSteps.GROUPS:
			var tab := UiKit.button(title, UiKit.SEA if title == panels.gear_group else Color("8a6a5c"))
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tab.pressed.connect(func() -> void:
				panels.gear_group = title
				panels._show())
			tabs.add_child(tab)
	var page := "new things" if one_page else panels.gear_group
	if not kept.has(page):
		kept[page] = first() if one_page else _sorted(useful().filter(func(id: String) -> bool: return GearSteps.LIST[id][0] == page))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	col.add_child(grid)
	for id: String in kept[page]:
		grid.add_child(_upgrade(panels, id))
	if not panels._ideas_shop:
		panels._tell("Buy gear at the shop")
	elif one_page:
		panels._tell("There's more here once you've earned a little more")
	elif useful().size() < GearSteps.LIST.size():
		panels._tell("Upgrades travel with your pack. Those for a tool come once you have the tool")
	else:
		panels._tell("Upgrades travel with your pack")


## Not much money yet and hardly anything bought: one page with a few things will do.
static func _is_new() -> bool:
	if Topics.everything() or maxf(Save.money, float(Save.tally.get("money", 0))) >= NEW_MONEY:
		return false
	return GearSteps.LIST.keys().reduce(func(sum: int, id: String) -> int: return sum + Save.gear_level(id), 0) < 3


## A better axe is for whoever has an axe. What was bought always shows.
static func useful() -> Array:
	return GearSteps.LIST.keys().filter(func(id: String) -> bool:
		return id not in TOOLS or Topics.everything() or Save.gear_level(id) > 0 or not Save.tool_for(id).is_empty())


## All that was bought or can be paid, and the next cheapest.
static func first() -> Array:
	var out: Array = []
	for id: String in _sorted(useful()):
		# Nobody new knows what glow bait is, so its net doesn't take a place before it can be paid.
		if Save.gear_level(id) > 0 or price(id) <= Save.money or out.size() < FEW and id != "dive_bag":
			out.append(id)
	return out


static func price(id: String) -> int:
	var steps := GearSteps.steps(id)
	var level := Save.gear_level(id) + 1
	return int(steps[level][1]) if level < steps.size() else 1 << 20


## Cheapest first, so what can be paid comes before the rest. What's fully fitted stands at the end.
static func _sorted(ids: Array) -> Array:
	var order := GearSteps.LIST.keys()
	var out := ids.duplicate()
	out.sort_custom(func(a: String, b: String) -> bool:
		return price(a) < price(b) if price(a) != price(b) else order.find(a) < order.find(b))
	return out


static func _card(color: Color) -> PanelContainer:
	var card := PanelContainer.new()
	_rim(card, color, false)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return card


## The card the mouse is on has a gold rim, so it's plain which one a button belongs to.
static func _rim(card: PanelContainer, color: Color, on: bool) -> void:
	var box := UiKit.box(color, UiKit.GOLD.darkened(0.15) if on else Color("cbb596"), 8)
	box.set_corner_radius_all(11)
	box.set_border_width_all(2)
	card.add_theme_stylebox_override("panel", box)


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
	var bought: Array = panels._gear_order.get("bought", [])
	if panels._ideas_shop and not bought.is_empty() and bought[-1][0] == id:
		words.add_child(_take_back(panels, id, bought))
	else:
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
			var was := Save.gear_now()
			if panels.world.at_shop(panels.world.me) and Save.buy_gear(id):
				panels._gear_order.get_or_add("bought", []).append([id, was])
				Sfx.play("jingle", -8.0))
		buy.add_child(button)
		for part: Control in [card, button]:
			part.mouse_entered.connect(func() -> void: _rim(card, Color("eee0bd"), true))
			part.mouse_exited.connect(func() -> void: _rim(card, Color("eee0bd"), false))
		if not cost.is_empty():
			var parts := UiKit.row(buy, 2)
			parts.alignment = BoxContainer.ALIGNMENT_CENTER
			for item: String in cost:
				var pic := panels.icons.rect(item, 22)
				pic.mouse_filter = Control.MOUSE_FILTER_PASS
				NameTip.give(panels, pic, Items.name_of(item))
				parts.add_child(pic)
				parts.add_child(UiKit.label(str(cost[item]), 15, UiKit.INK, false))
			card.mouse_entered.connect(func() -> void: panels._tell(Items.list_text(cost)))
	return card


## The wrong one, or one click too many: until the shop is closed the last thing goes back for the same
## money. It stands where the card had its numbers, so nothing moves under the mouse.
static func _take_back(panels: Panels, id: String, bought: Array) -> Button:
	var b := UiKit.button("Take it back", Color("8a6a5c"))
	b.add_theme_font_size_override("font_size", 16)
	for state: String in ["normal", "hover", "pressed"]:
		var box := UiKit.box(Color("a5806f") if state == "hover" else Color("8a6a5c"), Color.TRANSPARENT, 0)
		box.set_border_width_all(0)
		box.set_corner_radius_all(7)
		box.content_margin_left = 9
		box.content_margin_right = 9
		b.add_theme_stylebox_override(state, box)
	b.custom_minimum_size.y = 20
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func() -> void:
		if panels.world.at_shop(panels.world.me) and Save.return_gear(id, bought[-1][1]):
			bought.pop_back()
			Sfx.play("coin", -8.0, 0.8)
			panels._stale = true)
	return b


## The lures one has, and those there's a way to by now: no 3D printer before there's one in the ideas.
static func lures(world: World) -> Array:
	return Baits.LIST.keys().filter(func(id: String) -> bool:
		return Save.tools.has(id) or Save.fishing_bait == id or Topics.recipe(world, id) and Topics.piece(world, Baits.LIST[id][2]))


static func fill_baits(col: VBoxContainer, panels: Panels) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 9)
	grid.add_theme_constant_override("v_separation", 4)
	col.add_child(grid)
	grid.add_child(_bait(panels, ""))
	for id: String in lures(panels.world):
		grid.add_child(_bait(panels, id))
	for id: String in Legends.treats(12 - grid.get_child_count()):
		grid.add_child(_bait(panels, id))
	var on: Array = Controls.keys_of("bait")          # its own key: with the block set key() would name the one for casting
	panels._tell("Lures last" + (". Glow bait can still be added with %s" % Controls.short(on[0]) if not on.is_empty() else ""))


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
