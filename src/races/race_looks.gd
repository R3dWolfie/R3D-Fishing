class_name RaceLooks

const WALNUT := Color("754c3c")
const HONEY := Color("d89864")
const CREAM := Color("f5d9a7")
const PAGE := Color("f8e3b9")
const INK := Color("423035")
const TEAL := Color("508e83")
const CORAL := Color("ec886a")
const MINT := Color("b7ffe2")
const GOLD := Color("ffc26c")
const RIBBON_COLORS := [Color("eca74f"), Color("99b8c5"), Color("d0a2ae")]
const SUN_LAMP := Color("ffe4a5")
const FONT := preload("res://assets/fonts/Jersey15.ttf")

static var _models := {}
static var _materials := {}


static func mesh(root: Node3D, model: Mesh, mat: Material = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = model
	if mat == null:
		if not _materials.has("paint"):
			_materials.paint = Scenery.material()
		mat = _materials.paint
	m.material_override = mat
	m.extra_cull_margin = 0.5
	root.add_child(m)
	return m


static func text(root: Node3D, at: Vector3, pixel: float, color := INK, size := 40) -> Label3D:
	var l := Label3D.new()
	l.font = FONT
	l.font_size = size
	l.position = at
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 0
	l.line_spacing = 0.0
	l.double_sided = false
	root.add_child(l)
	return l


static func fit_lines(label: Label3D, width: float, size: int) -> void:
	var widest := 0.001
	for line: String in label.text.split("\n"):
		var text_width := FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		widest = maxf(widest, text_width * label.pixel_size)
	label.font_size = maxi(1, mini(size, floori(size * width / widest)))


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		"race_buoy":
			_buoy(k)
			_flag(k)
		"start_bell":
			_bell(k, true)
			_bronze(k, Vector3(0, 2.0, -0.14))
		"trophy_shelf": _shelf(k)
		"race_cup": _cup(k)
		_:
			var color := RacePieces.RIBBONS.find(kind)
			if color < 0:
				return false
			_ribbon(k, RIBBON_COLORS[color], Vector3.ZERO)
	return true


static func _model(key: String, make: Callable) -> ArrayMesh:
	if not _models.has(key):
		var k := MeshKit.new()
		make.call(k)
		_models[key] = k.commit()
	return _models[key]


static func _float_mat(floating: bool, flag: bool, lamp: bool) -> ShaderMaterial:
	var key := Vector3i(int(floating), int(flag), int(lamp))
	if not _materials.has(key):
		var shader := ShaderMaterial.new()
		shader.shader = preload("res://src/races/race_float.gdshader")
		shader.set_shader_parameter("floating", float(floating))
		shader.set_shader_parameter("flag", float(flag))
		shader.set_shader_parameter("lamp", float(lamp))
		_materials[key] = shader
	return _materials[key]


static func _shimmer() -> ShaderMaterial:
	if not _materials.has("light"):
		var shader := ShaderMaterial.new()
		shader.shader = preload("res://src/races/race_lights.gdshader")
		_materials["light"] = shader
	return _materials.light


static func _buoy(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.07, 0), Vector3(0.55, 0.34, 0.53), TEAL, 8, 16, 0, null, WALNUT)
	k.blob(Vector3(0, 0.18, 0), Vector3(0.53, 0.14, 0.51), CREAM, 6, 14)
	k.blob(Vector3(0, 0.29, 0), Vector3(0.43, 0.19, 0.42), CORAL, 7, 14)
	k.rod(Vector3(0, 0.40, 0), Vector3(0, 1.22, 0), 0.05, 0.036, 8, WALNUT)
	k.blob(Vector3(0, 1.18, 0), Vector3(0.10, 0.08, 0.10), HONEY, 5, 8)
	k.blob(Vector3(0, 0.71, 0.09), Vector3(0.17, 0.17, 0.07), WALNUT, 7, 12)
	for side: float in [-1.0, 1.0]:
		oval(k, Vector2(0, 0.71), Vector2(0.142, 0.142), side * 0.08, side * 0.178, CREAM)
	for i in 10:
		var a := i * TAU / 10.0
		k.blob(Vector3(cos(a) * 0.501, 0.14, sin(a) * 0.482), Vector3.ONE * 0.044, HONEY, 4, 7)


