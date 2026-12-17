class_name SubToolModels
extends RefCounted
## Round brass and walnut tools for the Walnut. Each part is its own mesh so the
## joints can turn; every mesh is built once and shared by all ships.

const BRASS := WalnutModel.BRASS
const COPPER := WalnutModel.COPPER
const WOOD := WalnutModel.WALNUT
const DARK := WalnutModel.DARK_WOOD
const RIM := WalnutModel.RIM
const UPPER := 0.62                  # shoulder to elbow
const LOWER := 0.56                  # elbow to wrist
const BIT := 0.36                    # length of the drill's cone

static var _meshes := {}
static var _glass: ShaderMaterial
static var _water: StandardMaterial3D


static func _make(key: String, build: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var kit := MeshKit.new()
		build.call(kit)
		_meshes[key] = kit.commit()
	return _meshes[key]


static func part(parent: Node3D, key: String, build: Callable, material: Material = null) -> MeshInstance3D:
	var node := WalnutModel.mesh(parent, _make(key, build), material)
	return node


static func glass() -> ShaderMaterial:
	if _glass == null:
		_glass = ShaderMaterial.new()
		_glass.shader = preload("res://shaders/homely_glass.gdshader")
		_glass.render_priority = 2
	return _glass


static func water() -> StandardMaterial3D:
	if _water == null:
		_water = StandardMaterial3D.new()
		_water.albedo_color = Color(0.42, 0.78, 0.86, 0.32)
		_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_water.roughness = 0.12
		_water.cull_mode = BaseMaterial3D.CULL_DISABLED
		_water.render_priority = 1
	return _water


## A ring of rods, for collars and bands.
static func band(k: MeshKit, at: Vector3, r: float, thick: float, col: Color, turn := Basis.IDENTITY, sides := 12) -> void:
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		k.rod(at + turn * Vector3(cos(a), sin(a), 0) * r, at + turn * Vector3(cos(b), sin(b), 0) * r, thick, thick, 5, col, false)


# ------------------------------------------------------------------ arm

static func shoulder(k: MeshKit) -> void:
	# A round brass socket that sits snug against the keel.
	k.blob(Vector3(0, 0.07, 0.02), Vector3(0.17, 0.09, 0.15), DARK, 4, 10)
	band(k, Vector3(0, 0.03, 0.02), 0.15, 0.022, BRASS, Basis(Vector3.RIGHT, PI / 2))
	k.blob(Vector3.ZERO, Vector3.ONE * 0.105, BRASS, 5, 10)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(0.1 * s, 0.0, 0.0), Vector3(0.035, 0.06, 0.06), COPPER, 3, 6)


static func upper(k: MeshKit) -> void:
	k.rod(Vector3.ZERO, Vector3(0, 0, -UPPER), 0.064, 0.052, 9, WOOD)
	for z: float in [-0.12, -UPPER + 0.1]:
		band(k, Vector3(0, 0, z), 0.064 - absf(z) * 0.02, 0.016, BRASS)
	# A little copper pipe along the top, for the look of a working arm.
	k.rod(Vector3(0, 0.06, -0.06), Vector3(0, 0.052, -UPPER + 0.06), 0.014, 0.014, 5, COPPER)
	k.blob(Vector3(0, 0, -UPPER), Vector3.ONE * 0.078, BRASS, 4, 9)


static func lower(k: MeshKit) -> void:
	k.rod(Vector3.ZERO, Vector3(0, 0, -LOWER), 0.05, 0.044, 9, COPPER)
	band(k, Vector3(0, 0, -LOWER * 0.5), 0.05, 0.014, BRASS)
	k.rod(Vector3(0, 0, -LOWER + 0.03), Vector3(0, 0, -LOWER - 0.02), 0.07, 0.074, 10, BRASS)


static func palm(k: MeshKit) -> void:
	k.blob(Vector3(0, 0, -0.04), Vector3(0.095, 0.095, 0.075), BRASS, 4, 10)
	k.blob(Vector3(0, 0, -0.1), Vector3(0.055, 0.055, 0.03), DARK, 3, 8)


## One curled finger, pointing along -Z from its knuckle, bending in toward -Y.
static func finger(k: MeshKit) -> void:
	var points := [Vector3.ZERO, Vector3(0, 0.03, -0.1), Vector3(0, 0.0, -0.19), Vector3(0, -0.06, -0.24)]
	for i in points.size() - 1:
		k.rod(points[i], points[i + 1], 0.03 - i * 0.004, 0.026 - i * 0.004, 7, BRASS if i < 2 else COPPER)
	k.blob(Vector3.ZERO, Vector3.ONE * 0.036, COPPER, 3, 7)
	k.blob(points[-1], Vector3(0.026, 0.026, 0.03), RIM, 3, 7)


# ------------------------------------------------------------------ drill

