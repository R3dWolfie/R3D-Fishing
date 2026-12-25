class_name CompanyPage
extends RefCounted
## The one window of a company: its name, and the paper its label is drawn on. A thick pencil, a pot of paint
## that fills, three stamps, and undo. Whatever one does, it can be taken back.

const KIND := "company"
const DOT := 16

enum { PENCIL, POT, STAMP }

static var _dots := PackedByteArray()
static var _name := ""
static var _of := 0                  # the sign it's about
static var _tool := PENCIL
static var _paint := 3
static var _stamp := 0
static var _back: Array[PackedByteArray] = []


static func begin(sign_id: int, code: String) -> void:
	_of = sign_id
	_back.clear()
	var r := Companies.row(code)
	_name = str(r.get("name", ""))
	_dots = (r.dots as PackedByteArray).duplicate() if not r.is_empty() else GoodsLabel.blank()


static func fill(p: Panels) -> void:
	if _of == 0 or not p.world.base.pieces.has(_of):
		p.close()
		return
	var trade := p.world.trade
	var ours := Companies.row(Companies.mine())
	var col := p._window("Your company")
	var top := UiKit.row(col, 10)
	var field := UiKit.field(_name, "What's it called?")
	Talk.watch(field)
	field.max_length = Companies.NAME_MOST
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.text_changed.connect(func(text: String) -> void: _name = text)
	top.add_child(field)
	var both := UiKit.row(col, 22)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var paper := Paper.new()
	paper.look = Save.look_of_me
	both.add_child(paper)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	both.add_child(right)
	var choices: Array = []
	var mark := func() -> void:
		for one: Choice in choices:
			one.on = one.asked.call()
			one.queue_redraw()
	var tools := UiKit.row(right, 8)
	for row: Array in [["Pencil", PENCIL, 0], ["Paint pot", POT, 0], ["Fish", STAMP, 0], ["Heart", STAMP, 1], ["You", STAMP, 2]]:
		var c := Choice.new()
		c.what = row[0]
		c.asked = func() -> bool: return _tool == row[1] and (_tool != STAMP or _stamp == row[2])
		c.pressed.connect(func() -> void:
			_tool = row[1]
			_stamp = row[2]
			Sfx.play("click", -8.0, 1.1)
			mark.call())
		tools.add_child(c)
		choices.append(c)
	var pots := GridContainer.new()
	pots.columns = 5
	pots.add_theme_constant_override("h_separation", 8)
	pots.add_theme_constant_override("v_separation", 8)
	right.add_child(pots)
	for i in range(1, GoodsLabel.PAINTS.size() + 1) + [0]:
		var c := Choice.new()
		c.paint = i
		c.asked = func() -> bool: return _paint == i
		c.pressed.connect(func() -> void:
			_paint = i
			if _tool == STAMP:
				_tool = PENCIL if i == 0 or _stamp == 2 else STAMP
			Sfx.play("click", -8.0, 0.9 + 0.04 * i)
			mark.call())
		pots.add_child(c)
		choices.append(c)
	mark.call()
	var undo := UiKit.row(right, 8)
	for row: Array in [["Undo", func() -> void:
			if not _back.is_empty():
				_dots = _back.pop_back()], ["New paper", func() -> void:
			keep()
			_dots = GoodsLabel.blank()]]:
		var b := UiKit.button(row[0], Color("8a6a5c"))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			row[1].call()
			paper.queue_redraw())
		undo.add_child(b)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(gap)
	var done := UiKit.button("Hang it up" if ours.is_empty() else "Change it", Color("cf6f5a"))
	done.pressed.connect(func() -> void:
		var why := Companies.why_not(_name, _dots)
		if why:
			p._tell(why)
			Sfx.play("tick", -4.0, 0.6)
			return
		trade.write(_of, Companies.clean(_name), _dots)
		p.close())
	right.add_child(done)
	if not ours.is_empty() and ours.members.size() > 1:
		var leave := UiKit.button("Leave this company", Color("8a6a5c"))
		leave.add_theme_font_size_override("font_size", 21)
		leave.pressed.connect(func() -> void:
			trade.base.ask(_of, "trade_leave")
			p.close())
		right.add_child(leave)
	p._tell("It goes on every jar and box you make")
	if _name.is_empty():
		field.grab_focus.call_deferred()