static func _flag(k: MeshKit) -> void:
	var a := Vector3(0.015, 1.14, -0.015)
	var b := Vector3(0.015, 0.89, -0.015)
	var mid := Vector3(0.27, 1.04, 0.01)
	var tip := Vector3(0.52, 1.0, -0.015)
	k.fin(a, mid, b, CORAL)
	k.fin(a, tip, mid, CORAL.lightened(0.08))
	k.fin(b, mid, tip, CORAL.darkened(0.06))
	k.rod(a.lerp(b, 0.2), a.lerp(tip, 0.50), 0.013, 0.011, 6, CREAM)


static func buoy(root: Node3D, underwater: bool) -> Label3D:
	if underwater:
		var k := MeshKit.new()
		k.blob(Vector3.ZERO, Vector3(0.23, 0.32, 0.19), TEAL.darkened(0.25), 8, 14)
		for i in 10:
			var a := i * TAU / 10.0
			k.blob(Vector3(cos(a) * 0.30, sin(a) * 0.36, 0), Vector3.ONE * 0.065, MINT, 5, 8)
		mesh(root, k.commit(), _float_mat(false, true, true))
		var n := text(root, Vector3(0, 0.47, 0), 0.008, PAGE, 29)
		n.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		return n
	mesh(root, _model("buoy", _buoy), _float_mat(true, false, false))
	mesh(root, _model("flag", _flag), _float_mat(true, true, false))
	mesh(root, _model("buoy_lamp", func(k: MeshKit) -> void:
		k.blob(Vector3(0, 1.28, 0), Vector3(0.077, 0.086, 0.077), SUN_LAMP, 6, 10)), _float_mat(true, false, true))
	var rear := text(root, Vector3(0, 0.71, -0.178 - ON), 0.0066, INK, 33)
	rear.name = "RearNumber"
	rear.rotation.y = PI
	return text(root, Vector3(0, 0.71, 0.178 + ON), 0.0066, INK, 33)


static func write_number(label: Label3D, value: String) -> void:
	label.text = value
	var rear := label.get_parent().get_node_or_null("RearNumber") as Label3D
	if rear != null:
		rear.text = value


static func _bell(k: MeshKit, floating: bool) -> void:
	if floating:
		k.blob(Vector3(0, 0.03, 0), Vector3(0.92, 0.25, 0.8), TEAL, 8, 24)
		k.blob(Vector3(0, 0.17, 0), Vector3(0.90, 0.12, 0.77), HONEY, 6, 24)
		k.blob(Vector3(0, 0.22, 0), Vector3(0.80, 0.09, 0.66), CREAM, 6, 20)
	else:
		for side: float in [-1.0, 1.0]:
			k.blob(Vector3(side * 0.62, 0.09, 0), Vector3(0.24, 0.13, 0.31), HONEY, 6, 12)
	for side: float in [-1.0, 1.0]:
		k.rod(Vector3(side * 0.70, 0.14, -0.14), Vector3(side * 0.58, 2.10, -0.14), 0.088, 0.063, 10, WALNUT)
		k.blob(Vector3(side * 0.58, 2.07, -0.14), Vector3(0.10, 0.10, 0.097), CREAM, 6, 10)
	k.rod(Vector3(-0.61, 2.12, -0.14), Vector3(0.61, 2.12, -0.14), 0.078, 0.078, 12, HONEY)
	k.blob(Vector3(0, 2.14, -0.14), Vector3(0.29, 0.10, 0.12), HONEY, 6, 14)
	k.rod(Vector3(0, 2.11, -0.14), Vector3(0, 1.99, -0.14), 0.05, 0.06, 10, WALNUT)


