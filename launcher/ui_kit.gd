class_name LauncherUi
## Shared look for every panel and label.

const FONT := preload("res://assets/fonts/Jersey15.ttf")
const INK := Color("0d2b45")
const PAPER := Color("f6ecd2")
const GOLD := Color("ffcf5c")
const SEA := Color("3aa6a8")


static func label(text: String, size: int, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", roundi(size * 1.15))
	l.add_theme_color_override("font_color", color)
	return l


static func box(fill: Color, border := Color.TRANSPARENT, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(0 if border.a == 0.0 else 4)
	s.set_content_margin_all(pad)
	s.anti_aliasing = false
	return s


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = FONT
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
	b.add_theme_color_override("font_disabled_color", Color(PAPER, 0.45))
	b.add_theme_stylebox_override("normal", box(color, INK))
	b.add_theme_stylebox_override("hover", box(color.lightened(0.15), INK))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.2), INK))
	b.add_theme_stylebox_override("disabled", box(Color("7b8794"), INK))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, GOLD))
	return b


static func field(text: String, hint := "") -> LineEdit:
	var e := LineEdit.new()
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


static func row(parent: Control, gap := 12) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	parent.add_child(r)
	return r


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
