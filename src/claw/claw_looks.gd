class_name ClawLooks
extends RefCounted
## The claw machine: a round cabinet with a crab for a roof, glass all the way round, a stick, a tray, and the claw.

const CORAL := Color("ec7f68")
const SHELL := Color("f6a98c")
const CREAM := Color("fdeccb")
const TEAL := Color("5fa8a3")
const DEEP := Color("3f7f80")
const BRASS := Color("e0ab4c")
const INK := Color("3a2b2e")
const PINK := Color("f5a9b8")
const SAND := Color("f3dca6")
const STEEL := Color("b9c1cc")

const W := 1.22
const D := 0.94
const GLASS_TOP := 1.38
const RAIL := 1.335
const HANG := 1.075                 # the tips of the claw when it's up
const LOW := 0.655                  # and when it's down
const STICK := Vector3(0.30, 0.575, 0.545)
const TRAY := Vector3(-0.38, 0.235, 0.40)

static var _mesh := {}
static var _glass: StandardMaterial3D


static func cached(key: String, fill: Callable) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		fill.call(k)
		k.soften()
		_mesh[key] = k.commit()
	return _mesh[key]


static func glass() -> StandardMaterial3D:
	if _glass == null:
		_glass = LivelyLooks.glass().duplicate()
		_glass.albedo_color = Color(0.86, 0.97, 1.0, 0.10)
		_glass.cull_mode = BaseMaterial3D.CULL_BACK
	return _glass


## For the picture in the lists: all of it, with a few things in it.
static func build(k: MeshKit, kind: String) -> bool:
	if kind != ClawData.KIND:
		return false
	body(k)
	crab(k)
	bulbs(k)
	for part: Array in [[claw_body, Vector3(0.06, HANG, 0)], [stick, STICK]]:
		_put(k, part[0], Transform3D(Basis.IDENTITY, part[1]))
	for i in 3:
		_put(k, finger, Transform3D(finger_turn(i, 0.7), Vector3(0.06, HANG, 0) + finger_at(i)))
	return true


static func _put(k: MeshKit, fill: Callable, at: Transform3D) -> void:
	var from := k.verts.size()
	fill.call(k)
	for i in range(from, k.verts.size()):
		k.verts[i] = at * k.verts[i]
		k.norms[i] = at.basis * k.norms[i]


static func body(k: MeshKit) -> void:
	# A fat round box on four feet.
	for x: float in [-0.46, 0.46]:
		for z: float in [-0.32, 0.32]:
			k.blob(Vector3(x, 0.045, z), Vector3(0.085, 0.055, 0.085), DEEP, 7, 14)
	RoundLooks._board(k, Vector3(0, 0.30, 0), Vector3(W, 0.50, D), 0.20, 0.075, TEAL)
	RoundLooks._board(k, Vector3(0, 0.555, 0), Vector3(W + 0.05, 0.070, D + 0.05), 0.22, 0.030, CREAM)
	# Waves of cream along its front.
	for i in 7:
		if i < 2:
			continue                         # the tray is there
		k.blob(Vector3(-0.45 + i * 0.15, 0.135 + 0.012 * (i % 2), D * 0.5 - 0.004), Vector3(0.085, 0.050, 0.020), CREAM, 7, 14)
	# The tray where things come out: a dark mouth with a round lip.
	Homely._soft(k, TRAY + Vector3(0, 0.0, 0.062), Vector3(0.310, 0.270, 0.040), 0.018, CREAM)
	Homely._soft(k, TRAY + Vector3(0, 0.006, 0.072), Vector3(0.246, 0.200, 0.040), 0.017, INK)
	Homely._soft(k, TRAY + Vector3(0, -0.108, 0.105), Vector3(0.300, 0.045, 0.100), 0.020, CREAM)
	# A shelf for the stick and a big button.
	RoundLooks._board(k, Vector3(0.24, 0.535, D * 0.5 + 0.050), Vector3(0.46, 0.070, 0.190), 0.080, 0.028, CORAL)
	k.rod(STICK, STICK + Vector3(0, 0.014, 0), 0.046, 0.040, 16, INK)
	k.rod(Vector3(0.12, 0.560, 0.545), Vector3(0.12, 0.584, 0.545), 0.046, 0.044, 18, CREAM)
	k.blob(Vector3(0.12, 0.586, 0.545), Vector3(0.036, 0.020, 0.036), PINK, 7, 16)
	# A slot for coins.
	Homely._soft(k, Vector3(0.24, 0.345, D * 0.5 + 0.004), Vector3(0.120, 0.150, 0.030), 0.013, BRASS)
	Homely._soft(k, Vector3(0.24, 0.370, D * 0.5 + 0.016), Vector3(0.016, 0.066, 0.016), 0.006, INK)
	# Sand on the floor inside, with the hole in its corner.
	var sand_y := ClawData.FLOOR - 0.006
	var hole := ClawData.HOME
	for box: Array in [[-0.55, 0.55, -0.41, hole.y - 0.10], [hole.x + 0.10, 0.55, hole.y - 0.10, 0.41]]:
		Homely._soft(k, Vector3((box[0] + box[1]) * 0.5, sand_y - 0.02, (box[2] + box[3]) * 0.5), Vector3(box[1] - box[0], 0.042, box[3] - box[2]), 0.008, SAND)
	k.box(Vector3(hole.x + 0.005, sand_y - 0.005, hole.y + 0.01), Vector3(0.20, 0.010, 0.21), INK)
	for at: Array in [[Vector3(hole.x - 0.01, sand_y + 0.030, hole.y - 0.105), Vector3(0.235, 0.085, 0.022)], [Vector3(hole.x + 0.105, sand_y + 0.030, hole.y + 0.03), Vector3(0.022, 0.085, 0.270)]]:
		Homely._soft(k, at[0], at[1], 0.010, CORAL)
	for i in 9:                              # a few shells
		var at := Vector3(0.50 * sin(i * 2.4 + 0.6), sand_y + 0.006, 0.34 * cos(i * 3.9))
		if Vector2(at.x, at.z).distance_to(hole) > 0.24:
			k.blob(at, Vector3(0.018, 0.010, 0.016), [PINK, CREAM, Color("d9c3e8")][i % 3], 4, 8)
	# Posts at the corners and a round frame on top.
	for x: float in [-0.545, 0.545]:
		for z: float in [-0.405, 0.405]:
			k.rod(Vector3(x, 0.58, z), Vector3(x, GLASS_TOP + 0.01, z), 0.030, 0.030, 12, CREAM)
	RoundLooks._board(k, Vector3(0, GLASS_TOP + 0.030, 0), Vector3(W + 0.05, 0.075, D + 0.05), 0.22, 0.030, CREAM)
	# The rails the claw hangs from.
	for z: float in [-0.355, 0.355]:
		k.rod(Vector3(-0.53, RAIL, z), Vector3(0.53, RAIL, z), 0.014, 0.014, 9, STEEL)