static func _bronze(k: MeshKit, at := Vector3.ZERO) -> void:
	k.blob(at + Vector3(0, -0.14, 0), Vector3(0.245, 0.21, 0.24), GOLD, 9, 18, 0, null, HONEY)
	k.rod(at + Vector3(0, -0.33, 0), at + Vector3(0, -0.24, 0), 0.281, 0.224, 20, GOLD)
	k.blob(at + Vector3(0, -0.332, 0), Vector3(0.244, 0.026, 0.236), WALNUT, 6, 16)
	k.blob(at + Vector3(0, -0.40, 0), Vector3.ONE * 0.066, HONEY, 6, 10)
	k.rod(at + Vector3(0, -0.38, 0), at + Vector3(0.22, -0.85, 0.02), 0.022, 0.019, 6, CREAM)
	k.blob(at + Vector3(0.22, -0.86, 0.02), Vector3.ONE * 0.059, CREAM, 6, 10)


static func _tablet(k: MeshKit, center: Vector3, radius: Vector2, thick: float, color: Color, face: Color) -> void:
	var prev := Vector3.ZERO
	var prev_inner := Vector3.ZERO
	for i in 33:
		var a := i * TAU / 32.0
		var x := signf(cos(a)) * sqrt(absf(cos(a))) * radius.x
		var y := signf(sin(a)) * sqrt(absf(sin(a))) * radius.y
		var edge := center + Vector3(x, y, 0)
		var inner := center + Vector3(x * 0.96, y * 0.93, thick)
		if i > 0:
			k.quad_out(prev, edge, inner, prev_inner, color, center)
			k.tri_out(center + Vector3.BACK * thick, prev_inner, inner, face, center)
			k.tri_out(center + Vector3.FORWARD * 0.075, edge, prev, color.darkened(0.10), center)
		prev = edge
		prev_inner = inner


static func bell(root: Node3D, floating: bool) -> Label3D:
	var model := _model("bell_float" if floating else "bell_pier", func(k: MeshKit) -> void: _bell(k, floating))
	mesh(root, model, _float_mat(floating, false, false))
	var clapper := mesh(root, _model("bronze", _bronze), _float_mat(floating, false, false))
	clapper.position = Vector3(0, 2.0, -0.14)
	clapper.name = "Bronze"
	var plaque := _model("times", func(k: MeshKit) -> void:
		_tablet(k, Vector3(0, 0.83, 0.39), Vector2(1.23, 0.65), 0.11, WALNUT, CREAM)
		_tablet(k, Vector3(0, 0.83, 0.502), Vector2(1.17, 0.59), 0.02, HONEY, PAGE)
		for x: float in [-1.08, 1.08]:
			for y: float in [0.45, 1.20]:
				k.blob(Vector3(x, y, 0.532), Vector3.ONE * 0.027, HONEY, 5, 8))
	mesh(root, plaque)
	var title := text(root, Vector3(0, 1.25, 0.533), 0.0049, INK, 34)
	for i in 5:
		var column := text(root, Vector3((i - 2.0) * 0.44, 1.10, 0.533), 0.00251, INK, 28)
		column.name = "Times%d" % i
		column.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return title


## How far the paint lies on the wood. Words further off hang in the air as soon as you stand beside them.
const ON := 0.005
const NOTICE_FACE := 0.185


