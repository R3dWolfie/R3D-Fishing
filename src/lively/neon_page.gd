class_name NeonPage
extends RefCounted
## The one window of a neon sign: a dark board, six colours that glow, a rubber and undo.

const KIND := "neon"
const DOT := 25

static var _dots := PackedByteArray()
static var _of := 0
static var _paint := 1
static var _back: Array[PackedByteArray] = []


static func begin(p: Base.Piece) -> void:
	_of = p.id
	_back.clear()
	var dots: Variant = p.data.get("neon")
	_dots = (dots as PackedByteArray).duplicate() if NeonSign.fits(dots) and NeonSign.shows(str(p.data.get("by", ""))) else NeonSign.blank()


static func fill(p: Panels) -> void:
	if not p.world.base.pieces.has(_of):
		p.close()
		return
	var col := p._window("Your neon sign")
	var both := UiKit.row(col, 18)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var board := Board.new()
	both.add_child(board)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	both.add_child(right)
	var pots := GridContainer.new()
	pots.columns = 2
	pots.add_theme_constant_override("h_separation", 8)
	pots.add_theme_constant_override("v_separation", 8)
	right.add_child(pots)
	var choices: Array = []
	for i in range(1, NeonSign.PAINTS.size() + 1) + [0]:
		var c := Tube.new()
		c.paint = i
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.pressed.connect(func() -> void:
			_paint = i
			Sfx.play("click", -8.0, 0.9 + 0.05 * i)
			for one: Tube in choices:
				one.queue_redraw())
		pots.add_child(c)
		choices.append(c)
	var undo := UiKit.button("Undo", Color("8a6a5c"))
	undo.pressed.connect(func() -> void:
		if not _back.is_empty():
			_dots = _back.pop_back()
			board.queue_redraw())
	right.add_child(undo)
	var clean := UiKit.button("Wipe it", Color("8a6a5c"))
	clean.pressed.connect(func() -> void:
		keep()
		_dots = NeonSign.blank()
		board.queue_redraw())
	right.add_child(clean)
	var done := UiKit.button("Light it", Color("cf6f5a"))
	done.pressed.connect(func() -> void:
		if NeonSign.empty(_dots):
			p._tell("Draw something first. One line will do")
			Sfx.play("tick", -4.0, 0.6)
			return
		p.world.cafe.lively.ask(_of, "neon", _dots)
		p.close())
	right.add_child(done)
	p._tell("Draw with the left button, rub out with the right one")


static func keep() -> void:
	_back.append(_dots.duplicate())
	if _back.size() > 40:
		_back.pop_front()


class Board extends Control:
	var _from := Vector2i(-99, -99)
	var _rubs := false
	var _over := Vector2i(-99, -99)

	func _init() -> void:
		custom_minimum_size = Vector2(NeonSign.WIDE, NeonSign.HIGH) * DOT + Vector2.ONE * 24.0
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _dot_at(at: Vector2) -> Vector2i:
		return Vector2i(((at - Vector2.ONE * 12.0) / DOT).floor())

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			accept_event()
			if not event.pressed:
				_from = Vector2i(-99, -99)
				return
			_rubs = event.button_index == MOUSE_BUTTON_RIGHT
			NeonPage.keep()
			_from = _dot_at(event.position)
			NeonSign.line(NeonPage._dots, _from, _from, 0 if _rubs else NeonPage._paint)
			Sfx.play("squeak", -24.0, randf_range(1.5, 1.8))
			queue_redraw()
		elif event is InputEventMouseMotion:
			var at := _dot_at(event.position)
			if _from.x > -90 and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT) and at != _from:
				NeonSign.line(NeonPage._dots, _from, at, 0 if _rubs else NeonPage._paint)
				_from = at
			_over = at
			queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT:
			_over = Vector2i(-99, -99)
			queue_redraw()

	func _mid(x: int, y: int) -> Vector2:
		return Vector2(x + 0.5, y + 0.5) * DOT + Vector2.ONE * 12.0

	func _draw() -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = NeonLooks.BOARD
		box.border_color = NeonLooks.EDGE
		box.set_border_width_all(8)
		box.set_corner_radius_all(34)
		draw_style_box(box, Rect2(Vector2.ZERO, custom_minimum_size))
		for y in NeonSign.HIGH:
			for x in NeonSign.WIDE:
				draw_circle(_mid(x, y), 1.6, Color(1, 1, 1, 0.13), true, -1.0, true)
		# First the glow, then the tubes with a pale heart.
		for row: Array in [[19.0, 0.20, 0.0], [10.0, 1.0, 0.0], [4.0, 0.9, 0.65]]:
			for y in NeonSign.HIGH:
				for x in NeonSign.WIDE:
					var paint := NeonSign.dot(NeonPage._dots, x, y)
					if paint == 0:
						continue
					var col: Color = NeonSign.PAINTS[paint - 1].lerp(Color.WHITE, row[2])
					col.a = row[1]
					if row[1] < 0.5:
						for far: float in [23.0, 17.0, 11.0]:
							draw_circle(_mid(x, y), far, Color(col, 0.045), true, -1.0, true)
						continue
					for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
						if NeonSign.dot(NeonPage._dots, x + d.x, y + d.y) != paint or d.x != 0 and d.y != 0 and (NeonSign.dot(NeonPage._dots, x + d.x, y) == paint or NeonSign.dot(NeonPage._dots, x, y + d.y) == paint):
							continue
						draw_line(_mid(x, y), _mid(x + d.x, y + d.y), col, row[0], true)
					draw_circle(_mid(x, y), row[0] * 0.5, col, true, -1.0, true)
		if NeonSign.inside(_over.x, _over.y) and _from.x < -90:
			draw_circle(_mid(_over.x, _over.y), 8.0, Color(NeonSign.PAINTS[NeonPage._paint - 1] if NeonPage._paint > 0 else Color.WHITE, 0.6), NeonPage._paint > 0, -1.0 if NeonPage._paint > 0 else 2.0, true)


## A tube of one colour, or the rubber.
class Tube extends Control:
	signal pressed
	var paint := 0

	func _init() -> void:
		custom_minimum_size = Vector2(74, 50)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			pressed.emit()

	func _draw() -> void:
		var on := NeonPage._paint == paint
		var box := StyleBoxFlat.new()
		box.bg_color = NeonLooks.BOARD if paint > 0 else Color("ead9b0")
		box.border_color = UiKit.GOLD if on else Color(UiKit.INK, 0.55)
		box.set_border_width_all(5 if on else 2)
		box.set_corner_radius_all(14)
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		var mid := size * 0.5
		if paint == 0:
			draw_set_transform(mid, -0.35)
			draw_rect(Rect2(-21, -11, 42, 22), UiKit.INK)
			draw_rect(Rect2(-18, -8, 23, 16), Color("f08a9a"))
			draw_rect(Rect2(5, -8, 13, 16), Color("fbf3e4"))
			draw_set_transform(Vector2.ZERO)
			return
		var col: Color = NeonSign.PAINTS[paint - 1]
		for row: Array in [[20.0, Color(col, 0.22)], [10.0, col], [4.0, col.lerp(Color.WHITE, 0.65)]]:
			var arm := size.x * 0.24
			draw_line(mid - Vector2(arm, 0), mid + Vector2(arm, 0), row[1], row[0], true)
			for s: float in [-1.0, 1.0]:
				draw_circle(mid + Vector2(arm * s, 0), row[0] * 0.5, row[1], true, -1.0, true)
