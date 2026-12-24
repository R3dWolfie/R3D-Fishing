class_name DiveLooks
## Little walnut shells, rounded brass and bits of stitched canvas.

const BRASS := Color("e5b373")
const DARK := Color("50364a")
const TEAL := Color("61bcb0")
const CREAM := Color("fff0cb")
const WOOD := Color("b87552")
const CORAL := Color("e88989")
const LIGHT := Color("ffda8a")
const FACE := Basis(Vector3.RIGHT, PI * 0.5)
static var _prop: ArrayMesh
static var _dial: ArrayMesh
static var _dial_material: ShaderMaterial
static var _glass: Material
static var _dome_mesh: SphereMesh
static var _bubbles: Mesh
static var _rings: Dictionary = {}


static func dress(bits: int, color: Color, fig: Figure, kits: Dictionary) -> void:
	var face: Soft = kits.face
	var body: Soft = kits.torso
	if bits & DiveGear.MASK:
		for s: float in [-1.0, 1.0]:
			var eye := fig.on_head(s * 0.49, 0.125, 0.039)
			face.ring(eye.origin, Vector2(0.142, 0.124), 0.026, TEAL, eye.basis * FACE)
			face.ring(eye * Vector3(0, 0, -0.018), Vector2(0.138, 0.12), 0.01, BRASS, eye.basis * FACE)
			face.ball(eye * Vector3(-s * 0.079, 0.094, -0.032), Vector3(0.028, 0.013, 0.012), CREAM, eye.basis, 6)
			face.drop(eye * Vector3(s * 0.13, 0, 0), fig.head_at(1.53 * s, 0.12, 0.035), 0.028, 0.019, DARK)
		face.ball(fig.head_at(0, 0.13, 0.077), Vector3(0.084, 0.026, 0.03), TEAL)
	if bits & DiveGear.SNORKEL:
		var low := fig.head_at(0.92, -0.32, 0.073)
		var side := fig.head_at(1.13, 0.07, 0.13)
		var end := side + Vector3(0.014, 0.46, 0.065)
		face.chain([fig.head_at(0.29, -0.41, 0.12), low, side, end - Vector3.UP * 0.05, end],
			[0.03, 0.042, 0.043, 0.04, 0.043], func(_i: int) -> Color: return CORAL)
		face.ring(end - Vector3.UP * 0.05, Vector2.ONE * 0.04, 0.013, BRASS)
		face.ball(end + Vector3.UP * 0.018, Vector3.ONE * 0.062, WOOD.lightened(0.27))
		face.ball(end + Vector3(-0.019, 0.052, -0.018), Vector3.ONE * 0.021, CREAM)
	if bits & DiveGear.HEAD_LAMP:
		var at := fig.head_at(0.0, 0.61, 0.049)
		for s: float in [-1.0, 1.0]:
			face.chain([at, fig.head_at(s * 0.7, 0.52, 0.027), fig.head_at(s * 1.4, 0.44, 0.025),
				fig.head_at(s * 2.1, 0.43, 0.025), fig.head_at(s * PI, 0.43, 0.026)],
				[0.03, 0.03, 0.031, 0.03, 0.03], func(_i: int) -> Color: return DARK)
		face.ball(at, Vector3(0.132, 0.108, 0.084), BRASS)
		face.ball(at + Vector3(0, 0, -0.055), Vector3(0.097, 0.078, 0.066),
			MeshKit.glow(LIGHT, 0.55) if bits & DiveGear.LIT else Color("dad5a0"))
	if bits & DiveGear.SUIT:
		var stripe := MeshKit.glow(color.lerp(TEAL if color.v > 0.38 else CREAM, 0.16), 0.31)
		Clothes._wrap(body, fig, 0.19, 0.65, 0.069, func(i: int, _j: int) -> Color: return stripe if i in [2, 3, 7] else color.darkened(0.57), 0.008, 9)
		Clothes._sleeves(kits, fig, 0.9, 0.031, color.darkened(0.57), stripe, stripe)
		for leg: String in ["leg0", "leg1"]:
			kits[leg].limb(Vector3(0, 0.019, 0), Vector3(0, -0.18, 0), 0.129, 0.113, color.darkened(0.57))
			kits[leg].ring(Vector3(0, -0.1, 0), Vector2.ONE * 0.112, 0.019, stripe)
	if bits & DiveGear.BELT:
		var girth := fig.girth(0.32) + Vector2.ONE * 0.084
		body.ring(Vector3(0, 0.32, 0), girth, 0.034, DARK)
		for a: float in [-2.4, -1.42, -0.62, 0.62, 1.42, 2.4]:
			var at := fig.body_at(a, 0.32, 0.09)
			body.ball(at, Vector3(0.084, 0.105, 0.071), TEAL if bits & DiveGear.FILLED else WOOD,
				Basis(Vector3.UP, a))
		body.ball(Vector3(0, 0.32, -girth.y - 0.02), Vector3(0.087, 0.062, 0.045), BRASS)
	if bits & DiveGear.LINE:
		var at := fig.body_at(-1.68, 0.28, 0.12)
		body.ball(at, Vector3(0.075, 0.116, 0.108), BRASS)
		body.ring(at - Vector3.RIGHT * 0.053, Vector2.ONE * 0.076, 0.017, MeshKit.glow(CREAM, 0.39), Basis(Vector3.BACK, PI * 0.5))
	if bits & DiveGear.WATCH:
		var arm: Soft = kits.arm0
		var end := fig.hands[0]
		arm.ring(end * 0.76, Vector2.ONE * 0.09, 0.023, TEAL, Basis.looking_at(end.normalized(), Vector3.UP) * FACE)
		arm.ball(end * 0.80 + Vector3(-0.066, 0.023, -0.019), Vector3(0.053, 0.081, 0.057), BRASS)
		arm.ball(end * 0.80 + Vector3(-0.102, 0.034, -0.02), Vector3(0.024, 0.061, 0.041), MeshKit.glow(TEAL, 0.42))