## The roof is a crab that looks at whoever comes.
static func crab(k: MeshKit) -> void:
	KitchenLooks.profile(k, Vector3(0, GLASS_TOP + 0.060, 0), [Vector2(0.0, 0.0), Vector2(0.535, 0.0), Vector2(0.556, 0.030), Vector2(0.552, 0.085), Vector2(0.505, 0.165), Vector2(0.410, 0.235), Vector2(0.270, 0.280), Vector2(0.120, 0.300), Vector2(0.0, 0.304)], CORAL, 0.76, 36)
	k.blob(Vector3(0, GLASS_TOP + 0.235, 0.0), Vector3(0.345, 0.155, 0.265), SHELL, 12, 26)
	for i in 5:
		k.blob(Vector3(-0.20 + 0.10 * i, GLASS_TOP + 0.355 - 0.022 * absf(i - 2.0), -0.04 + 0.05 * (i % 2)), Vector3(0.030, 0.016, 0.030), CORAL, 5, 10)
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(s * 0.135, GLASS_TOP + 0.300, 0.190), Vector3(s * 0.150, GLASS_TOP + 0.440, 0.215), 0.026, 0.022, 10, CORAL)
		k.blob(Vector3(s * 0.152, GLASS_TOP + 0.480, 0.220), Vector3(0.066, 0.070, 0.062), Color("fffaf0"), 10, 18)
		k.blob(Vector3(s * 0.146, GLASS_TOP + 0.476, 0.268), Vector3(0.032, 0.040, 0.020), INK, 8, 14)
		k.blob(Vector3(s * 0.146 - 0.010, GLASS_TOP + 0.492, 0.286), Vector3.ONE * 0.010, Color("ffffff"), 5, 8)
		k.blob(Vector3(s * 0.255, GLASS_TOP + 0.190, 0.305), Vector3(0.048, 0.028, 0.020), PINK, 6, 12)
		# The arms come round to the front, each with a fat pincer.
		Homely._path(k, [Vector3(s * 0.46, GLASS_TOP + 0.13, 0.10), Vector3(s * 0.575, GLASS_TOP + 0.20, 0.20), Vector3(s * 0.545, GLASS_TOP + 0.290, 0.31)], 0.040, CORAL)
		k.blob(Vector3(s * 0.530, GLASS_TOP + 0.345, 0.325), Vector3(0.082, 0.072, 0.062), CORAL, 9, 16)
		for t: float in [-1.0, 1.0]:
			var tip := Vector3(s * 0.530 + t * 0.040, GLASS_TOP + 0.470, 0.335)
			k.rod(Vector3(s * 0.530 + t * 0.046, GLASS_TOP + 0.370, 0.325), tip + Vector3(t * 0.016, -0.02, 0), 0.040, 0.026, 11, SHELL if t * s < 0.0 else CORAL)
			k.blob(tip + Vector3(t * 0.014, -0.014, 0), Vector3.ONE * 0.027, SHELL if t * s < 0.0 else CORAL, 7, 11)
	# A small smile.
	var last := Vector3.ZERO
	for i in 9:
		var a := lerpf(-0.85, 0.85, i / 8.0)
		var at := Vector3(sin(a) * 0.085, GLASS_TOP + 0.215 - cos(a) * 0.040, 0.352 - 0.02 * absf(sin(a)))
		if i > 0:
			k.rod(last, at, 0.0085, 0.0085, 7, INK, false)
		k.blob(at, Vector3.ONE * 0.0085, INK, 4, 7)
		last = at


