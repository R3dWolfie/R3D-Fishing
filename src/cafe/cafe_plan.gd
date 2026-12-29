class_name CafePlan
extends Control
## The restaurant from straight above, without its roof: click a square of floor and guests may sit
## there, click it again and it's yours. Opened with R at the sign.

const KIND := "cafe_plan"
const WIDE := 832.0
const TALL := 372.0
const CLOSE := 9.0                    # metres from top to bottom, all the way in
const FAR := 38.0
const HEAD := 2.2                     # the eye is this far over the floor. What's above it isn't drawn
const YES := Color("ffd66b")
const INK := Color("3a2f4a")

var cafe: Cafe
var id := 0
var level := 0
var middle := Vector2.ZERO
var tall := 19.0                      # metres from top to bottom now
var _cam := Camera3D.new()
var _view := SubViewport.new()
var _painting := 0                    # 1 adds squares, -1 takes them away
var _pulling := false
var _over := Vector3i(0, 99, 0)
var _mine := {}                       # what we painted, until the host has it too
var _unsent := false
var _since := 0.0                     # since we last sent it
var _count: Label


static func fill(panels: Panels) -> void:
	var cafe_ := panels.world.cafe
	var sign_: Base.Piece = panels.world.base.pieces.get(panels.id)
	if sign_ == null or cafe_.site(panels.id) == null:
		panels.close()
		return
	var col := panels._window("Where guests may sit")
	var plan := CafePlan.new()
	plan.cafe = cafe_
	plan.id = panels.id
	plan.level = CafeSite.square(sign_.pos).y
	plan.middle = Vector2(sign_.pos.x, sign_.pos.z)
	plan.custom_minimum_size = Vector2(WIDE, TALL)
	plan.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(plan)
	var row := UiKit.row(col)
	plan._count = UiKit.label("", 24, UiKit.INK, false)
	plan._count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(plan._count)
	for one: Array in [["Floor up", func() -> void: plan.climb(1)], ["Floor down", func() -> void: plan.climb(-1)],
			["Just this room", func() -> void: plan.start_over()]]:
		var b := UiKit.button(one[0], UiKit.SEA)
		b.pressed.connect(one[1])
		row.add_child(b)
	panels._tell("Click squares to add them or take them away. Wheel: closer. Right button: move the picture")


