class_name DrawingPage
## One drawing, big. Give it a name of your own, tape it on a letter, or throw it away.

static func fill(p: Panels) -> void:
	var row := Album.row_of(p.id)
	if row.is_empty():
		p.open("tree")
		return
	var col := p._window(row.words, "Day %d" % row.day)
	var middle := CenterContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(middle)
	var pic := TextureRect.new()
	pic.texture = Album.texture(p.id)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.custom_minimum_size = Vector2(585, 390)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	middle.add_child(pic)
	var foot := UiKit.row(col, 8)
	var words := UiKit.field(row.words, "A name for it")
	words.max_length = Album.WORDS
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.text_submitted.connect(func(t: String) -> void:
		Album.rename(p.id, t)
		p._stale = true)
	foot.add_child(words)
	var send := UiKit.button("Put on a letter")
	send.pressed.connect(func() -> void:
		Album.rename(p.id, words.text) if words.text != row.words else null
		LetterPage.tape(p.id)
		p.open("write_letter"))
	foot.add_child(send)
	var back := UiKit.button("Back", Color("8a6a5c"))
	back.pressed.connect(p.open.bind("tree"))
	foot.add_child(back)
	var apart := Control.new()
	apart.custom_minimum_size.x = 16
	foot.add_child(apart)
	foot.add_child(throw_away(func() -> void:
		Album.remove(p.id)
		p.open("tree")))
	p._tell("With %s" % row.with if row.with else "")


## Away from the other buttons, small, and it asks once before anything is gone.
static func throw_away(act: Callable) -> Button:
	var b := UiKit.button("Throw away", Color("a08a78"))
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(func() -> void:
		if b.has_meta("sure"):
			act.call()
			return
		b.set_meta("sure", true)
		b.text = "Really?"
		b.create_tween().tween_callback(func() -> void:
			b.remove_meta("sure")
			b.text = "Throw away").set_delay(3.0))
	return b
