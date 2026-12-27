class_name LetterPage
## Writing a letter to somebody of this world, reading one, and the pile of those that came.

const DESK := Color("96704f")
const PAPER := Color("fdf8eb")

static var _to := ""             # who the one on the desk is for
static var _text := ""
static var _taped: Array = []    # drawings on it
static var _open := ""           # the letter we're reading


static func tape(id: int) -> void:
	_taped.erase(id)
	_taped.append(id)
	while _taped.size() > Post.PICTURES:
		_taped.pop_front()


static func _sheet(p: Panels) -> Control:
	var col := UiKit.card(p, 900)
	col.custom_minimum_size = BookPage.SIZE
	(col.get_parent() as PanelContainer).add_theme_stylebox_override("panel", UiKit.box(DESK, UiKit.INK, 14))
	var desk := Control.new()
	desk.custom_minimum_size = BookPage.SIZE
	col.add_child(desk)
	var paper := Panel.new()
	var box := UiKit.box(PAPER)
	box.set_corner_radius_all(10)
	box.anti_aliasing = true
	paper.add_theme_stylebox_override("panel", box)
	paper.position = Vector2(96, 4)
	paper.size = Vector2(680, 500)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desk.add_child(paper)
	return desk


static func _buttons(p: Panels, desk: Control, list: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.position = Vector2(96, 516)
	row.size = Vector2(680, 50)
	desk.add_child(row)
	for one: Array in list:
		var b := UiKit.button(one[0], one[2] if one.size() > 2 else UiKit.SEA)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(one[1])
		row.add_child(b)
	p._info = UiKit.label("", 1, Color.TRANSPARENT, false)
	p._info.visible = false
	desk.add_child(p._info)


static func _line(desk: Control, text: String, at: Vector2, size_px: int, wide := 0.0) -> Label:
	var l := UiKit.label(text, size_px, BookPage.INK, false)
	l.position = at
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wide > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wide
	desk.add_child(l)
	if wide > 0.0:
		l.size = Vector2(wide, 0)
		l.size = Vector2(wide, l.get_combined_minimum_size().y)
	return l


static func _pictures(desk: Control, pics: Array, words: Array, clicked := Callable()) -> void:
	var spots := [[Vector2(292, 392), 176.0, 4.0], [Vector2(560, 384), 214.0, -5.0]] if pics.size() > 1 else [[Vector2(520, 388), 222.0, -4.0]]
	for i in pics.size():
		var one := BookPage.Taped.new()
		one.texture = pics[i]
		one.row = {"id": i + 1, "words": words[i] if i < words.size() else ""}
		one.words = not String(one.row.words).is_empty()
		one.wide = spots[i][1]
		one.position = spots[i][0]
		one.rotation_degrees = spots[i][2]
		if clicked.is_valid():
			one.clicked.connect(clicked.bind(i))
		desk.add_child(one)


# ------------------------------------------------------------------ writing

static func write(p: Panels) -> void:
	var post := p.world.post
	var desk := _sheet(p)
	var who := post.people()
	if who.is_empty():
		_line(desk, "Nobody else has been to this world yet. When a friend has, you can write to them here.", Vector2(150, 190), 27, 570.0)
		_buttons(p, desk, [["Back", p.open.bind("tree"), Color("8a6a5c")]])
		return
	if not who.any(func(row: Array) -> bool: return row[0] == _to):
		_to = who[0][0]
	var name_ := ""
	for row: Array in who:
		if row[0] == _to:
			name_ = row[1]
	_line(desk, "Hi %s," % name_, Vector2(142, 34), 36)
	if who.size() > 1:
		var other := UiKit.button("Somebody else", Color("a08a78"))
		other.position = Vector2(560, 32)
		other.add_theme_font_size_override("font_size", 22)
		other.pressed.connect(func() -> void:
			var at := 0
			for i in who.size():
				at = i if who[i][0] == _to else at
			_to = who[(at + 1) % who.size()][0]
			p._show())
		desk.add_child(other)
	var field := TextEdit.new()
	field.context_menu_enabled = false
	field.text = _text
	field.placeholder_text = "What do you want to tell them?"
	field.position = Vector2(136, 86)
	field.size = Vector2(604, 176)
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	field.scroll_fit_content_height = false
	field.add_theme_font_size_override("font_size", 28)
	field.add_theme_color_override("font_color", BookPage.INK)
	field.add_theme_color_override("caret_color", BookPage.INK)
	field.add_theme_color_override("font_placeholder_color", Color(BookPage.INK, 0.4))
	for state: String in ["normal", "focus", "read_only"]:
		field.add_theme_stylebox_override(state, UiKit.box(Color(0, 0, 0, 0.025), Color.TRANSPARENT, 6))
	field.text_changed.connect(func() -> void:
		if field.text.length() > Post.LONG:
			field.text = field.text.left(Post.LONG)
			field.set_caret_line(field.get_line_count())
			field.set_caret_column(999)
		_text = field.text)
	desk.add_child(field)
	field.set_caret_line(field.get_line_count() - 1)
	field.set_caret_column(field.get_line(field.get_line_count() - 1).length())
	field.grab_focus.call_deferred()
	_line(desk, Net.name_of(Net.my_id()), Vector2(142, 272), 34)
	_pictures(desk, _taped.map(func(id: int) -> Texture2D: return Album.texture(id)).filter(func(t: Texture2D) -> bool: return t != null), _taped.map(func(id: int) -> String: return Album.row_of(id).get("words", "")), func(i: int) -> void:
		_taped.remove_at(i)
		p._show())
	if _taped.is_empty():
		_line(desk, "Up to two drawings fit on it", Vector2(142, 400), 21).modulate.a = 0.55
	_buttons(p, desk, [["Tape a drawing on", p.open.bind("tree")], ["Send", func() -> void:
		var why := post.send(_to, _text, _taped)
		if why:
			field.placeholder_text = why
			Sfx.play("tick", -4.0, 0.6)
			return
		_text = ""
		_taped = []
		Sfx.play("needle", -10.0, 1.1)
		p.close(), Color("cf6f5a")], ["Back", p.open.bind("letters"), Color("8a6a5c")]])


# ------------------------------------------------------------------ reading

static func read(p: Panels) -> void:
	var row := {}
	for one: Dictionary in Post.mine():
		if one.key == _open:
			row = one
	if row.is_empty():
		p.open("letters")
		return
	if not row.read:
		row.read = true
		Post.store()
	var desk := _sheet(p)
	_line(desk, "Hi %s," % Net.name_of(Net.my_id()), Vector2(142, 34), 36)
	var body := _line(desk, row.text, Vector2(142, 84), 28, 596.0)
	body.max_lines_visible = 6
	body.size.y = body.get_combined_minimum_size().y
	_line(desk, row.from, Vector2(142, 96.0 + minf(body.size.y, 190.0)), 34)
	_pictures(desk, Post.pictures(row), row.words)
	var who := p.world.post.people()
	var buttons: Array = []
	for one: Array in who:
		if one[1] == row.from:
			buttons.append(["Write back", func() -> void:
				_to = one[0]
				p.open("write_letter")])
			break
	OrderMail.buttons(p, row.key, buttons)                 # somebody orders something: src/trade
	buttons.append(["Back", p.open.bind("letters"), Color("8a6a5c")])
	_buttons(p, desk, buttons)
	var about := OrderMail.line(p.world, row.key)
	if about:
		_line(desk, about, Vector2(142, 450), 24, 420.0).modulate = Color("a8493a")
	var away := DrawingPage.throw_away(func() -> void:
		Post.drop(row.key)
		p.open("letters"))
	away.position = Vector2(784, 520)
	away.scale = Vector2.ONE * 0.8
	desk.add_child(away)


# ------------------------------------------------------------------ the pile

const ON_A_PAGE := 5
static var _back := 0            # pages back in the pile


## Left: what friends wrote, an envelope each, the newest first.
static func envelopes(book: BookPage) -> void:
	var p := book.panels
	book._write("Letters", Vector2(32, BookPage.TOP + 20), 40, BookPage.INK)
	var write_one := UiKit.button("Write one", Color("cf6f5a"))
	write_one.add_theme_font_size_override("font_size", 23)
	write_one.pressed.connect(p.open.bind("write_letter"))
	write_one.position = Vector2(290, BookPage.TOP + 26)
	book.add_child(write_one)
	var all := Post.mine().duplicate()
	all.reverse()
	var pages := maxi(1, ceili(all.size() / float(ON_A_PAGE)))
	_back = clampi(_back, 0, pages - 1)
	if all.is_empty():
		book._write("Letters from friends come here. Write one, and they may write back.", Vector2(32, BookPage.TOP + 190), 23, BookPage.SOFT, 370.0, 4).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in ON_A_PAGE:
		if _back * ON_A_PAGE + i >= all.size():
			break
		var one := Envelope.new()
		one.row = all[_back * ON_A_PAGE + i]
		one.position = Vector2(28, BookPage.TOP + 92.0 + i * 82.0)
		one.clicked.connect(func() -> void:
			_open = one.row.key
			p.open("read_letter"))
		book.add_child(one)
	for older: bool in [true, false]:
		if older and _back < pages - 1 or not older and _back > 0:
			var turn := UiKit.button("Older" if older else "Newer", Color("a08a78"))
			turn.add_theme_font_size_override("font_size", 18)
			turn.position = Vector2(340 if older else 28, BookPage.SIZE.y - 40)
			turn.pressed.connect(func() -> void:
				_back += 1 if older else -1
				p._show())
			book.add_child(turn)


## Right: the people out at sea, and what else came by gull or bottle.
static func islands(book: BookPage) -> void:
	var p := book.panels
	var half := BookPage.SIZE.x * 0.5
	var holder := VBoxContainer.new()
	holder.position = Vector2(half + 24, BookPage.TOP + 18)
	holder.size = Vector2(half - 38, BookPage.SIZE.y - BookPage.TOP - 32)
	book.add_child(holder)
	var list := p._list(holder)
	IsleLetters.fill(list, p.world.isles, p.id)
	FindData.fill_letters(list)
	for l: Node in list.get_children():
		if l is Label:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## One of them: the envelope, who it's from and how it begins. A drawing looks out of it.
class Envelope extends Control:
	signal clicked
	var row := {}
	var _over := false

	func _ready() -> void:
		size = Vector2(384, 76)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void:
			_over = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_over = false
			queue_redraw())

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			clicked.emit()

	func _draw() -> void:
		if _over:
			var glow := StyleBoxFlat.new()
			glow.bg_color = Color(1, 1, 1, 0.45)
			glow.set_corner_radius_all(8)
			draw_style_box(glow, Rect2(Vector2.ZERO, size))
		var lean := (float(String(row.key).hash() % 7) - 3.0) * 0.018
		draw_set_transform(Vector2(47, 40), lean)
		var ink := Color(BookPage.INK, 0.8)
		if int(row.pics) > 0:
			draw_rect(Rect2(-26, -37, 54, 30), Color("faf4e6"))
			draw_rect(Rect2(-22, -33, 46, 26), Color("8fb9cf"))
			draw_rect(Rect2(-26, -37, 54, 30), Color(BookPage.INK, 0.35), false, 1.2)
		draw_rect(Rect2(-35, -18, 74, 48), Color(0.24, 0.16, 0.09, 0.13))
		var paper := Color("fdf3d9") if not row.read else Color("eee2c6")
		draw_rect(Rect2(-37, -21, 74, 48), paper)
		draw_polyline(PackedVector2Array([Vector2(-37, 27), Vector2(-9, 3), Vector2(9, 3), Vector2(37, 27)]), Color(BookPage.INK, 0.3), 1.4, true)
		draw_colored_polygon(PackedVector2Array([Vector2(-37, -21), Vector2(37, -21), Vector2(0, 8)]), paper.darkened(0.05))
		draw_polyline(PackedVector2Array([Vector2(-37, -21), Vector2(0, 8), Vector2(37, -21)]), ink, 1.8, true)
		draw_rect(Rect2(-37, -21, 74, 48), ink, false, 2.0)
		if not row.read:
			draw_circle(Vector2(0, 5), 7.5, BookPage.RED, true, -1.0, true)
			draw_circle(Vector2(0, 5), 7.5, ink, false, 1.6, true)
		draw_set_transform(Vector2.ZERO)
		var day := "Day %d" % int(row.day)
		draw_string(UiKit.FONT, Vector2(100, 32), row.from, HORIZONTAL_ALIGNMENT_LEFT, 190, 25, BookPage.INK)
		draw_string(UiKit.FONT, Vector2(294, 32), day, HORIZONTAL_ALIGNMENT_RIGHT, 82, 18, BookPage.SOFT)
		var begins := String(row.text).replace("\n", " ")
		var cut := begins
		while cut.length() > 4 and UiKit.FONT.get_string_size(cut + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x > 274.0:
			cut = cut.left(cut.rfind(" ") if cut.rfind(" ") > 0 else cut.length() - 1)
		draw_string(UiKit.FONT, Vector2(100, 58), cut.rstrip(".,?") + "..." if cut != begins else cut, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, BookPage.SOFT)
