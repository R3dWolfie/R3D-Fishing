extends "res://tests/trailer/shots/s13.gd"
## The same bay, the camera a little higher, and the name.

var page: CanvasLayer


func _init() -> void:
	super()
	seconds = 5.0
	still = 2.2
	path = [[0.0, Vector3(33.0, 9.0, -77.0), Vector3(-16.0, 5.0, -45.0), 46.0], [5.0, Vector3(34.0, 10.0, -78.0), Vector3(-20.0, 15.0, -45.0), 48.0]]


func build() -> void:
	await super()
	world.goal._apply([true, true, true, true], true)
	page = CanvasLayer.new()
	page.layer = 50
	s.add_child(page)
	_line("R3D Fishing", 168, 96)
	_line("With friends.", 50, 278)


func _line(words: String, size: int, top: int) -> void:
	var l := Label.new()
	l.text = words
	l.add_theme_font_override("font", UiKit.FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("fff3d6"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, top)
	l.size = Vector2(1280, size)
	page.add_child(l)


func play(t: float, _delta: float) -> void:
	if t == 0.0:
		afloat()
	for l: Control in page.get_children():
		l.modulate.a = smoothstep(0.6, 1.8, t)
