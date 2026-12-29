class_name FromAbove
extends Control
## A piece of the world from straight above, without its roofs: for painting where guests may sit
## (CafePlan) and for drawing a home before it's built (BlueprintPage). Wheel: closer, right button: move.

const CLOSE := 9.0                    # metres from top to bottom, all the way in
const HEAD := 2.2                     # the eye is this far over the floor. What's above it isn't drawn
const INK := Color("3a2f4a")

var world: World
var level := 0
var middle := Vector2.ZERO
var tall := 19.0                      # metres from top to bottom now
var far := 38.0
var over := Vector2(-1, -1)           # where the mouse is, off the picture when it's below zero
var _cam := Camera3D.new()
var _view := SubViewport.new()
var _down := false
var _pulling := false


## Puts itself into a window, that wide and high, over this spot of the world.
func open_in(col: Control, at: Vector3, wide: float, high: float) -> void:
	level = CafeSite.square(at).y
	middle = Vector2(at.x, at.z)
	custom_minimum_size = Vector2(wide, high)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(self)


func _ready() -> void:
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var full := Vector2i(custom_minimum_size)
	_view.size = full / 2 if Settings.now.pixels > 0 else full
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.audio_listener_enable_3d = false
	_view.world_3d = world.get_viewport().find_world_3d()
	add_child(_view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("6fb7bd")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff6ea")
	env.ambient_light_energy = 0.75
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.environment = env
	_cam.cull_mask = world.me.camera.cull_mask & ~RodModel.HELD_LAYER
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.near = 0.02
	_cam.far = 14.0
	_view.add_child(_cam)
	_cam.make_current()
	place()


func place() -> void:
	_cam.size = tall
	_cam.look_at_from_position(Vector3(middle.x, Pieces.level_y(level) + HEAD, middle.y), Vector3(middle.x, Pieces.level_y(level), middle.y), Vector3.FORWARD)


func climb(by: int) -> void:
	if _may(level + by):
		level += by
		place()


## Which storeys there are to see.
func _may(_storey: int) -> bool:
	return true


## Keeps the picture near something.
func _hold(at: Vector2) -> Vector2:
	return at


func _press(_at: Vector2) -> void:
	pass


func _drag(_at: Vector2) -> void:
	pass


func _let_go() -> void:
	pass


## One metre on the picture.
func metre() -> float:
	return size.y / tall


func to_screen(x: float, z: float) -> Vector2:
	return size * 0.5 + (Vector2(x, z) - middle) * metre()


func to_world(at: Vector2) -> Vector2:
	return (at - size * 0.5) / metre() + middle


func cell_under(at: Vector2) -> Vector3i:
	var there := to_world(at)
	return Vector3i(roundi(there.x / Pieces.CELL), level, roundi(there.y / Pieces.CELL))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		over = event.position
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_down = event.pressed
				if event.pressed:
					_press(event.position)
				else:
					_let_go()
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_pulling = event.pressed
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					var there := to_world(event.position)
					tall = clampf(tall * (0.88 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.14), CLOSE, far)
					middle = _hold(middle + there - to_world(event.position))       # what's under the mouse stays there
					place()
		accept_event()
	elif event is InputEventMouseMotion:
		over = event.position
		if _down:
			_drag(event.position)
		elif _pulling:
			middle = _hold(middle - event.relative / metre())
			place()
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		over = Vector2(-1, -1)


func _draw() -> void:
	draw_texture_rect(_view.get_texture(), Rect2(Vector2.ZERO, size), false)


## The rectangle of a square of floor on the picture.
func square_rect(c: Vector3i) -> Rect2:
	var one := Pieces.CELL * metre()
	return Rect2(to_screen(c.x * Pieces.CELL, c.z * Pieces.CELL) - Vector2.ONE * one * 0.5, Vector2.ONE * one)
