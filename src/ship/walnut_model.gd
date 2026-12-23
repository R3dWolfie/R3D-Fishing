class_name WalnutModel
extends RefCounted
## The shell is built in courses like a little wooden bowl.

const COPPER := Color("c48551")
const BRASS := Color("edbb75")
const WALNUT := Color("98512f")
const RIM := Color("d8a16a")
const GREEN := Color("2b7974")
const LINEN := Color("f7d5a2")
const GOLD := Color("ffdb8d")
const SIDES := 24
const LAMP := Vector3(0, 0.61, -1.09)
const STACK := Vector3(0.38, 0.75, 0.80)

static var _meshes := {}
# The choices a mesh is being built with. Only set while building, by the functions below.
static var _frame := COPPER
static var _nose := 0
static var _fin_tone := GREEN
static var _glass_mat: ShaderMaterial
static var _wood: ShaderMaterial


static func mesh(parent: Node3D, model: Mesh, material: Material = null) -> MeshInstance3D:
	if _wood == null:
		_wood = Scenery.material()
	var node := MeshInstance3D.new()
	node.mesh = model
	node.material_override = material if material != null else _wood
	parent.add_child(node)
	return node


static func _make(key: String, build: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var kit := MeshKit.new()
		build.call(kit)
		_meshes[key] = kit.commit()
	return _meshes[key]


## The fittings with another window frame colour or nose light. Copper and 0 are how it's built.
static func fittings_mesh(frame: Color, nose: int) -> ArrayMesh:
	_frame = frame
	_nose = nose
	var made := _make("fittings" if frame == COPPER and nose == 0 else "fittings:%s:%d" % [frame.to_html(false), nose], _fittings)
	_frame = COPPER
	_nose = 0
	return made


static func fin_mesh(side: float, tone: Color) -> ArrayMesh:
	_fin_tone = tone
	var made := _make("fin%s" % side if tone == GREEN else "fin%s:%s" % [side, tone.to_html(false)], _fin.bind(side))
	_fin_tone = GREEN
	return made


static func dress(parent: Node3D) -> Dictionary:
	var fixed := mesh(parent, _make("fittings", _fittings))
	var shell := mesh(parent, _make("shell", _shell))
	var scratches := mesh(parent, _make("scuffs", _scuffs))
	scratches.visible = false
	if _glass_mat == null:
		_glass_mat = ShaderMaterial.new()
		_glass_mat.shader = preload("res://shaders/walnut_glass.gdshader")
		_glass_mat.render_priority = 2
	var glass := mesh(parent, _make("bubble", _bubble), _glass_mat)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fins: Array[MeshInstance3D] = []
	for z: float in [-0.5, 0.53]:
		for side: float in [-1.0, 1.0]:
			var key := "fin%s" % side
			var fin := mesh(parent, _make(key, _fin.bind(side)))
			fin.position = Vector3(0.67 * side, -0.31, z)
			if z > 0:
				fin.scale = Vector3.ONE * 0.72
			fins.append(fin)
	var flame := mesh(parent, _make("wick", func(k: MeshKit) -> void:
		k.blob(LAMP, Vector3(0.091, 0.103, 0.091), MeshKit.glow(GOLD), 4, 8)))
	flame.visible = false
	var label := Label3D.new()
	label.position = Vector3(0, 0.43, 0.98)
	label.font_size = 44
	label.pixel_size = 0.0039
	label.outline_size = 4
	label.modulate = LINEN
	parent.add_child(label)
	return {"fixed": fixed, "shell": shell, "glass": glass, "fins": fins, "wick": flame, "label": label, "scuffs": scratches}


static func _bowl(a: float, t: float, lip := 0.0) -> Vector3:
	var r := cos(t) * (1.0 + 0.018 * cos(a * 6.0))
	return Vector3(cos(a) * (0.83 * r + lip), 0.23 - 0.91 * sin(t) + lip, sin(a) * (1.13 * r + lip))


static func _shell(k: MeshKit) -> void:
	for j in 8:
		for i in SIDES:
			var a := i * TAU / SIDES
			var b := (i + 1) * TAU / SIDES
			var low := j * PI / 16.0
			var high := (j + 1) * PI / 16.0
			var color := WALNUT.lerp(RIM, 0.24 + 0.12 * cos(i * 1.7) - 0.035 * j)
			k.quad_out(_bowl(a, low, 0.014), _bowl(b, low, 0.014), _bowl(b, high - 0.017), _bowl(a, high - 0.017), color, Vector3.ZERO)
			k.quad_out(_bowl(a, high - 0.017), _bowl(b, high - 0.017), _bowl(b, high), _bowl(a, high), color.darkened(0.28), Vector3.UP)


static func _dome(a: float, t: float) -> Vector3:
	return Vector3(cos(a) * cos(t) * 0.73, 0.30 + 1.13 * sin(t), sin(a) * cos(t) * 0.86 - 0.11)


static func _bubble(k: MeshKit) -> void:
	for i in SIDES:
		var a := TAU * i / SIDES
		var b := TAU * (i + 1) / SIDES
		for j in 9:
			var t := PI * j / 18.0
			var u := PI * (j + 1) / 18.0
			k.quad_out(_dome(a, t), _dome(b, t), _dome(b, u), _dome(a, u), Color.WHITE, Vector3(0, 0.35, -0.11))


static func _fittings(k: MeshKit) -> void:
	for i in SIDES:
		var a := TAU * i / SIDES
		var b := TAU * (i + 1) / SIDES
		var p := _bowl(a, 0.0)
		var q := _bowl(b, 0.0)
		k.rod(p, q, 0.055, 0.055, 6, RIM, false)
		k.rod(_dome(a, 0), _dome(b, 0), 0.036, 0.036, 6, _frame, false)
		k.tri_out(Vector3(0, 0.25, 0), p + Vector3.UP * 0.017, q + Vector3.UP * 0.017, RIM.darkened(0.19 + 0.07 * (i % 3)), Vector3.ZERO)
	# Copper ribs frame the bubble and leave the middle of the windscreen clear.
	for z: float in [-0.55, 0.34]:
		var r := sqrt(1.0 - pow((z + 0.11) / 0.86, 2.0))
		for i in 16:
			var a := PI * i / 16.0
			var b := PI * (i + 1) / 16.0
			var p := Vector3(cos(a) * r * 0.735, 0.30 + sin(a) * r * 1.138, z)
			var q := Vector3(cos(b) * r * 0.735, 0.30 + sin(b) * r * 1.138, z)
			k.rod(p, q, 0.022, 0.022, 5, _frame, false)
		for side: float in [-1.0, 1.0]:
			k.blob(Vector3(side * r * 0.735, 0.31, z), Vector3(0.044, 0.044, 0.052), BRASS if _frame == COPPER else _frame.lightened(0.25), 3, 6)
	for i in 18:
		var a := PI * i / 18.0
		var b := PI * (i + 1) / 18.0
		var p := Vector3(0, 0.302 + sin(a) * 1.138, -0.11 + cos(a) * 0.866)
		var q := Vector3(0, 0.302 + sin(b) * 1.138, -0.11 + cos(b) * 0.866)
		k.rod(p, q, 0.015, 0.015, 5, BRASS if _frame == COPPER else _frame.lightened(0.25), false)
	for z: float in [-0.60, 0.58]:
		var r := sqrt(1.0 - pow(z / 1.14, 2.0))
		for i in 12:
			var a := PI * i / 12
			var b := PI * (i + 1) / 12
			var p := Vector3(cos(a) * r * 0.85, 0.231 - sin(a) * r * 0.92, z)
			var q := Vector3(cos(b) * r * 0.85, 0.231 - sin(b) * r * 0.92, z)
			k.quad_out(p + Vector3(0, 0, -0.037), p + Vector3(0, 0, 0.037), q + Vector3(0, 0, 0.037), q + Vector3(0, 0, -0.037), COPPER if i % 2 else BRASS, Vector3(0, 0.25, z))
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(s * r * 0.85, 0.16, z), Vector3.ONE * 0.045, BRASS, 3, 6)
	for x: float in [-0.30, 0.30]:
		k.box(Vector3(x, 0.32, 0.18), Vector3(0.36, 0.15, 0.36), WALNUT.darkened(0.24))
		k.blob(Vector3(x, 0.40, 0.17), Vector3(0.21, 0.085, 0.23), GREEN if x < 0 else Color("ba6959"), 5, 9)
		k.blob(Vector3(x, 0.55, 0.34), Vector3(0.20, 0.22, 0.07), GREEN if x < 0 else Color("ba6959"), 5, 9)
		k.rod(Vector3(x, 0.29, -0.22), Vector3(x, 0.42, -0.36), 0.018, 0.023, 6, COPPER)
		k.box(Vector3(x, 0.31, -0.25), Vector3(0.20, 0.035, 0.075), WALNUT)
	# The dashboard sits low enough to leave the sea in view.
	k.blob(Vector3(0, 0.46, -0.64), Vector3(0.54, 0.16, 0.16), WALNUT.darkened(0.16), 5, 12)
	k.rod(Vector3(-0.30, 0.49, -0.55), Vector3(-0.30, 0.55, -0.45), 0.024, 0.032, 6, COPPER)
	for i in 12:
		var a := TAU * i / 12
		var b := TAU * (i + 1) / 12
		var center := Vector3(-0.30, 0.55, -0.45)
		k.rod(center + Vector3(cos(a), sin(a), 0) * 0.137, center + Vector3(cos(b), sin(b), 0) * 0.137, 0.019, 0.019, 5, DARK_WOOD, false)
		if i % 4 == 0:
			k.rod(center, center + Vector3(cos(a), sin(a), 0) * 0.137, 0.013, 0.013, 4, COPPER)
	k.rod(Vector3(0.14, 0.53, -0.57), Vector3(0.14, 0.54, -0.516), 0.074, 0.064, 12, BRASS)
	k.rod(Vector3(0.14, 0.54, -0.515), Vector3(0.14, 0.54, -0.509), 0.054, 0.054, 12, LINEN)
	k.rod(Vector3(0.14, 0.54, -0.506), Vector3(0.17, 0.568, -0.504), 0.008, 0.004, 4, GREEN)
	for s: float in [-1.0, 1.0]:
		for z: float in [0.06, 0.57]:
			var x := s * (0.81 if z < 0.4 else 0.72)
			k.rod(Vector3(x, 0.20, z), Vector3(x, 0.48, z), 0.029, 0.025, 6, COPPER)
		k.rod(Vector3(s * 0.81, 0.48, 0.06), Vector3(s * 0.72, 0.48, 0.57), 0.038, 0.038, 7, COPPER)
		# A step below it for whoever rides along outside.
		for z: float in [0.51, 0.60, 0.69]:
			k.rod(Vector3(s * 0.84, -0.03, z), Vector3(s * 1.16, -0.03, z), 0.036, 0.036, 6, RIM)
		k.rod(Vector3(s * 0.70, -0.035, 0.60), Vector3(s * 1.10, -0.045, 0.60), 0.028, 0.024, 6, COPPER)
		for i in 6:
			var z := 0.21 + i * 0.031
			var x := s * (0.81 - (z - 0.06) * 0.176)
			k.rod(Vector3(x, 0.481, z), Vector3(x - s * 0.005, 0.481, z + 0.021), 0.044, 0.043, 6, LINEN, false)
	# Basket and its leather strap.
	k.blob(Vector3(0, 0.35, 0.76), Vector3(0.32, 0.17, 0.21), Color("ba8553"), 5, 12)
	for i in 4:
		k.box(Vector3(0, 0.32 + i * 0.043, 0.929 + 0.013 * (i % 2)), Vector3(0.34 - i * 0.023, 0.021, 0.032), RIM)
	k.box(Vector3(0, 0.44, 0.79), Vector3(0.07, 0.13, 0.30), WALNUT.darkened(0.31))
	k.box(Vector3(0, 0.44, 0.929), Vector3(0.088, 0.054, 0.023), BRASS)
	# A small pot of leaves tucked behind the passenger.
	var pot := Vector3(0.34, 0.29, 0.51)
	k.rod(pot, pot + Vector3.UP * 0.14, 0.062, 0.086, 8, Color("cc865c"))
	for i in 5:
		var a := i * 2.4
		var tip := pot + Vector3(cos(a) * 0.09, 0.23 + 0.044 * (i % 3), sin(a) * 0.09)
		k.rod(pot + Vector3.UP * 0.12, tip, 0.013, 0.005, 4, GREEN)
		k.blob(tip, Vector3(0.038, 0.064, 0.033), GREEN.lightened(0.11 * (i % 3)), 3, 5)
	# A stovepipe and a curved lantern handle.
	k.rod(STACK - Vector3(0.05, 0.49, 0.04), STACK - Vector3(0.02, 0.21, 0.02), 0.077, 0.065, 8, COPPER)
	k.rod(STACK - Vector3(0.02, 0.21, 0.02), STACK, 0.065, 0.059, 8, COPPER)
	k.rod(STACK - Vector3.UP * 0.045, STACK, 0.085, 0.085, 9, BRASS)
	k.rod(STACK, STACK + Vector3.UP * 0.002, 0.048, 0.048, 8, DARK_WOOD)
	var last := Vector3(0, 0.22, -1.03)
	for i in range(1, 10):
		var a := PI * i / 12
		var next := Vector3(0, 0.24 + sin(a * 0.57) * 0.56, -1.04 - (1.0 - cos(a)) * 0.105)
		k.rod(last, next, 0.028, 0.027, 6, COPPER, false)
		last = next
	k.rod(last, LAMP + Vector3(0, 0.13, 0), 0.022, 0.022, 6, COPPER)
	if _nose > 0:
		ShipParts.nose(k, LAMP, _nose, false)
	else:
		for s: float in [-1.0, 1.0]:
			k.rod(LAMP + Vector3.UP * s * 0.11, LAMP + Vector3.UP * s * 0.142, 0.101, 0.07, 9, BRASS)
		for i in 4:
			var a := i * TAU / 4.0
			var offset := Vector3(cos(a), 0, sin(a)) * 0.088
			k.rod(LAMP + offset - Vector3.UP * 0.11, LAMP + offset + Vector3.UP * 0.11, 0.013, 0.013, 5, COPPER)
		k.blob(LAMP, Vector3(0.077, 0.105, 0.077), Color("ecc377"), 4, 8)
	k.blob(Vector3(0, 0.39, 0.94), Vector3(0.36, 0.13, 0.062), DARK_WOOD, 5, 10)