static func keep() -> void:
	_back.append(_dots.duplicate())
	if _back.size() > 40:
		_back.pop_front()


## Fills everything of one colour that hangs together, up to the edge of the paper.
static func pour(dots: PackedByteArray, x: int, y: int, paint: int) -> void:
	if not GoodsLabel.on_paper(x, y):
		return
	var was := GoodsLabel.dot(dots, x, y)
	if was == paint:
		return
	var todo: Array[Vector2i] = [Vector2i(x, y)]
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		if not GoodsLabel.on_paper(at.x, at.y) or GoodsLabel.dot(dots, at.x, at.y) != was:
			continue
		GoodsLabel.set_dot(dots, at.x, at.y, paint)
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			todo.append(at + d)


## A thick, round line from one place to the next.
static func line(dots: PackedByteArray, from: Vector2, to: Vector2, paint: int) -> void:
	var steps := maxi(1, ceili(from.distance_to(to) * 2.0))
	for i in steps + 1:
		var at := from.lerp(to, float(i) / steps)
		for y in range(floori(at.y - 1.6), ceili(at.y + 1.6)):
			for x in range(floori(at.x - 1.6), ceili(at.x + 1.6)):
				if Vector2(x + 0.5, y + 0.5).distance_to(at) <= 1.25:
					GoodsLabel.set_dot(dots, x, y, paint)


static func stamp(dots: PackedByteArray, at: Vector2i, which: int, paint: int, look: Dictionary) -> void:
	for one: Array in LabelStamps.dots(which, paint, look):
		GoodsLabel.set_dot(dots, at.x + int(one[0]), at.y + int(one[1]), one[2])


## The paper itself.
class Paper extends Control:
	var look := {}
	var _from := Vector2.INF
	var _over := Vector2.INF
	var _rubs := false

	func _init() -> void:
		custom_minimum_size = Vector2.ONE * (GoodsLabel.SIDE * DOT + 14)
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _dot_at(at: Vector2) -> Vector2:
		return (at - Vector2.ONE * 7.0) / DOT

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			accept_event()
			if not event.pressed:
				_from = Vector2.INF
				return
			var at := _dot_at(event.position)
			_rubs = event.button_index == MOUSE_BUTTON_RIGHT
			CompanyPage.keep()
			if _rubs or CompanyPage._tool == CompanyPage.PENCIL:
				_from = at
				CompanyPage.line(CompanyPage._dots, at, at, 0 if _rubs else CompanyPage._paint)
				Sfx.play("brush", -16.0, randf_range(1.2, 1.5))
			elif CompanyPage._tool == CompanyPage.POT:
				CompanyPage.pour(CompanyPage._dots, floori(at.x), floori(at.y), CompanyPage._paint)
				Sfx.play("goods_in", -9.0, 1.2)
			else:
				CompanyPage.stamp(CompanyPage._dots, Vector2i(at.floor()), CompanyPage._stamp, CompanyPage._paint, look)
				Sfx.play("goods_plomp", -9.0, 1.25)
			queue_redraw()
		elif event is InputEventMouseMotion:
			var at := _dot_at(event.position)
			_over = at
			if _from.is_finite() and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
				CompanyPage.line(CompanyPage._dots, _from, at, 0 if _rubs else CompanyPage._paint)
				_from = at
			queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT:
			_over = Vector2.INF
			queue_redraw()

	func _draw() -> void:
		var mid := size * 0.5
		var r := GoodsLabel.SIDE * DOT * 0.5
		draw_circle(mid + Vector2(3, 5), r + 7.0, Color(0, 0, 0, 0.16), true, -1.0, true)
		draw_circle(mid, r + 7.0, Color("e3cb9d"), true, -1.0, true)
		draw_circle(mid, r, GoodsLabel.PAPER, true, -1.0, true)
		for y in GoodsLabel.SIDE:
			for x in GoodsLabel.SIDE:
				var paint := GoodsLabel.dot(CompanyPage._dots, x, y) if GoodsLabel.on_paper(x, y) else 0
				if paint > 0:
					draw_rect(Rect2(Vector2(x, y) * DOT + mid - Vector2.ONE * r, Vector2.ONE * DOT), GoodsLabel.color(paint))
		draw_arc(mid, r + 3.0, 0.0, TAU, 72, Color("e3cb9d"), 9.0, true)
		draw_arc(mid, r + 8.0, 0.0, TAU, 72, UiKit.INK, 3.0, true)
		if not _over.is_finite() or _from.is_finite():
			return
		if CompanyPage._tool == CompanyPage.STAMP:
			for one: Array in LabelStamps.dots(CompanyPage._stamp, CompanyPage._paint, look):
				var at := Vector2i(_over.floor()) + Vector2i(one[0], one[1])
				if GoodsLabel.on_paper(at.x, at.y):
					draw_rect(Rect2(Vector2(at) * DOT + mid - Vector2.ONE * r, Vector2.ONE * DOT), Color(GoodsLabel.color(one[2]), 0.62))
		else:
			draw_circle(_over * DOT + mid - Vector2.ONE * r, DOT * 1.25, Color(GoodsLabel.color(CompanyPage._paint), 0.75), true, -1.0, true)
			draw_circle(_over * DOT + mid - Vector2.ONE * r, DOT * 1.25, UiKit.INK, false, 2.0, true)