static func item(id: String) -> ArrayMesh:
	if id == "swim_ring":
		return ring(1)
	var k := MeshKit.new()
	match id:
		"sea_scooter":
			scooter(k)
		"air_bottle":
			k.blob(Vector3.ZERO, Vector3(0.24, 0.42, 0.22), TEAL, 10, 14, 0, null, TEAL.darkened(0.2))
			k.rod(Vector3(0, 0.31, 0), Vector3(0, 0.49, 0), 0.11, 0.104, 12, BRASS)
			k.blob(Vector3(0, 0.49, 0), Vector3(0.14, 0.07, 0.14), CORAL, 7, 12)
			k.blob(Vector3(0, 0.05, -0.192), Vector3(0.13, 0.18, 0.045), CREAM, 8, 12)
			for i in 3:
				k.blob(Vector3(-0.04 + i * 0.044, -0.015 + i * 0.055, -0.233), Vector3.ONE * (0.023 + i * 0.008), TEAL)
		_:
			var kit := {"face": Soft.new(), "torso": Soft.new(), "arm0": Soft.new(),
				"arm1": Soft.new(), "leg0": Soft.new(), "leg1": Soft.new()}
			dress(DiveGear.WORN.get(id, 0) | (DiveGear.LIT if id == "head_lamp" else 0), TEAL, Figure.new("chubby"), kit)
			for part: String in kit:
				var s: Soft = kit[part]
				if s.verts.is_empty():
					continue
				k.verts.append_array(s.verts)
				k.norms.append_array(s.norms)
				k.cols.append_array(s.cols)
			if not k.verts.is_empty():
				var center := AABB(k.verts[0], Vector3.ZERO)
				for at: Vector3 in k.verts:
					center = center.expand(at)
				for i in k.verts.size():
					k.verts[i] = (k.verts[i] - center.get_center()) / maxf(0.01, center.get_longest_axis_size())
	return k.commit()


