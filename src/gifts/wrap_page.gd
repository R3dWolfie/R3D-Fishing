class_name WrapPage
## "What goes in?" The same page as for giving, but a click puts it in the box you hold.


static func fill(panel: Panels) -> void:
	var gifts := panel.world.together.gifts
	if panel.world.me == null or Save.count(Present.BOX) < 1:
		panel.close()
		return
	var col := panel._window("What goes in?")
	var list := panel._list(col)
	var things := GivePage.offers().filter(func(item: String) -> bool: return Present.fits(item))
	if things.is_empty():
		list.add_child(UiKit.label("Your pack is empty right now", 22, UiKit.INK, false))
		return
	var grid := HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	list.add_child(grid)
	for item: String in things:
		var slot := GivePage._slot(panel, item, func() -> void:
			panel.close()
			gifts.wrap(item, HandOver.most(item)))
		slot.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
				panel.close()
				gifts.wrap(item, 1))
		grid.add_child(slot)
	panel._tell("Click and it's wrapped. Right click puts in just one")
