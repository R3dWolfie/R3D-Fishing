class_name StarView
extends Control
## What the telescope adds to the picture: its round edge, a glint on the rim towards the next
## star picture, a ring round the star in the middle, and the names stars have been given.

const LASTS := 7.0

var sky: StarSky
var _edge := ColorRect.new()
var _mat := ShaderMaterial.new()
var _title := ""
var _line := ""
var _count := ""
var _left := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat.shader = preload("res://shaders/telescope.gdshader")
	_edge.material = _mat
	_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.show_behind_parent = true
	_edge.hide()
	add_child(_edge)


## The name of what we've just found, under it for a while.
func tell(title: String, line: String, count: String) -> void:
	_title = title
	_line = line
	_count = count
	_left = LASTS


func _process(delta: float) -> void:
	_left = maxf(0.0, _left - delta)
	var much := sky._in
	_edge.visible = much > 0.01 and not Controls.clean
	if not _edge.visible:
		return
	_mat.set_shader_parameter("size", size)
	_mat.set_shader_parameter("much", smoothstep(0.0, 1.0, much))
	var glint := sky.glint
	_mat.set_shader_parameter("glint", Vector3(glint.x, -glint.y, minf(1.0, glint.length())))
	_mat.set_shader_parameter("night", clampf(sky.world.mood.star_glow * 0.5, 0.0, 1.0))


func _words(at: Vector2, words: String, big: int, color: Color, wide := 500.0) -> void:
	var from := at - Vector2(wide * 0.5, 0)
	draw_string_outline(UiKit.FONT, from, words, HORIZONTAL_ALIGNMENT_CENTER, wide, big, 7, Color(UiKit.INK, color.a))
	draw_string(UiKit.FONT, from, words, HORIZONTAL_ALIGNMENT_CENTER, wide, big, color)


func _draw() -> void:
	if Controls.clean or sky.world.me == null or not Net.active:
		return
	if _left > 0.0:
		var a := smoothstep(0.0, 0.8, _left) * smoothstep(LASTS, LASTS - 0.7, _left)
		_words(Vector2(size.x * 0.5, size.y * 0.165), _title, 34, Color(UiKit.GOLD, a))
		_words(Vector2(size.x * 0.5, size.y * 0.165 + 26.0), _line, 21, Color(UiKit.FOAM, a))
		_words(Vector2(size.x * 0.5, size.y * 0.165 + 48.0), _count, 17, Color(UiKit.FOAM, a * 0.85))
	if sky._in < 0.9 or not sky.night() or not sky.clear_sky():
		return
	var cam := sky.world.me.camera
	var turn := StarData.turn()
	var scale_ := size / Vector2(cam.get_viewport().get_visible_rect().size)
	var middle := size * 0.5
	var round_ := size.y * 0.44
	for star: int in sky.names:
		if star == sky.pointing or star >= StarData.named().size():
			continue
		var to: Vector3 = turn * (StarData.named()[star][0] as Vector3)
		if to.dot(-cam.global_basis.z) < 0.9:
			continue
		var at := cam.unproject_position(cam.global_position + to * StarData.FAR) * scale_
		if at.distance_to(middle) < round_ - 20.0:
			_words(at + Vector2(0, 25), sky.names[star].name, 17, Color(UiKit.FOAM, 0.85), 300.0)
	if sky.pointing >= 0:
		var to: Vector3 = turn * (StarData.named()[sky.pointing][0] as Vector3)
		var at := cam.unproject_position(cam.global_position + to * StarData.FAR) * scale_
		draw_arc(at, 17.0 + sin(Clock.now * 3.0), 0.0, TAU, 32, Color(UiKit.GOLD, 0.85), 2.0, true)
