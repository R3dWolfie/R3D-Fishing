class_name GivePage
## Everything you could hand to the friend you were looking at, planks and fish too. A click
## closes the window and you hold it out.

const SLOT := 72.0


static func fill(panel: Panels) -> void:
	var friend: Player = panel.world.players.get(panel.id)
	if friend == null:
		panel.close()
		return
	var who := Net.name_of(panel.id)
	var col := panel._window("Something for %s" % who)
	if panel.world.together.pairs.are(Net.my_id(), panel.id):
		var ours := UiKit.button("The two of you, together %s" % Pairs.day_words(Pairs.days(int(Pairs.mine().since))), Color("c9707c"))
		col.add_child(ours)
		ours.pressed.connect(func() -> void: panel.open("pair"))
	var list := panel._list(col)
	if Save.money > 0:
		GiveCoins.row(panel, list)
	var things := offers()
	if things.is_empty():
		list.add_child(UiKit.label("Your pack is empty right now", 22, UiKit.INK, false))
		return
	var grid := HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	list.add_child(grid)
	for item: String in things:
		grid.add_child(_slot(panel, item))
	panel._tell("Click what you'd like to hold out. Then E adds one more, and held down all of it")          # _tell puts the real key in


## What's in the pack and the tackle box, one of each kind.
static func offers() -> Array[String]:
	var out: Array[String] = []
	for item: String in Items.LIST:
		if HandOver.givable(item) and HandOver.has(item) > 0:
			out.append(item)
	if Save.glow_bait > 0:
		out.append("glow_bait")
	var seen := {}
	for f: Dictionary in Save.bag:
		var id := "catch:%s" % FishDB.get_species(int(f.species)).id
		if not seen.has(id) and HandOver.givable(id):
			seen[id] = true
			out.append(id)
	return out


## `act` is what a click does; holding it out when nothing else is said.
static func _slot(panel: Panels, item: String, act := Callable()) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(SLOT, SLOT)
	b.add_theme_stylebox_override("normal", UiKit.box(Color("e6d8b4"), Color("c9b78c")))
	b.add_theme_stylebox_override("hover", UiKit.box(Color("fff6dc"), UiKit.GOLD))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color("d8c89e"), UiKit.INK))
	b.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, UiKit.GOLD))
	var pic := panel.icons.rect(item, SLOT - 14.0)
	pic.position = Vector2(7, 5)
	b.add_child(pic)
	var n := HandOver.has(item)
	if n > 1:
		var many := UiKit.label(str(n), 18, UiKit.FOAM)
		many.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		many.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		many.grow_vertical = Control.GROW_DIRECTION_BEGIN
		many.offset_right = -4
		many.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(many)
	var about := HandOver.words(item, n) + (". Click to hold out one, then E adds more" if HandOver.most(item) > 1 and not act.is_valid() else "")
	if item.begins_with("catch:"):
		about += ", %s" % Hud.kilos(HandOver._weight(item))
	b.mouse_entered.connect(panel._tell.bind(about))
	NameTip.give(panel, b, Items.name_of(item))
	b.pressed.connect(act if act.is_valid() else func() -> void:
		panel.close()
		panel.world.together.hand_over.offer(panel.world.me, item, 1))
	return b