## An oval board whose face is really flat, at `front`, with a soft edge. On a round one
## the words are only right in the middle. `corners` under 1 makes it squarer.
static func oval(k: MeshKit, at: Vector2, half: Vector2, back: float, front: float, color: Color, corners := 1.0, steps := 40, round_edge := true) -> void:
	var inside := Vector3(at.x, at.y, (back + front) * 0.5)
	var way := signf(front - back)
	var soft := minf(0.035, absf(front - back) * 0.6)
	var ring := func(i: int, less: float, z: float) -> Vector3:
		var a := TAU * i / float(steps)
		var out := Vector2(signf(cos(a)) * pow(absf(cos(a)), corners), signf(sin(a)) * pow(absf(sin(a)), corners))
		return Vector3(at.x + out.x * (half.x - less), at.y + out.y * (half.y - less), z)
	var rows: Array = [[soft, front], [soft * 0.3, front - way * soft * 0.3], [0.0, front - way * soft], [0.0, back]] if round_edge else [[0.0, front], [0.0, back]]
	for i in steps:
		k.tri_out(Vector3(at.x, at.y, front), ring.call(i, rows[0][0], front), ring.call(i + 1, rows[0][0], front), color, inside)
		for n in rows.size() - 1:
			k.quad_out(ring.call(i, rows[n][0], rows[n][1]), ring.call(i + 1, rows[n][0], rows[n][1]), ring.call(i + 1, rows[n + 1][0], rows[n + 1][1]), ring.call(i, rows[n + 1][0], rows[n + 1][1]), color, inside)


## A little board with a name on it, for boats: `at` is the middle of its face, looking out along its z.
static func name_board(root: Node3D, at: Transform3D, size: Vector2, thick: float, font_size: int) -> Label3D:
	var holder := Node3D.new()
	holder.transform = at
	root.add_child(holder)
	mesh(holder, _model("name_board %v %.2f" % [size, thick], func(k: MeshKit) -> void:
		oval(k, Vector2.ZERO, size * 0.5 + Vector2.ONE * 0.022, -thick, -0.010, HONEY, 0.45, 24, false)
		oval(k, Vector2.ZERO, size * 0.5, -0.03, 0.0, WALNUT, 0.45, 24)))
	var l := text(holder, Vector3(0, 0, ON), 0.0036, CREAM, font_size)
	l.set_meta("room", [size.x * 0.88, font_size])
	return l


## Writes a name and makes it small enough for its board.
static func write_name(l: Label3D, words: String) -> void:
	l.text = words
	if l.has_meta("room"):
		fit_lines(l, l.get_meta("room")[0], l.get_meta("room")[1])


static func notice(root: Node3D, lamps: Array[MeshInstance3D]) -> Label3D:
	var panel := _model("notice", func(k: MeshKit) -> void:
		for side: float in [-1.0, 1.0]:
			k.rod(Vector3(side * 0.48, -0.07, -0.12), Vector3(side * 0.43, 1.51, -0.12), 0.086, 0.076, 10, WALNUT)
		k.blob(Vector3(0, 1.60, 0), Vector3(1.21, 1.12, 0.16), WALNUT, 18, 32)
		oval(k, Vector2(0, 1.60), Vector2(1.15, 1.055), 0.04, NOTICE_FACE, HONEY)
		oval(k, Vector2(0, 1.51), Vector2(1.01, 0.71), NOTICE_FACE - 0.02, NOTICE_FACE + 0.014, PAGE)
		for i in 9:
			var a := 0.15 + i * (PI - 0.3) / 8.0
			var at := Vector3(cos(a) * 1.075, 1.66 + sin(a) * 0.875, 0.158)
			k.blob(at, Vector3.ONE * 0.059, CREAM, 6, 10)
		for side: float in [-1.0, 1.0]:
			k.blob(Vector3(side * 0.64, 0.78, 0.19), Vector3(0.155, 0.10, 0.049), TEAL, 6, 10)
			k.fin(Vector3(side * 0.73, 0.78, 0.22), Vector3(side * 0.91, 0.88, 0.20), Vector3(side * 0.89, 0.69, 0.21), TEAL))
	mesh(root, panel)
	var header := text(root, Vector3(0.05, 2.335, NOTICE_FACE + ON), 0.0064, Color("4b2d29"), 27)
	header.text = "Fishing notice"
	var bulb := _model("notice_lamp", func(k: MeshKit) -> void:
		k.blob(Vector3.ZERO, Vector3(0.058, 0.073, 0.048), MeshKit.glow(SUN_LAMP, 0.6), 6, 10))
	for i in 9:
		var a := 0.15 + i * (PI - 0.3) / 8.0
		var lamp := mesh(root, bulb)
		lamp.position = Vector3(cos(a) * 1.075, 1.66 + sin(a) * 0.875, 0.209)
		lamp.visible = false
		lamps.append(lamp)
	var light := OmniLight3D.new()
	light.name = "Lamplight"
	light.position = Vector3(0, 2.32, 1.04)
	light.light_color = Color("ffd19b")
	light.omni_range = 3.5
	light.light_energy = 0.95
	root.add_child(light)
	var awards := Node3D.new()
	awards.name = "Ribbons"
	root.add_child(awards)
	for i in 3:
		var r := mesh(awards, Pieces.plain(RacePieces.RIBBONS[i]))
		r.position = Vector3((i - 1) * 0.40, 0.58, 0.20)
		r.scale = Vector3.ONE * 0.67
		r.rotation.z = (i - 1) * -0.16
	awards.hide()
	return text(root, Vector3(0, 1.51, NOTICE_FACE + 0.014 + ON), 0.0058, INK, 31)