static func drill_body(k: MeshKit) -> void:
	# A chubby brass barrel with a glass window on top.
	k.rod(Vector3(0, 0, 0.12), Vector3(0, 0, -0.14), 0.13, 0.125, 14, BRASS)
	k.blob(Vector3(0, 0, 0.13), Vector3(0.13, 0.13, 0.06), BRASS.darkened(0.1), 4, 14)
	for z: float in [0.07, -0.07]:
		band(k, Vector3(0, 0, z), 0.133, 0.018, COPPER, Basis.IDENTITY, 14)
	k.rod(Vector3(0, 0, -0.14), Vector3(0, 0, -0.18), 0.09, 0.07, 12, COPPER)
	band(k, Vector3(0, 0.12, 0.0), 0.075, 0.016, COPPER, Basis(Vector3.RIGHT, PI / 2), 12)
	# Bracket back to the hull.
	k.rod(Vector3(0, 0, 0.14), Vector3(-0.2, 0.06, 0.26), 0.04, 0.034, 7, COPPER)
	k.blob(Vector3(-0.2, 0.06, 0.26), Vector3.ONE * 0.055, BRASS, 3, 7)


static func drill_dome(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.12, 0.0), Vector3(0.075, 0.07, 0.075), Color(0.8, 0.95, 0.95), 4, 10)


static func sparks(k: MeshKit) -> void:
	for i in 5:
		var a := i * 2.4
		var at := Vector3(cos(a) * 0.03, 0.13 + 0.02 * (i % 3), sin(a) * 0.03)
		k.blob(at, Vector3.ONE * (0.013 + 0.005 * (i % 2)), MeshKit.glow(Color("ffd27a"), 1.0), 2, 5)


static func bit(k: MeshKit) -> void:
	k.rod(Vector3.ZERO, Vector3(0, 0, -BIT), 0.075, 0.012, 12, BRASS.lightened(0.05))
	# A round spiral ridge that shows when it turns.
	var last := Vector3(0.078, 0, -0.01)
	for i in range(1, 22):
		var t := i / 21.0
		var r := lerpf(0.078, 0.016, t)
		var a := t * TAU * 2.4
		var next := Vector3(cos(a) * r, sin(a) * r, -t * (BIT - 0.02))
		k.rod(last, next, 0.017 * (1.0 - t * 0.5), 0.017 * (1.0 - t * 0.5), 5, COPPER, false)
		last = next
	k.blob(Vector3(0, 0, -BIT), Vector3.ONE * 0.02, RIM, 3, 6)


# ------------------------------------------------------------------ bowl

static func bowl_frame(k: MeshKit) -> void:
	# Brass rim, a little hatch hinge and the bracket that holds it to the hull.
	band(k, Vector3(0, 0.17, 0), 0.105, 0.022, BRASS, Basis(Vector3.RIGHT, PI / 2), 14)
	band(k, Vector3(0, -0.17, 0), 0.085, 0.02, BRASS, Basis(Vector3.RIGHT, PI / 2), 12)
	k.rod(Vector3(0, -0.17, 0), Vector3(0, -0.22, 0), 0.09, 0.06, 12, DARK)
	k.rod(Vector3(0.15, -0.05, 0.08), Vector3(0.31, 0.02, 0.2), 0.034, 0.03, 7, COPPER)
	k.rod(Vector3(0, -0.2, 0), Vector3(0.22, -0.12, 0.16), 0.03, 0.03, 7, COPPER)
	k.blob(Vector3(0.31, 0.02, 0.2), Vector3.ONE * 0.05, BRASS, 3, 7)
	k.blob(Vector3(0.1, 0.18, 0.0), Vector3(0.025, 0.025, 0.04), COPPER, 3, 6)


static func bowl_glass(k: MeshKit) -> void:
	k.blob(Vector3.ZERO, Vector3(0.2, 0.19, 0.2), Color(0.9, 1.0, 1.0), 7, 16)


static func bowl_water(k: MeshKit) -> void:
	k.blob(Vector3(0, -0.02, 0), Vector3(0.18, 0.15, 0.18), Color.WHITE, 6, 14)


static func hatch(k: MeshKit) -> void:
	# Hinged at its own origin, the lid lies along -X.
	k.rod(Vector3(-0.1, 0, 0), Vector3(-0.1, 0.02, 0), 0.09, 0.085, 14, BRASS)
	k.blob(Vector3(-0.1, 0.035, 0), Vector3(0.025, 0.02, 0.025), COPPER, 3, 6)


static func scoop(k: MeshKit) -> void:
	# A round net on a short handle, pivoting at the origin, pointing along -Z.
	k.rod(Vector3.ZERO, Vector3(0, 0, -0.36), 0.018, 0.015, 6, DARK)
	band(k, Vector3(0, 0, -0.46), 0.1, 0.014, BRASS, Basis(Vector3.RIGHT, PI / 2), 12)
	for i in 8:
		var a := TAU * i / 8.0
		var edge := Vector3(0, 0, -0.46) + Vector3(cos(a), 0, sin(a)) * 0.1
		k.rod(edge, Vector3(0, -0.08, -0.46), 0.006, 0.006, 3, LINEN_NET, false)
	k.blob(Vector3(0, -0.07, -0.46), Vector3(0.05, 0.03, 0.05), LINEN_NET, 3, 7)


const LINEN_NET := Color("e9d4aa")