const DARK_WOOD := Color("654330")


static func _fin(k: MeshKit, side: float) -> void:
	var cuts := [Vector3(-0.045, 0, -0.11), Vector3(0.17, 0.015, -0.23), Vector3(0.50, -0.055, -0.27), Vector3(0.68, -0.09, -0.16), Vector3(0.62, -0.10, 0.03), Vector3(0.44, -0.065, 0.21), Vector3(0.19, 0.0, 0.17)]
	var mid := Vector3(0.30 * side, 0.02, -0.03)
	for i in cuts.size():
		var a: Vector3 = cuts[i] * Vector3(side, 1, 1)
		var b: Vector3 = cuts[(i + 1) % cuts.size()] * Vector3(side, 1, 1)
		k.tri_out(a, b, mid + Vector3.UP * 0.051, _fin_tone.lightened(0.04 + 0.045 * (i % 3)), mid)
		k.tri_out(a, b, mid - Vector3.UP * 0.051, _fin_tone.darkened(0.21 + 0.04 * (i % 3)), mid)
		k.rod(a, b, 0.015, 0.015, 5, COPPER, false)
	k.blob(Vector3.ZERO, Vector3(0.12, 0.081, 0.128), COPPER, 5, 8)
	k.rod(Vector3.ZERO, Vector3(0.44 * side, 0.028, -0.047), 0.026, 0.013, 6, RIM)


static func _scuffs(k: MeshKit) -> void:
	for s: float in [-1, 1]:
		for i in 6:
			var a := (i - 3.0) * 0.14 + (PI if s < 0 else 0.0)
			var t := 0.23 + 0.14 * (i % 3)
			k.rod(_bowl(a, t, 0.026), _bowl(a + 0.12, t + 0.04, 0.025), 0.012, 0.006, 5, RIM.darkened(0.16))
