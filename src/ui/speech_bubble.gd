class_name SpeechBubble
extends Control
## A speech bubble drawn with the menus, at full sharpness, over a head in the world.
## Drawn inside the pixelated 3D picture its small letters fell apart.

const WIDE := 330.0
const FAR := 30.0
const PAPER := Color("f6ebd3")
const RIM := Color("5f4b56")

static var _layer: CanvasLayer

var above: Node3D                 # the speaker; the bubble sits `lift` metres over it
var lift := 2.4
var text := "":
	set(value):
		text = value
		_show_words()
var whole := "":                  # the full page: the bubble takes its size from it at once
	set(value):
		if value != whole:
			whole = value
			_fit()

var _panel: PanelContainer
var _words: Label
var _tail: Control
var _blocked := false
var _look_left := 0.0


static func make(over: Node3D, height: float) -> SpeechBubble:
	if _layer == null or not is_instance_valid(_layer):
		_layer = CanvasLayer.new()
		_layer.layer = 3          # over the world, under windows and the pause screen
		_layer.name = "SpeechBubbles"
		over.get_tree().root.add_child(_layer)
	var b := SpeechBubble.new()
	b.above = over
	b.lift = height
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.visible = false
	_layer.add_child(b)
	return b


func _ready() -> void:
	_panel = PanelContainer.new()
	var paper := UiKit.box(PAPER, RIM, 9)
	paper.set_corner_radius_all(12)
	paper.content_margin_left = 14
	paper.content_margin_right = 14
	_panel.add_theme_stylebox_override("panel", paper)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_words = UiKit.label("", 21, UiKit.INK, false)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_words)
	_words.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_tail = Control.new()
	_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tail.draw.connect(func() -> void:
		var points := PackedVector2Array([Vector2(-11, -4), Vector2(11, -4), Vector2(0, 11)])
		_tail.draw_colored_polygon(points, PAPER)
		_tail.draw_polyline(PackedVector2Array([points[0], points[2], points[1]]), RIM, 4.0))
	add_child(_tail)
	_fit()


## As wide as the whole line needs, up to a few words a line, so it doesn't grow while they talk.
func _fit() -> void:
	if _words == null:
		return
	var font := _words.get_theme_font("font")
	var size := _words.get_theme_font_size("font_size")
	var wide := font.get_string_size(whole if whole else text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 6.0
	_words.custom_minimum_size.x = clampf(wide, 24.0, WIDE)
	_show_words()
	_panel.reset_size()


## The words said so far, in their final places.
func _show_words() -> void:
	if _words == null:
		return
	if whole and whole.begins_with(text):
		_words.text = whole
		_words.visible_characters = text.length()
	else:
		_words.text = text
		_words.visible_characters = -1


func _process(delta: float) -> void:
	if above == null or not is_instance_valid(above):
		queue_free()
		return
	if text.is_empty():
		return
	var camera := get_viewport().get_camera_3d() if above.get_viewport() == null else above.get_viewport().get_camera_3d()
	var at := above.global_position + Vector3.UP * lift
	var far := camera.global_position.distance_to(at) if camera != null else INF
	if camera == null or camera.is_position_behind(at) or far > FAR:
		modulate.a = 0.0
		return
	# A wall between us hides it, checked now and then.
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = 0.25
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, at, World.SOLID)
		_blocked = not above.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	modulate.a = 0.0 if _blocked else 1.0 - smoothstep(FAR - 6.0, FAR, far)
	var screen := camera.unproject_position(at)
	var spot := _layer.get_final_transform().affine_inverse() * screen
	var shrink := clampf(7.0 / maxf(far, 0.1), 0.62, 1.0)
	# Wrapped words only know their height after a layout, so the size follows every frame.
	_panel.size = _panel.get_combined_minimum_size()
	var box := _panel.size
	_panel.position = Vector2(-box.x * 0.5, -box.y - 9.0)
	_tail.position = Vector2(0, -12.0)
	scale = Vector2.ONE * shrink
	# Somebody right next to us: keep the bubble on the screen, under the top edge and the compass.
	spot.y = maxf(spot.y, (box.y + 18.0) * shrink + (56.0 if Settings.now.compass else 0.0))
	position = spot.round()
