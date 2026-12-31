class_name PrintLooks
## STAND-IN for how a printed thing looks. The real one replaces this whole file; the shop only calls mesh() and learn().
## About 1 unit across, standing on y = -0.5 like other items, facing +Z.

static var _mesh := {}


static func mesh(item: String) -> ArrayMesh:
	if not _mesh.has(item):
		_mesh[item] = _build(PrintData.read(item))
	return _mesh[item]


## The game's list of things learns about one the first time it's seen.
static func learn(item: String) -> bool:
	if Items.LIST.has(item):
		return true
	var it := PrintData.read(item)
	if it.is_empty():
		return false
	var words := PrintData.words(it.model, it.colors)
	words = words.substr(words.find(" ") + 1)
	Items.LIST[item] = {"name": words.left(1).to_upper() + words.substr(1), "hold": true, "about": "★".repeat(it.stars) + "  Somebody at the print shop may want it"}
	Items._icons[item] = mesh(item)
	return true


static func _build(it: Dictionary) -> ArrayMesh:
	var s := Soft.new()
	if it.is_empty():
		s.ball(Vector3.ZERO, Vector3.ONE * 0.3, Color.WHITE)
		return s.commit()
	var a := PrintData.color(it.colors[0])
	var b := PrintData.color(it.colors[-1]) if it.colors.size() > 1 else a.darkened(0.14)
	var dark := Color("4a3a35")
	var eyes := func(at: Vector3, wide: float) -> void:
		for x: float in [-wide, wide]:
			s.ball(at + Vector3(x, 0, 0), Vector3(0.035, 0.045, 0.02), dark)
	match String(it.model):
		"tugboat":
			s.ball(Vector3(0, -0.28, 0), Vector3(0.48, 0.22, 0.28), a)
			s.ball(Vector3(-0.02, -0.02, 0), Vector3(0.20, 0.20, 0.18), b)
			s.limb(Vector3(-0.08, 0.12, 0), Vector3(-0.08, 0.40, 0), 0.08, 0.10, a)
			eyes.call(Vector3(0.0, -0.02, 0.18), 0.07)
		"duck":
			s.ball(Vector3(0, -0.24, 0), Vector3(0.40, 0.26, 0.28), a)
			s.ball(Vector3(0.20, 0.14, 0), Vector3(0.22, 0.22, 0.21), a)
			s.ball(Vector3(0.43, 0.10, 0), Vector3(0.11, 0.05, 0.09), b)
			s.ball(Vector3(0.28, 0.20, 0.18), Vector3(0.035, 0.045, 0.02), dark)
			s.ball(Vector3(0.28, 0.20, -0.18), Vector3(0.035, 0.045, 0.02), dark)
		"star":
			s.star(Vector3(0, -0.02, 0), 0.46, a)
			eyes.call(Vector3(0, 0.02, 0.10), 0.08)
		"cup":
			s.limb(Vector3(0, -0.46, 0), Vector3(0, 0.14, 0), 0.28, 0.31, a)
			for i in 3:
				s.limb(Vector3(-0.12 + 0.12 * i, 0.05, 0), Vector3(-0.20 + 0.20 * i, 0.46, 0), 0.04, 0.03, [Color("f7c23a"), Color("e8705c"), Color("5f8fe0")][i])
			eyes.call(Vector3(0, -0.12, 0.30), 0.09)
		"octopus":
			s.ball(Vector3(0, 0.08, 0), Vector3(0.30, 0.32, 0.28), a)
			for i in 8:
				var turn := TAU * i / 8.0
				s.limb(Vector3(cos(turn) * 0.16, -0.18, sin(turn) * 0.16), Vector3(cos(turn) * 0.42, -0.42, sin(turn) * 0.42), 0.09, 0.06, b)
			eyes.call(Vector3(0, 0.08, 0.27), 0.09)
		"mushroom":
			s.limb(Vector3(0, -0.46, 0), Vector3(0, 0.0, 0), 0.17, 0.14, b)
			s.ball(Vector3(0, 0.10, 0), Vector3(0.44, 0.30, 0.44), a)
			eyes.call(Vector3(0, -0.22, 0.16), 0.06)
		"snail":
			s.limb(Vector3(-0.40, -0.40, 0), Vector3(0.36, -0.38, 0), 0.08, 0.12, b)
			s.ball(Vector3(-0.06, -0.04, 0), Vector3(0.32, 0.32, 0.20), a)
			for z: float in [-0.06, 0.06]:
				s.limb(Vector3(0.38, -0.34, z), Vector3(0.44, -0.08, z * 1.6), 0.03, 0.045, b)
		"whale":
			s.ball(Vector3(0.04, -0.14, 0), Vector3(0.44, 0.32, 0.32), a)
			s.ball(Vector3(0.10, -0.26, 0), Vector3(0.36, 0.22, 0.29), b)
			s.ball(Vector3(-0.44, 0.08, 0), Vector3(0.12, 0.08, 0.24), a)
			s.ball(Vector3(0.28, -0.08, 0.28), Vector3(0.035, 0.045, 0.03), dark)
			s.ball(Vector3(0.28, -0.08, -0.28), Vector3(0.035, 0.045, 0.03), dark)
		"castle":
			s.box(Vector3(0, -0.24, 0), Vector3(0.62, 0.50, 0.42), a)
			for x: float in [-0.32, 0.32]:
				s.limb(Vector3(x, -0.48, 0), Vector3(x, 0.10, 0), 0.15, 0.15, a)
				s.drop(Vector3(x, 0.08, 0), Vector3(x, 0.46, 0), 0.20, 0.20, b)
			s.ball(Vector3(0, -0.36, 0.20), Vector3(0.10, 0.14, 0.04), b.darkened(0.2))
		_:
			s.ball(Vector3(-0.04, -0.22, 0), Vector3(0.34, 0.26, 0.24), a)
			s.ball(Vector3(0.26, 0.16, 0), Vector3(0.20, 0.17, 0.16), a)
			s.limb(Vector3(0.14, -0.10, 0), Vector3(0.24, 0.10, 0), 0.13, 0.11, a)
			s.limb(Vector3(-0.30, -0.28, 0), Vector3(-0.48, 0.02, 0), 0.10, 0.04, a)
			for z: float in [-1.0, 1.0]:
				s.ball(Vector3(-0.12, 0.08, z * 0.26), Vector3(0.16, 0.18, 0.05), b)
				s.ball(Vector3(0.34, 0.21, z * 0.13), Vector3(0.03, 0.04, 0.025), dark)
	return s.commit()
