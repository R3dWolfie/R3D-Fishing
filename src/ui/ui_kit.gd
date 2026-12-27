class_name UiKit
## Shared look for every panel and label.

const FONT := preload("res://assets/fonts/Jersey15.ttf")
const INK := Color("0d2b45")
const PAPER := Color("f6ecd2")
const FOAM := Color("e8fbff")
const GOLD := Color("ffcf5c")
const CORAL := Color("ff6b57")
const SEA := Color("3aa6a8")


## For "fine" and "not fine". Blue and orange for people who can't tell green from red.
static func good() -> Color:
	return Color("2f6fd0") if Settings.now.clear_colours else SEA.darkened(0.35)


static func bad() -> Color:
	return Color("d9730a") if Settings.now.clear_colours else CORAL.darkened(0.15)


static func alarm() -> Color:
	return Color("ff9a2e") if Settings.now.clear_colours else CORAL


static func label(text: String, size := 24, color := FOAM, outline := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", roundi(size * 1.15))
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", maxi(6, size / 4))
	return l


static func box(fill: Color, border := Color.TRANSPARENT, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(0 if border.a == 0.0 else 4)
	s.set_content_margin_all(pad)
	s.anti_aliasing = false
	return s


## Sliders and scroll bars, the same everywhere.
static func theme() -> Theme:
	var t := Theme.new()
	var track := box(Color("bfae82"), INK, 0)
	track.set_border_width_all(3)
	track.content_margin_top = 7
	track.content_margin_bottom = 7
	t.set_stylebox("slider", "HSlider", track)
	var fill := box(SEA, INK, 0)
	fill.set_border_width_all(3)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	for pair: Array in [["grabber", PAPER], ["grabber_highlight", Color.WHITE], ["grabber_disabled", Color("a08a78")]]:
		var img := Image.create(16, 28, false, Image.FORMAT_RGBA8)
		img.fill(INK)
		img.fill_rect(Rect2i(3, 3, 10, 22), pair[1])
		t.set_icon(pair[0], "HSlider", ImageTexture.create_from_image(img))
	var groove := box(Color("d9cba2"), Color.TRANSPARENT, 0)
	groove.content_margin_left = 5
	groove.content_margin_right = 5
	t.set_stylebox("scroll", "VScrollBar", groove)
	for pair: Array in [["grabber", Color("8a6a5c")], ["grabber_highlight", Color("a5806f")], ["grabber_pressed", INK]]:
		t.set_stylebox(pair[0], "VScrollBar", box(pair[1], Color.TRANSPARENT, 0))
	return t


static func button(text: String, color := SEA) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 46
	b.add_theme_font_size_override("font_size", 28)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, PAPER)
	b.add_theme_color_override("font_disabled_color", Color(PAPER, 0.8))
	b.add_theme_stylebox_override("normal", box(color, INK))
	b.add_theme_stylebox_override("hover", box(color.lightened(0.15), INK))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.2), INK))
	b.add_theme_stylebox_override("disabled", box(Color("6f7883"), INK))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, GOLD))
	b.pressed.connect(func() -> void: Sfx.play("click", -6.0))
	return b


static func field(text: String, hint := "") -> LineEdit:
	var e := LineEdit.new()
	e.context_menu_enabled = false                       # the engine's own grey one
	e.text = text
	e.placeholder_text = hint
	e.custom_minimum_size.y = 46
	e.add_theme_font_size_override("font_size", 28)
	e.add_theme_color_override("font_color", INK)
	e.add_theme_color_override("font_placeholder_color", Color(INK, 0.5))
	e.add_theme_color_override("caret_color", INK)
	e.add_theme_stylebox_override("normal", box(Color("fffaf0"), INK))
	e.add_theme_stylebox_override("focus", box(Color("fffaf0"), GOLD))
	return e


static func slider(value: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = value
	s.custom_minimum_size = Vector2(240, 30)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s


## A centred paper card. Returns the column to put things in.
static func card(parent: Control, width: int) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	panel.add_theme_stylebox_override("panel", box(PAPER, INK, 22))
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	return col


static func row(parent: Control, gap := 12) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	parent.add_child(r)
	return r


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