static func ring(shape: int) -> ArrayMesh:
	if _rings.has(shape):
		return _rings[shape]
	var k := Soft.new()
	var c: Color = [Color("f3bf58"), Color("91c97e"), Color("a5b4e7"), Color("f0cfd9")][shape - 1]
	k.ring(Vector3.ZERO, Vector2(0.65, 0.7), 0.216, c, Basis.IDENTITY, 0.87)
	k.ring(Vector3(0, 0.026, 0), Vector2(0.851, 0.901), 0.018, c.lightened(0.30))
	for s: float in [-1.0, 1.0]:
		k.ball(Vector3(s * 0.69, 0.04, 0.12), Vector3(0.237, 0.105, 0.34), c.lightened(0.13), Basis(Vector3.UP, -0.28 * s))
		k.ring(Vector3(s * 0.67, 0.166, 0.363), Vector2(0.11, 0.077), 0.025, CREAM, Basis(Vector3.RIGHT, -0.3))
	var high := 0.57 if shape == 4 else 0.31
	k.ball(Vector3(0, 0.18, -0.70), Vector3(0.22, high * 0.65, 0.24), c)
	k.ball(Vector3(0, high, -0.745), Vector3(0.28, 0.235, 0.253), c.lightened(0.12))
	k.ball(Vector3(0, 0.035, 0.81), Vector3(0.24, 0.13, 0.24), c.lightened(0.12), Basis(Vector3.RIGHT, -0.58))
	for s: float in [-1.0, 1.0]:
		if shape == 2:
			k.ball(Vector3(s * 0.165, high + 0.17, -0.82), Vector3.ONE * 0.125, c)
		k.ball(Vector3(s * 0.165, high + (0.19 if shape == 2 else 0.053), -0.942), Vector3(0.029, 0.036, 0.025), DARK)
		k.ball(Vector3(s * 0.159, high + (0.202 if shape == 2 else 0.065), -0.961), Vector3.ONE * 0.01, CREAM)
		k.ball(Vector3(s * 0.202, high - 0.03, -0.91), Vector3(0.048, 0.024, 0.03), CORAL)
	match shape:
		1, 4:
			k.ball(Vector3(0, high - 0.074, -1.002), Vector3(0.145, 0.061, 0.139), Color("ea8351"))
		2:
			k.ball(Vector3(0, high - 0.084, -0.953), Vector3(0.124, 0.015, 0.034), DARK)
		3:
			k.ball(Vector3(0, high - 0.045, -0.967), Vector3(0.14, 0.086, 0.081), CREAM)
			k.ball(Vector3(0, high - 0.004, -1.039), Vector3(0.061, 0.037, 0.033), DARK)
	_rings[shape] = k.commit()
	return _rings[shape]


static func scooter(k: MeshKit) -> void:
	k.blob(Vector3(0, -0.03, 0.06), Vector3(0.31, 0.283, 0.36), WOOD, 12, 18, 0, null, Color("925c46"))
	k.blob(Vector3(0, 0.235, -0.13), Vector3(0.22, 0.34, 0.22), WOOD, 10, 15)
	k.blob(Vector3(0, 0.42, -0.27), Vector3(0.259, 0.227, 0.265), Color("ca9564"), 12, 18)
	k.blob(Vector3(0, 0.36, -0.52), Vector3(0.161, 0.128, 0.253), WOOD.lightened(0.22), 9, 16)
	k.blob(Vector3(0, 0.35, -0.70), Vector3(0.139, 0.115, 0.11), BRASS, 8, 14)
	k.blob(Vector3(0, 0.35, -0.774), Vector3(0.102, 0.074, 0.038), CREAM, 8, 14)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 0.216, 0.467, -0.392), Vector3(0.066, 0.073, 0.076), CREAM, 8, 12)
		k.blob(Vector3(s * 0.259, 0.47, -0.427), Vector3(0.037, 0.045, 0.035), DARK, 7, 10)
		k.blob(Vector3(s * 0.275, 0.488, -0.446), Vector3.ONE * 0.014, CREAM)
		k.blob(Vector3(s * 0.229, 0.38, -0.37), Vector3(0.032, 0.042, 0.071), CORAL)
		k.blob(Vector3(s * 0.27, 0.035, 0.03), Vector3(0.08, 0.129, 0.193), TEAL, 8, 14)
		k.rod(Vector3(s * 0.19, 0.01, 0.15), Vector3(s * 0.51, 0.01, 0.15), 0.055, 0.062, 12, BRASS)
		k.blob(Vector3(s * 0.485, 0.011, 0.15), Vector3(0.11, 0.075, 0.074), DARK, 8, 14)
	for i in 7:
		var a := i * 0.39
		k.blob(Vector3(0, 0.48 - i * 0.058, -0.25 + sin(a) * 0.38 + i * 0.025), Vector3(0.105, 0.105, 0.079), TEAL.lightened(0.1 * sin(a)), 7, 12)
	for i in 9:
		var a := i * 0.58
		k.blob(Vector3(0, -0.23 - sin(a) * 0.16, 0.41 + (1.0 - cos(a)) * 0.17),
			Vector3(0.133, 0.116, 0.113) * (1.0 - i * 0.065), WOOD.lightened(0.04 * i), 7, 12)
	k.blob(Vector3(0, 0.01, 0.405), Vector3(0.169, 0.163, 0.109), DARK, 8, 12)