static func _shelf(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.65, -0.19), Vector3(0.84, 0.88, 0.11), TEAL, 10, 20)
	for x: float in [-0.62, 0.62]:
		k.blob(Vector3(x, 0.18, 0.08), Vector3(0.13, 0.20, 0.18), WALNUT, 6, 12)
		k.rod(Vector3(x, 0.12, 0.02), Vector3(x * 1.07, 1.23, 0.03), 0.10, 0.074, 10, HONEY)
		k.blob(Vector3(x * 1.08, 1.23, 0.03), Vector3.ONE * 0.096, CREAM, 6, 12)
	for y: float in [0.32, 0.69, 1.16]:
		k.blob(Vector3(0, y, 0.025), Vector3(0.83, 0.085, 0.31), HONEY, 8, 24, 0.0, null, WALNUT)
		for x: float in [-0.55, 0.0, 0.55]:
			k.blob(Vector3(x, y + 0.008, 0.27 if x != 0.0 else 0.325), Vector3(0.027, 0.024, 0.018), CREAM, 5, 9)


static func _ribbon(k: MeshKit, color: Color, p: Vector3) -> void:
	k.blob(p + Vector3(0, 0.048, 0), Vector3(0.17, 0.055, 0.121), WALNUT, 7, 14)
	k.blob(p + Vector3(0, 0.049, 0.088), Vector3(0.158, 0.049, 0.062), PAGE, 8, 16)
	for s: float in [-1.0, 1.0]:
		k.fin(p + Vector3(s * 0.02, 0.28, 0.055), p + Vector3(s * 0.13, 0.09, 0.06), p + Vector3(s * 0.026, 0.117, 0.07), color.darkened(0.16))
	k.blob(p + Vector3(0, 0.31, 0.035), Vector3(0.131, 0.131, 0.044), color, 9, 16)
	k.blob(p + Vector3(0, 0.31, 0.075), Vector3(0.092, 0.092, 0.028), CREAM, 8, 16)
	k.blob(p + Vector3(0, 0.31, 0.099), Vector3(0.047, 0.062, 0.018), color, 6, 10)
	for i in 14:
		var a := i * TAU / 14.0
		k.blob(p + Vector3(cos(a) * 0.119, 0.31 + sin(a) * 0.119, 0.063), Vector3.ONE * 0.021, color.lightened(0.12), 5, 8)


static func _cup(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.05, 0), Vector3(0.139, 0.049, 0.1), WALNUT, 6, 12)
	k.rod(Vector3(0, 0.06, 0), Vector3(0, 0.21, 0), 0.039, 0.046, 10, GOLD)
	k.blob(Vector3(0, 0.23, 0), Vector3(0.114, 0.101, 0.10), GOLD, 7, 14)
	k.blob(Vector3(0, 0.30, 0), Vector3(0.119, 0.022, 0.107), CREAM, 6, 13)
	k.blob(Vector3(0, 0.313, 0), Vector3(0.098, 0.011, 0.083), HONEY, 5, 12)
	for side: float in [-1.0, 1.0]:
		for i in 6:
			var a := -PI * 0.38 + i * PI * 0.8 / 5.0
			k.blob(Vector3(side * (0.10 + 0.054 * cos(a)), 0.235 + 0.061 * sin(a), 0), Vector3.ONE * 0.023, GOLD, 5, 7)


