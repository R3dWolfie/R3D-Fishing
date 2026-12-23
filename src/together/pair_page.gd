class_name PairPage
## The two of you on one page: who, which word, since when, the notes you kept, and a quiet way out.
## From a jar of days, from the page where you give things to each other, or with /together.


static func fill(panel: Panels) -> void:
	var pair := Pairs.mine()
	var col := panel._window("You and %s" % Pairs.mate_name() if not pair.is_empty() else "Together")
	var list := panel._list(col)
	if pair.is_empty():
		_words(list, "Two people can belong together here: sweethearts, partners or best friends. Make a woven bracelet by hand or a heart locket at the workbench, hold it, look at them and ask. They give you one back.")
	else:
		_words(list, "%s since %s" % [str(Pairs.WORDS[pair.word]).capitalize() if pair.word < 2 else "Best friends", Pairs.date(pair.since)], 26)
		_words(list, "Together %s" % Pairs.day_words(Pairs.days(pair.since)))
	if not Save.love_notes.is_empty():
		_words(list, "Notes you kept", 24)
		for note: Dictionary in Save.love_notes:
			_note(list, note)
	if pair.is_empty():
		return
	var room := Control.new()
	room.custom_minimum_size.y = 14
	list.add_child(room)
	var row := UiKit.row(list)
	var leave := UiKit.button("Go separate ways", Color("8a6a5c"))
	row.add_child(leave)
	leave.pressed.connect(func() -> void:
		UiKit.clear(row)
		var sure := UiKit.label("It ends for both of you. You each keep what you were given.", 18, UiKit.INK, false)
		sure.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sure.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sure)
		var yes := UiKit.button("Yes", Color("8a6a5c"))
		var no := UiKit.button("Stay together")
		row.add_child(yes)
		row.add_child(no)
		yes.pressed.connect(func() -> void:
			panel.world.together.pairs.part()
			panel.close())
		no.pressed.connect(panel._show))


static func _words(list: Control, text: String, size := 20) -> void:
	var l := UiKit.label(text, size, UiKit.INK, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(l)


static func _note(list: Control, note: Dictionary) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.box(Color("fffaf0"), Color("e0b9a6"), 10))
	list.add_child(card)
	var col := VBoxContainer.new()
	card.add_child(col)
	_words(col, note.text, 20)
	_words(col, "%s, %s" % [note.from, Pairs.date(note.day)] if note.day > 0 else str(note.from), 16)