static func propeller() -> ArrayMesh:
	if _prop != null:
		return _prop
	var k := MeshKit.new()
	k.blob(Vector3.ZERO, Vector3.ONE * 0.085, BRASS, 7, 12)
	for i in 3:
		var a := i * TAU / 3.0
		k.blob(Vector3(0, 0.15, 0).rotated(Vector3.BACK, a), Vector3(0.06, 0.142, 0.033), TEAL, 8, 12)
	_prop = k.commit()
	return _prop


static func piece(k: MeshKit, kind: String) -> void:
	if kind == "scooter_stand":
		k.blob(Vector3(0, 0.1, 0), Vector3(0.54, 0.15, 0.38), WOOD, 8, 16)
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(s * 0.34, 0.46, 0), Vector3(0.14, 0.48, 0.19), TEAL, 8, 14)
			k.blob(Vector3(s * 0.31, 0.83, 0), Vector3(0.145, 0.11, 0.24), BRASS, 9, 14)
			k.blob(Vector3(s * 0.185, 0.87, 0), Vector3(0.097, 0.063, 0.24), DARK, 9, 14)
		k.blob(Vector3(0, 0.39, -0.16), Vector3(0.2, 0.16, 0.09), BRASS)
		k.blob(Vector3(0, 0.4, -0.232), Vector3(0.142, 0.101, 0.037), DARK, 8, 14)
		return
	k.blob(Vector3(0, 0.11, 0), Vector3(1.25, 0.25, 1.04), Color("8d8590"), 8, 21)
	k.blob(Vector3(0, 0.29, 0.07), Vector3(1.08, 0.11, 0.86), TEAL, 8, 20)
	for x: float in [-0.66, 0.66]:
		k.blob(Vector3(x, 0.32, 0.39), Vector3(0.138, 0.27, 0.153), BRASS.darkened(0.1), 8, 12)
	k.blob(Vector3(0, 0.55, 0.39), Vector3(0.91, 0.14, 0.36), WOOD, 9, 18)
	k.blob(Vector3(0, 0.685, 0.39), Vector3(0.89, 0.087, 0.32), CORAL, 8, 14)
	for i in 28:
		var a := TAU * i / 28.0
		var b := TAU * (i + 1) / 28.0
		var from := Vector3(1.00 * cos(a), 0.81, 0.84 * sin(a) + 0.20)
		var to := Vector3(1.00 * cos(b), 0.81, 0.84 * sin(b) + 0.20)
		k.rod(from, to, 0.029, 0.029, 7, BRASS)
		k.blob(from, Vector3.ONE * 0.031, BRASS, 5, 7)
	k.blob(Vector3(0, 2.146, 0.02), Vector3(0.478, 0.135, 0.43), BRASS, 8, 16)
	k.blob(Vector3(0, 2.27, 0.02), Vector3(0.155, 0.106, 0.15), MeshKit.glow(LIGHT, 0.62), 8, 14)
	for s: float in [-1.0, 1.0]:
		for i in 9:
			var a := PI * (i + 0.5) / 9
			k.blob(Vector3(s * 1.16 * sin(a), 1.28 + 0.87 * cos(a), 0.26 * (1.0 - cos(a))),
				Vector3(0.075, 0.16, 0.097), BRASS, 7, 11, 0, null, BRASS.darkened(0.15))
		k.blob(Vector3(0.87 * s, 0.45, -0.52), Vector3(0.18, 0.15, 0.18), BRASS, 7, 12)
		k.blob(Vector3(0.87 * s, 0.5, -0.60), Vector3(0.12, 0.09, 0.13), MeshKit.glow(LIGHT, 0.64), 7, 12)


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, Pieces.plain(p.kind))
	if p.kind == "scooter_stand":
		base._block(body, Vector3(0, 0.41, 0), Vector3(0.92, 0.82, 0.55))
		if DisplayServer.get_name() != "headless":
			p.parts["dial"] = base._mesh(root, stand_dial(), _dial_material)
			p.parts.dial.position = Vector3(0, 0.40, -0.269)
		return
	base._block(body, Vector3(0, 0.135, 0), Vector3(1.97, 0.27, 1.42))
	base._block(body, Vector3(0, 0.46, 0.47), Vector3(1.62, 0.30, 0.47))
	# The open front and sides stay swimmable. Only the bench and plinth are solid.
	var pick := Area3D.new()
	pick.collision_layer = Trees.PICK_LAYER
	pick.collision_mask = 0
	pick.set_meta("piece", p.id)
	root.add_child(pick)
	var touch := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.07
	touch.shape = shape
	touch.position.y = 1.09
	pick.add_child(touch)
	if DisplayServer.get_name() == "headless":
		return
	if _glass == null:
		_dome_mesh = SphereMesh.new()
		_dome_mesh.radius = 1.0
		_dome_mesh.height = 2.0
		_dome_mesh.radial_segments = 28
		_dome_mesh.rings = 20
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/diving/bell_glass.gdshader")
		_glass = m
	var dome := base._mesh(root, _dome_mesh, _glass)
	dome.scale = Vector3(1.18, 0.88, 0.99)
	dome.position = Vector3(0, 1.27, 0.20)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 1.78, 0.23)
	lamp.light_color = LIGHT
	lamp.light_energy = 1.0
	lamp.omni_range = 4.4
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 27.0
	lamp.distance_fade_length = 8.0
	root.add_child(lamp)
	p.parts["air_light"] = lamp
	var pearls := bubbles(root, 1.1, 0.8)
	pearls.position = Vector3(0, 2.22, 0.05)


