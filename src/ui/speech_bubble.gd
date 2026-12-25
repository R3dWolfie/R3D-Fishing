class_name SpeechBubble
extends Control
## A speech bubble drawn with the menus, at full sharpness, over a head in the world.
## Drawn inside the pixelated 3D picture its small letters fell apart.

const WIDE := 330.0
const FAR := 30.0
const PAPER := Color("f6ebd3")
const RIM := Color("5f4b56")

const EDGE := 8.0

static var _layer: CanvasLayer
static var taken: Array[Rect2] = []       # the money and the day, the lines on the right: text over text is no use to anybody

var above: Node3D                 # the speaker; the bubble sits `lift` metres over it
var lift := 2.4
var text := "":
	set(value):
		if text.is_empty() and not value.is_empty():
			_began = Time.get_ticks_msec()
			_up = 0.0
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
var _began := 0                   # who spoke first keeps the place over their head
var _up := 0.0                    # and whoever talks into it goes above, this far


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
		var points := PackedVector2Array([Vector2(-11, -4), Vector2(11, -4), Vector2(0, 11.0 + _up / maxf(scale.y, 0.1))])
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
	_words.size = Vector2(_words.custom_minimum_size.x, 0)        # or its first picture is a tall empty box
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
	scale = Vector2.ONE * shrink
	# Somebody right next to us: keep the bubble on the screen, under the top edge and the compass.
	var top := (box.y + 18.0) * shrink + (56.0 if Settings.now.compass else 0.0)
	spot.y = maxf(spot.y, top)
	# And not over its sides, or over the money and the day. The tail still points at whoever talks.
	var wide := get_viewport_rect().size.x
	var half := box.x * 0.5 * shrink
	var head := spot.x
	if head < -80.0 or head > wide + 80.0:
		modulate.a = 0.0
		return
	spot.x = clampf(spot.x, minf(half + EDGE, wide * 0.5), maxf(wide - half - EDGE, wide * 0.5))
	spot.x += _off_the_hud(Rect2(spot + _panel.position * shrink, box * shrink), wide)
	var up := minf(_make_room(Rect2(spot + _panel.position * shrink, box * shrink)), spot.y - top)
	spot.x += _step_aside(Rect2(spot + _panel.position * shrink - Vector2(0, up), box * shrink), wide)
	if absf(up - _up) > 0.5:
		_up = lerpf(_up, up, 1.0 - exp(-14.0 * delta))
		_tail.queue_redraw()
	z_index = clampi(roundi((spot.y - _up) / 6.0) - 160, -160, 0)      # its tail runs down behind the ones below it
	_tail.position = Vector2(clampf((head - spot.x) / shrink, 22.0 - box.x * 0.5, box.x * 0.5 - 22.0) if box.x > 44.0 else 0.0, -12.0)
	position = (spot - Vector2(0, _up)).round()


## Where the bubbles of those who spoke before are.
func _before_us() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for other: Node in _layer.get_children():
		if other == self or not other is SpeechBubble or not other.visible or other.text.is_empty() or other.modulate.a < 0.05 \
				or other._began > _began or other._began == _began and other.get_index() > get_index():
			continue
		out.append(Rect2(other.position + other._panel.position * other.scale, other._panel.size * other.scale).grow(3.0))
	return out


## What stands in the corners stays readable: to its right on the left side, to its left on the right side.
func _off_the_hud(mine: Rect2, wide: float) -> float:
	var by := 0.0
	for r: Rect2 in taken:
		var here := Rect2(mine.position + Vector2(by, 0), mine.size)
		if r.intersects(here):
			by += r.end.x + EDGE - here.position.x if r.get_center().x < wide * 0.5 else r.position.x - EDGE - here.end.x
	return by


## Right under the top edge there's no way up: then to the side of whoever is there, the nearer side
## first, as long as that isn't off the screen or over the corners.
func _step_aside(mine: Rect2, wide: float) -> float:
	var over := _before_us().filter(func(r: Rect2) -> bool: return r.intersects(mine))
	if over.is_empty():
		return 0.0
	var all: Rect2 = over.reduce(func(sum: Rect2, r: Rect2) -> Rect2: return sum.merge(r), over[0])
	var ways := [all.end.x - mine.position.x + 2.0, all.position.x - mine.end.x - 2.0]
	ways.sort_custom(func(a: float, b: float) -> bool: return absf(a) < absf(b))
	for by: float in ways:
		var there := Rect2(mine.position + Vector2(by, 0), mine.size)
		if there.position.x >= EDGE and there.end.x <= wide - EDGE and not taken.any(func(r: Rect2) -> bool: return r.intersects(there)):
			return by
	return 0.0


## How far up this bubble has to go so that it covers nobody who spoke before.
func _make_room(mine: Rect2) -> float:
	var up := 0.0
	var others := _before_us()
	for again in 3:
		var moved := false
		for theirs: Rect2 in others:
			var here := Rect2(mine.position - Vector2(0, up), mine.size)
			if here.intersects(theirs):
				up += here.end.y - theirs.position.y + 2.0
				moved = true
		if not moved:
			break
	return up