## A pot of paint or a tool: a picture one clicks.
class Choice extends Control:
	signal pressed
	var what := ""
	var paint := -1
	var on := false
	var asked := Callable()
	var _hot := false

	func _init() -> void:
		custom_minimum_size = Vector2(70, 66)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void:
			_hot = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hot = false
			queue_redraw())

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			pressed.emit()

	func _draw() -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("fff6dc") if on else (Color("fdf3d9") if _hot else Color("ead9b0"))
		box.border_color = UiKit.GOLD if on else Color(UiKit.INK, 0.55)
		box.set_border_width_all(5 if on else 2)
		box.set_corner_radius_all(14)
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		var mid := size * 0.5
		if paint > 0:
			draw_circle(mid + Vector2(0, 2), 21.0, UiKit.INK, true, -1.0, true)
			draw_circle(mid + Vector2(0, 2), 18.0, GoodsLabel.color(paint), true, -1.0, true)
			draw_circle(mid + Vector2(-6, -5), 4.5, Color(1, 1, 1, 0.55), true, -1.0, true)
			return
		if paint == 0:
			draw_set_transform(mid, -0.5)
			draw_rect(Rect2(-20, -11, 40, 22), UiKit.INK)
			draw_rect(Rect2(-17, -8, 22, 16), Color("f08a9a"))
			draw_rect(Rect2(5, -8, 12, 16), Color("fbf3e4"))
			draw_set_transform(Vector2.ZERO)
			return
		match what:
			"Pencil":
				draw_set_transform(mid, 0.75)
				draw_rect(Rect2(-8, -25, 16, 40), UiKit.INK)
				draw_rect(Rect2(-5, -16, 10, 28), Color("fbd23c"))
				draw_rect(Rect2(-5, -22, 10, 7), Color("f08a9a"))
				draw_colored_polygon(PackedVector2Array([Vector2(-8, 14), Vector2(8, 14), Vector2(0, 28)]), UiKit.INK)
				draw_colored_polygon(PackedVector2Array([Vector2(-4, 13), Vector2(4, 13), Vector2(0, 20)]), Color("f3d6a4"))
				draw_set_transform(Vector2.ZERO)
			"Paint pot":
				draw_set_transform(mid + Vector2(-3, -2), -0.45)
				draw_rect(Rect2(-17, -14, 34, 32), UiKit.INK)
				draw_rect(Rect2(-14, -11, 28, 26), Color("b9c4cc"))
				draw_rect(Rect2(-14, -11, 28, 8), Color("e2412f"))
				draw_set_transform(Vector2.ZERO)
				draw_circle(mid + Vector2(-20, 14), 8.0, UiKit.INK, true, -1.0, true)
				draw_circle(mid + Vector2(-20, 14), 5.5, Color("e2412f"), true, -1.0, true)
			_:
				var which := LabelStamps.NAMES.find(what)
				var step := 3.2 if which == 2 else 3.7
				for one: Array in LabelStamps.dots(which, 3 if which == 1 else 7, Save.look_of_me):
					draw_rect(Rect2(mid + Vector2(one[0], one[1]) * step - Vector2(0, 0 if which != 2 else -2), Vector2.ONE * (step + 0.3)), GoodsLabel.color(one[2]))