static func bubbles(root: Node3D, height: float, spread: float) -> MeshInstance3D:
	if _bubbles == null:
		var k := MeshKit.new()
		k.parts = true
		for i in 10:
			k.part = float(i) / 10.0
			k.away = Vector3(cos(i * 2.5), 0, sin(i * 2.5))
			k.blob(Vector3.ZERO, Vector3.ONE * (0.026 + 0.011 * (i % 3)), CREAM, 5, 7)
		_bubbles = k.commit()
	var mesh := MeshInstance3D.new()
	mesh.mesh = _bubbles
	mesh.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 6, 6))
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/diving/dive_bubbles.gdshader")
	mat.render_priority = Undersea.AFTER
	mat.set_shader_parameter("rise", height)
	mat.set_shader_parameter("spread", spread)
	mesh.material_override = mat
	root.add_child(mesh)
	return mesh


static func stand_dial() -> ArrayMesh:
	if _dial == null:
		_dial_material = ShaderMaterial.new()
		_dial_material.shader = preload("res://src/diving/stand_dial.gdshader")
		var k := MeshKit.new()
		k.blob(Vector3.ZERO, Vector3(0.031, 0.038, 0.035), BRASS, 7, 12)
		for i in 3:
			var turn := Basis(Vector3.BACK, i * TAU / 3.0)
			k.blob(turn * Vector3(0, 0.047, 0), Vector3(0.019, 0.049, 0.021), BRASS, 7, 10, 0, null, BRASS)
			k.blob(turn * Vector3(0, 0.082, -0.005), Vector3.ONE * 0.023, BRASS, 6, 10)
		_dial = k.commit()
	return _dial
