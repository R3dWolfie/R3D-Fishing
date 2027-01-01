class_name WasherLooks
extends RefCounted
## A round-shouldered dishwasher with a porthole. The door is a fat ring with glass in it.

const WINDOW := Vector3(0, 0.50, 0.372)
const HINGE := Vector3(-0.285, 0.50, 0.385)
const TOP := 1.012
const SHELL := Color("9fcfc8")


static func build(k: MeshKit) -> void:
	body(k)
	door(k)
	lamp(k)
	var part := MeshKit.new()
	drum(part)
	for i in part.verts.size():
		k.verts.append(part.verts[i] + WINDOW + Vector3(0, 0, 0.030))
	k.norms.append_array(part.norms)
	k.cols.append_array(part.cols)


static func body(k: MeshKit) -> void:
	for x: float in [-0.32, 0.32]:
		for z: float in [-0.24, 0.24]:
			k.blob(Vector3(x, 0.050, z), Vector3(0.085, 0.060, 0.085), LivelyLooks.BARK, 6, 12)
	Homely._soft(k, Vector3(0, 0.505, 0), Vector3(0.90, 0.88, 0.74), 0.15, SHELL)
	RoundLooks._board(k, Vector3(0, 0.970, 0), Vector3(0.93, 0.070, 0.80), 0.18, 0.030, LivelyLooks.WOOD.lightened(0.12))
	# Behind the glass: dark, with a pale ring.
	_disc(k, WINDOW, [Vector2(0.285, -0.020), Vector2(0.290, 0.008), Vector2(0.272, 0.022), Vector2(0.250, 0.016), Vector2(0.240, 0.004)], LivelyLooks.CREAM)
	_disc(k, WINDOW, [Vector2(0.242, 0.006), Vector2(0.0, 0.004)], Color("4d6b78"))
	# A dial and a small drawer above it.
	Homely._soft(k, Vector3(-0.14, 0.855, 0.366), Vector3(0.40, 0.085, 0.030), 0.013, LivelyLooks.CREAM)
	k.rod(Vector3(0.255, 0.855, 0.355), Vector3(0.255, 0.855, 0.398), 0.042, 0.036, 16, LivelyLooks.CREAM)
	Homely._soft(k, Vector3(0.255, 0.868, 0.400), Vector3(0.011, 0.032, 0.012), 0.005, LivelyLooks.CORAL)
	for i in 3:
		k.blob(Vector3(-0.285 + 0.045 * i, 0.855, 0.383), Vector3(0.011, 0.011, 0.006), LivelyLooks.TEAL, 4, 9)


## A round thing that looks at +Z: rows of (radius, how far out).
static func _disc(k: MeshKit, at: Vector3, rows: Array, col: Color, sides := 36) -> void:
	for j in rows.size() - 1:
		for i in sides:
			var quad: Array[Vector3] = []
			for ask: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var a: float = TAU * ask[0] / sides
				quad.append(at + Vector3(cos(a) * rows[ask[1]].x, sin(a) * rows[ask[1]].x, rows[ask[1]].y))
			k.quad_out(quad[0], quad[1], quad[2], quad[3], col, at - Vector3(0, 0, 0.30))


## In the piece's own space, shut. It turns round HINGE.
static func door(k: MeshKit) -> void:
	k.hoop(WINDOW + Vector3(0, 0, 0.062), 0.240, 0.044, LivelyLooks.HONEY, Basis(Vector3.RIGHT, PI * 0.5), 40, 11)
	for y: float in [-0.10, 0.10]:
		k.rod(HINGE + Vector3(0.0, y - 0.035, 0.020), HINGE + Vector3(0.0, y + 0.035, 0.020), 0.020, 0.020, 9, LivelyLooks.BRASS)
	Homely._path(k, [WINDOW + Vector3(0.235, 0.075, 0.095), WINDOW + Vector3(0.262, 0.055, 0.135), WINDOW + Vector3(0.262, -0.055, 0.135), WINDOW + Vector3(0.235, -0.075, 0.095)], 0.014, LivelyLooks.BRASS)


static func glass(k: MeshKit) -> void:
	_disc(k, WINDOW, [Vector2(0.215, 0.080), Vector2(0.170, 0.108), Vector2(0.095, 0.126), Vector2(0.0, 0.132)], Color.WHITE)


static func lamp(k: MeshKit) -> void:
	k.blob(Vector3(0.355, 0.855, 0.366), Vector3(0.020, 0.020, 0.013), MeshKit.glow(Color("8fe6b0"), 0.9), 5, 11)


## Plates standing in a ring, seen from the front. It turns round Z.
static func drum(k: MeshKit) -> void:
	for i in 5:
		var a := TAU * i / 5.0
		var at := Vector3(cos(a), sin(a), 0) * 0.128
		_disc(k, at + Vector3(0, 0, 0.004 * (i % 2)), [Vector2(0.086, 0.0), Vector2(0.090, 0.010), Vector2(0.080, 0.016), Vector2(0.054, 0.008), Vector2(0.0, 0.008)], [Color("fffaf0"), Color("ffe3d2"), Color("e3f3f0")][i % 3], 20)
	_disc(k, Vector3(0, 0, 0.012), [Vector2(0.050, 0.0), Vector2(0.046, 0.014), Vector2(0.0, 0.018)], LivelyLooks.BRASS, 16)