static func bulbs(k: MeshKit) -> void:
	for i in 9:
		var x := -0.48 + 0.12 * i
		for z: float in [D * 0.5 + 0.026]:
			k.blob(Vector3(x, GLASS_TOP + 0.030, z), Vector3.ONE * 0.019, MeshKit.glow(Color("ffe3a0"), 0.9), 5, 10)


static func panes(k: MeshKit) -> void:
	for side: Array in [[Vector3(0, 0, 0.415), Vector3(1.06, 0, 0)], [Vector3(0, 0, -0.415), Vector3(1.06, 0, 0)], [Vector3(0.555, 0, 0), Vector3(0, 0, 0.78)], [Vector3(-0.555, 0, 0), Vector3(0, 0, 0.78)]]:
		var a: Vector3 = side[0] - side[1] * 0.5
		var b: Vector3 = side[0] + side[1] * 0.5
		var low := Vector3.UP * 0.585
		var high := Vector3.UP * (GLASS_TOP + 0.005)
		k.quad_out(a + low, b + low, b + high, a + high, Color.WHITE, Vector3(0, 1.0, 0))


static func stick(k: MeshKit) -> void:
	k.rod(Vector3(0, 0.0, 0), Vector3(0, 0.105, 0), 0.012, 0.011, 9, STEEL)
	k.blob(Vector3(0, 0.125, 0), Vector3.ONE * 0.036, CORAL, 9, 16)


static func bar(k: MeshKit) -> void:
	k.rod(Vector3(0, 0, -0.37), Vector3(0, 0, 0.37), 0.015, 0.015, 9, STEEL)
	for z: float in [-0.355, 0.355]:
		Homely._soft(k, Vector3(0, 0, z), Vector3(0.060, 0.042, 0.034), 0.014, CORAL)


static func trolley(k: MeshKit) -> void:
	Homely._soft(k, Vector3(0, -0.012, 0), Vector3(0.095, 0.050, 0.085), 0.020, CORAL)


static func cable(k: MeshKit) -> void:
	k.rod(Vector3.ZERO, Vector3.UP, 0.0055, 0.0055, 7, INK, false)


## The origin is between the tips of its fingers.
static func claw_body(k: MeshKit) -> void:
	k.rod(Vector3(0, 0.165, 0), Vector3(0, 0.200, 0), 0.026, 0.012, 14, BRASS)
	k.blob(Vector3(0, 0.150, 0), Vector3(0.050, 0.030, 0.050), BRASS, 8, 18)
	k.hoop(Vector3(0, 0.140, 0), 0.046, 0.006, BRASS.darkened(0.15), Basis.IDENTITY, 18, 6)


static func finger_at(i: int) -> Vector3:
	return Vector3(sin(TAU * i / 3.0), 0, cos(TAU * i / 3.0)) * 0.036 + Vector3.UP * 0.142


## open 0 to 1
static func finger_turn(i: int, open: float) -> Basis:
	return Basis(Vector3.UP, TAU * i / 3.0) * Basis(Vector3.RIGHT, -lerpf(-0.10, 0.62, open))


## Hangs from the origin and bends in at the end, outwards is +Z.
static func finger(k: MeshKit) -> void:
	var points := [Vector3(0, 0, 0), Vector3(0, -0.035, 0.030), Vector3(0, -0.085, 0.036), Vector3(0, -0.125, 0.012), Vector3(0, -0.142, -0.016)]
	for i in 4:
		k.rod(points[i], points[i + 1], 0.0125 - i * 0.0015, 0.0110 - i * 0.0015, 9, STEEL, false)
		k.blob(points[i + 1], Vector3.ONE * (0.0112 - i * 0.0015), STEEL, 5, 9)
	k.blob(points[0], Vector3.ONE * 0.014, BRASS, 6, 10)
	k.blob(points[4], Vector3(0.013, 0.008, 0.010), CORAL, 5, 9)