func _ready() -> void:
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_view.size = Vector2i(int(WIDE), int(TALL)) / 2 if Settings.now.pixels > 0 else Vector2i(int(WIDE), int(TALL))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.audio_listener_enable_3d = false
	_view.world_3d = cafe.get_viewport().find_world_3d()
	add_child(_view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("6fb7bd")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff6ea")
	env.ambient_light_energy = 0.75
	var own := cafe.world.me.camera
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.environment = env
	_cam.cull_mask = own.cull_mask & ~RodModel.HELD_LAYER
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.near = 0.02
	_cam.far = 14.0
	_view.add_child(_cam)
	_cam.make_current()
	_place()


func _place() -> void:
	_cam.size = tall
	_cam.look_at_from_position(Vector3(middle.x, Pieces.level_y(level) + HEAD, middle.y), Vector3(middle.x, Pieces.level_y(level), middle.y), Vector3.FORWARD)


func climb(by: int) -> void:
	var at := cafe.sign_at(id)
	if at.is_finite() and absf(Pieces.level_y(level + by) - at.y) <= CafeData.HIGH:
		level += by
		_place()


func start_over() -> void:
	_mine.clear()
	_unsent = false
	cafe.ask(id, "tiles", {"cells": []})


func to_screen(x: float, z: float) -> Vector2:
	return size * 0.5 + (Vector2(x, z) - middle) * size.y / tall


func cell_under(at: Vector2) -> Vector3i:
	var there := (at - size * 0.5) * tall / size.y + middle
	return Vector3i(roundi(there.x / Pieces.CELL), level, roundi(there.y / Pieces.CELL))


func _cells() -> Dictionary:
	var sign_: Base.Piece = cafe.world.base.pieces.get(id)
	if sign_ == null:
		return {}
	return cafe.area(sign_) if _mine.is_empty() else _mine


func _exit_tree() -> void:
	if _unsent and Net.active:
		cafe.ask(id, "tiles", {"cells": _mine.keys()})


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_painting = 0
				if event.pressed:
					_painting = -1 if _cells().has(cell_under(event.position)) else 1
					_brush(cell_under(event.position))
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_pulling = event.pressed
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					tall = clampf(tall * (0.88 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.14), CLOSE, FAR)
					_place()
		accept_event()
	elif event is InputEventMouseMotion:
		_over = cell_under(event.position)
		if _painting != 0:
			_brush(_over)
		elif _pulling:
			var at := cafe.sign_at(id)
			middle -= event.relative * tall / size.y
			middle = middle.clamp(Vector2(at.x, at.z) - Vector2.ONE * CafeData.REACH, Vector2(at.x, at.z) + Vector2.ONE * CafeData.REACH)
			_place()
		accept_event()


func _brush(c: Vector3i) -> void:
	var on := _painting > 0
	var cells := _cells()
	if cells.has(c) == on or not on and cells.size() <= 1 or on and (cells.size() >= CafeData.TILES or not CafeSite.paintable(c, cafe.sign_at(id))):
		return
	_mine = cells.duplicate()
	if on:
		_mine[c] = true
	else:
		_mine.erase(c)
	_unsent = true
	Sfx.play("click", -12.0, 1.15 if on else 0.9)


func _process(delta: float) -> void:
	_since += delta
	if _unsent and _since > 0.2:            # a stroke of the brush goes in pieces, not square by square
		_unsent = false
		_since = 0.0
		cafe.ask(id, "tiles", {"cells": _mine.keys()})
	elif not _mine.is_empty() and not _unsent and _painting == 0 and _since > 1.5:
		_mine.clear()                       # from here on it's what the host says
	var s := cafe.site(id)
	if s != null and _count != null:
		var n := s.places.size()
		_count.text = "%d seat%s for guests" % [n, "" if n == 1 else "s"]
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(_view.get_texture(), Rect2(Vector2.ZERO, size), false)
	var cells := _cells()
	var one := Pieces.CELL * size.y / tall
	var half := Vector2.ONE * one * 0.5
	for c: Vector3i in cells:
		if c.y == level:
			draw_rect(Rect2(to_screen(c.x * 3.0, c.z * 3.0) - half, Vector2.ONE * one), Color(YES, 0.30))
	for c: Vector3i in cells:
		if c.y != level:
			continue
		var mid := to_screen(c.x * 3.0, c.z * 3.0)
		for d in 4:
			if not cells.has(c + Pieces.DIRS[d]):
				var dir := Vector2(Pieces.DIRS[d].x, Pieces.DIRS[d].z)
				var a := mid + dir * one * 0.5
				var along := Vector2(dir.y, dir.x) * one * 0.5
				draw_line(a - along, a + along, INK, 6.0)
				draw_line(a - along, a + along, YES, 3.0)
	if _over.y == level:
		draw_rect(Rect2(to_screen(_over.x * 3.0, _over.z * 3.0) - half, Vector2.ONE * one).grow(-2.0), Color(1, 1, 1, 0.8), false, 2.0)
	var s := cafe.site(id)
	if s != null:
		for row: Dictionary in s.places:
			if absf(row.plate.y - 0.8 - Pieces.level_y(level)) < CafeData.FLOOR:
				var at := to_screen(row.rest.x, row.rest.z)
				var r := clampf(one * 0.085, 5.0, 14.0)
				draw_circle(at, r + 2.0, INK)
				draw_circle(at, r, Color.WHITE)
				draw_circle(at, r * 0.55, YES)
	var sign_at := cafe.sign_at(id)
	if sign_at.is_finite() and CafeSite.square(sign_at).y == level:
		var words := "Sign"
		var font := UiKit.FONT
		var at := to_screen(sign_at.x, sign_at.z)
		var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_rect(Rect2(at + Vector2(-w * 0.5 - 6, -38), Vector2(w + 12, 26)), INK)
		draw_string(font, at + Vector2(-w * 0.5, -18), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, YES)