static func arrow(root: Node3D) -> Node3D:
	var model := _model("arrow", func(k: MeshKit) -> void:
		for s: float in [-1.0, 1.0]:
			k.rod(Vector3(s * 0.66, 0, 0.20), Vector3(0, 0, -0.60), 0.115, 0.115, 8, MINT)
			k.blob(Vector3(s * 0.66, 0, 0.20), Vector3.ONE * 0.11, MINT, 6, 10)
		k.blob(Vector3(0, 0, -0.60), Vector3.ONE * 0.12, MINT, 6, 10))
	var n := mesh(root, model, _shimmer())
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	return n


static func target(root: Node3D) -> Node3D:
	var model := _model("target", func(k: MeshKit) -> void:
		for i in 12:
			var a := i * TAU / 12.0
			k.blob(Vector3(cos(a), 0.05, sin(a)) * 0.94, Vector3.ONE * 0.092, MINT, 6, 9))
	var n := mesh(root, model, _shimmer())
	n.visible = false
	return n


static func course_lights(root: Node3D, course: Dictionary) -> void:
	var k := MeshKit.new()
	var last: Vector3 = course.at + Vector3.UP * 0.2
	var total := maxf(1.0, RaceCourses.length(course))
	var walked := 0.0
	for mark: Dictionary in course.gates:
		var next: Vector3 = mark.target + Vector3.UP * 0.2
		var leg := last.distance_to(next)
		var dots := clampi(ceili(leg / 4.0), 1, 24)
		for i in dots:
			var step := float(i + 1) / dots
			var color := Color(MINT.r, MINT.g, MINT.b, (walked + leg * step) / total)
			k.blob(last.lerp(next, step), Vector3(0.16, 0.11, 0.16), color, 4, 7)
		last = next
		walked += leg
	if k.verts.is_empty():
		return
	var mi := mesh(root, k.commit(), _shimmer())
	mi.name = "CourseLights"
	mi.set_instance_shader_parameter("course_order", 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func ghost(root: Node3D, kind: String) -> Node3D:
	var n := Node3D.new()
	root.add_child(n)
	if kind == Ship.ACORN:
		AcornModel.dress(n)
	elif kind == Ship.WALNUT:
		WalnutModel.dress(n)
	elif kind == Ship.HAZELNUT:
		HazelnutModel.dress(n)
	else:
		var k := MeshKit.new()
		k.blob(Vector3(0, 0.09, 0), Vector3(0.41, 0.19, 0.83), MINT, 8, 12)
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(s * 0.43, 0.04, 0.10), Vector3(0.48, 0.06, 0.34), MINT, 6, 10)
		mesh(n, k.commit())
	_tint_ghost(n)
	return n


static func _tint_ghost(n: Node) -> void:
	if n is MeshInstance3D:
		n.material_override = _shimmer()
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in n.get_children():
		_tint_ghost(child)


static func splash(root: Node3D, at: Vector3) -> void:
	var k := MeshKit.new()
	for i in 16:
		var a := TAU * i / 16.0
		k.blob(Vector3(cos(a) * 0.7, 0.12 + 0.17 * sin(i * 2.0) ** 2, sin(a) * 0.7), Vector3.ONE * 0.07, MINT, 5, 8)
	var drops := mesh(root, k.commit(), _shimmer())
	drops.position = at
	drops.scale = Vector3.ONE * 0.2
	var tween := drops.create_tween().set_parallel()
	tween.tween_property(drops, "scale", Vector3(3, 1, 3), 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(drops, "transparency", 1.0, 0.8)
	tween.chain().tween_callback(drops.queue_free)
