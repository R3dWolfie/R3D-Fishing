class_name DeliveryLooks
## The crate with its flag and tin, the round boat and the parcels on it.

const WOOD := Color("b57a52")
const HONEY := Color("d9a36d")
const BARK := Color("6d463b")
const CREAM := Color("fdeccb")
const CORAL := Color("e8705c")
const SEA := Color("4f93b8")
const TIN := Color("9fb9bf")
const GOLD := Color("f2c24c")
const PAPER := [Color("d8b083"), Color("e6c79b"), Color("c99a6b")]
const TIN_AT := Vector3(0.47, 0.88, 0.20)
const POLE := Vector3(-0.66, 0.0, -0.34)

## The boat's own space: -Z is ahead when it rows, +X looks at the crate when it lies still.
const SEAT := Vector3(0.0, 0.62, 0.62)
const DRAFT := -0.10
## Where parcels lie in it, with their size.
const PARCELS := [[Vector3(-0.27, 0.62, -0.36), 0.44, 0.2], [Vector3(0.27, 0.60, -0.42), 0.40, -0.3], [Vector3(0.0, 0.60, -0.92), 0.42, 0.5],
	[Vector3(0.02, 0.98, -0.52), 0.36, 0.9], [Vector3(-0.24, 0.55, 1.22), 0.32, 0.3], [Vector3(0.24, 0.55, 1.18), 0.34, -0.5]]

static var _mesh := {}


static func cached(key: String, build_it: Callable) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		_mesh[key] = k.commit()
	return _mesh[key]


## Pieces.plain: the whole crate for its picture, or its parts for the world.
static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		DeliveryData.CRATE:
			_crate(k)
			_parcel(k, Vector3(-0.42, 0.98, -0.06), 0.40, 0.2, 0)
			_parcel(k, Vector3(0.02, 0.96, 0.02), 0.36, -0.35, 1)
			_flag(k)
		"delivery_crate_body":
			_crate(k)
		"delivery_crate_flag":
			k.parts = true
			_flag(k)
		_:
			return false
	return true


static func _crate(k: MeshKit) -> void:
	# A wide open box of fat rounded boards on two runners.
	for x: float in [-0.52, 0.52]:
		Homely._soft(k, Vector3(x, 0.07, 0), Vector3(0.16, 0.14, 0.92), 0.05, BARK)
	Homely._soft(k, Vector3(0, 0.18, 0), Vector3(1.42, 0.10, 0.84), 0.03, HONEY.darkened(0.12))
	for i in 3:
		var y := 0.32 + i * 0.205
		var tone := (WOOD if i % 2 else HONEY).lightened(0.02 * i)
		for z: float in [-0.41, 0.41]:
			Homely._soft(k, Vector3(0, y, z), Vector3(1.48, 0.19, 0.075), 0.03, tone)
		for x: float in [-0.71, 0.71]:
			Homely._soft(k, Vector3(x, y, 0), Vector3(0.075, 0.19, 0.80), 0.03, tone.darkened(0.05))
	for x: float in [-0.72, 0.72]:
		for z: float in [-0.42, 0.42]:
			k.rod(Vector3(x, 0.10, z), Vector3(x, 0.86, z), 0.068, 0.062, 12, BARK)
			k.blob(Vector3(x, 0.87, z), Vector3(0.078, 0.055, 0.078), HONEY, 7, 12)
	# Straw, so nothing rattles.
	k.blob(Vector3(0, 0.60, 0), Vector3(0.68, 0.10, 0.36), Color("e8cd84"), 7, 18)
	# A round painted boat on the front.
	k.blob(Vector3(-0.12, 0.53, 0.455), Vector3(0.235, 0.235, 0.022), CREAM, 9, 24)
	k.blob(Vector3(-0.12, 0.47, 0.476), Vector3(0.145, 0.055, 0.012), CORAL, 7, 16)
	k.blob(Vector3(-0.12, 0.42, 0.474), Vector3(0.175, 0.022, 0.012), SEA, 5, 14)
	k.rod(Vector3(-0.13, 0.50, 0.482), Vector3(-0.13, 0.67, 0.482), 0.010, 0.010, 6, BARK)
	k.tri_out(Vector3(-0.115, 0.66, 0.486), Vector3(-0.115, 0.53, 0.486), Vector3(0.0, 0.54, 0.486), SEA, Vector3(-0.1, 0.56, 0.0))
	# A shelf across the corner with the tin on it.
	Homely._soft(k, Vector3(0.47, 0.835, 0.20), Vector3(0.44, 0.07, 0.42), 0.03, HONEY)
	k.rod(TIN_AT, TIN_AT + Vector3.UP * 0.17, 0.125, 0.125, 20, TIN)
	k.blob(TIN_AT + Vector3.UP * 0.175, Vector3(0.132, 0.032, 0.132), TIN.lightened(0.18), 6, 20)
	k.box(TIN_AT + Vector3(0, 0.206, 0), Vector3(0.09, 0.006, 0.020), Color("3d4b52"))
	k.blob(TIN_AT + Vector3(0, 0.085, 0.122), Vector3(0.050, 0.050, 0.014), GOLD, 6, 14)
	k.rod(POLE, POLE + Vector3.UP * 2.16, 0.042, 0.034, 10, WOOD)
	k.blob(POLE + Vector3.UP * 2.19, Vector3.ONE * 0.058, GOLD, 7, 12)


## A pennant in two colours. The cloth shader moves it.
static func _flag(k: MeshKit) -> void:
	var steps := 7
	for i in steps:
		var a := float(i) / steps
		var b := float(i + 1) / steps
		var x0 := POLE.x + 0.04 + a * 0.66
		var x1 := POLE.x + 0.04 + b * 0.66
		var h0 := 0.20 * (1.0 - a * 0.72)
		var h1 := 0.20 * (1.0 - b * 0.72)
		var z0 := POLE.z + 0.035 * sin(a * 5.0)
		var z1 := POLE.z + 0.035 * sin(b * 5.0)
		var tone := CORAL if i % 4 < 2 else CREAM
		k.fin(Vector3(x0, 1.92 + h0, z0), Vector3(x0, 1.92 - h0, z0), Vector3(x1, 1.92 - h1, z1), tone)
		k.fin(Vector3(x0, 1.92 + h0, z0), Vector3(x1, 1.92 - h1, z1), Vector3(x1, 1.92 + h1, z1), tone)


static func _parcel(k: MeshKit, at: Vector3, size: float, turn: float, tint: int) -> void:
	var b := Basis(Vector3.UP, turn)
	var tone: Color = PAPER[tint % PAPER.size()]
	Homely._soft(k, at, Vector3(size, size * 0.78, size * 0.92), size * 0.13, tone, b)
	var string: Color = [CORAL, SEA, CREAM][tint % 3]
	Homely._soft(k, at, Vector3(size * 1.03, size * 0.805, size * 0.10), 0.008, string, b)
	Homely._soft(k, at, Vector3(size * 0.10, size * 0.805, size * 0.95), 0.008, string, b)
	for s: float in [-1.0, 1.0]:
		k.blob(at + b * Vector3(s * size * 0.12, size * 0.42, 0), Vector3(size * 0.13, size * 0.05, size * 0.075), string, 5, 10)


static func parcel(tint: int) -> ArrayMesh:
	return cached("parcel%d" % (tint % 3), func(k: MeshKit) -> void: _parcel(k, Vector3.ZERO, 1.0, 0.0, tint))


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, Pieces.plain("delivery_crate_body"))
	var flag := base._mesh(root, Pieces.plain("delivery_crate_flag"), Scenery.moving(Scenery.Motion.CLOTH))
	base._wind_mesh(p, flag)
	base._block(body, Vector3(0, 0.44, 0), Vector3(1.52, 0.88, 0.90))
	base._block(body, POLE + Vector3.UP * 1.5, Vector3(0.12, 1.3, 0.12))
	var inside := Node3D.new()
	root.add_child(inside)
	p.parts["parcels"] = inside


## Parcels for what waits in it, and coins beside a full tin.
static func dress(base: Base, p: Base.Piece) -> void:
	var inside: Node3D = p.parts.get("parcels")
	if inside == null:
		return
	var n := 0
	for item: String in p.data.get("items", {}):
		n += int(p.data.items[item])
	var look := [clampi(ceili(n / 22.0), 0, 5), clampi(ceili(DeliveryData.till(p) / 60.0), 0, 6)]
	if look == p.parts.get("parcels_look", []):
		return
	p.parts["parcels_look"] = look
	for old: Node in inside.get_children():
		old.queue_free()
	var spots := [Vector3(-0.42, 0.78, -0.10), Vector3(0.02, 0.76, -0.16), Vector3(-0.18, 0.74, 0.20), Vector3(0.44, 0.70, -0.20), Vector3(-0.24, 1.06, -0.06)]
	for i: int in look[0]:
		var one := base._mesh(inside, parcel(i))
		one.position = spots[i]
		one.rotation.y = [0.2, -0.35, 0.6, 0.1, -0.2][i]
		one.scale = Vector3.ONE * [0.40, 0.36, 0.33, 0.30, 0.34][i]
	for i: int in look[1]:
		var coin := base._mesh(inside, FarmStandLooks._coin())
		coin.position = TIN_AT + Vector3(-0.185 + 0.02 * (i % 2), 0.0 + 0.022 * i, 0.10)
		coin.scale = Vector3.ONE * 1.15


# ------------------------------------------------------------------ the boat

static func boat() -> ArrayMesh:
	return cached("boat", func(k: MeshKit) -> void:
		var steps := 32
		# A nearly round tub: a cream band, a blue belly and a fat rail.
		var hull := func(a: float, t: float) -> Vector3:
			var r: float = [0.55, 0.90, 1.0, 1.0][int(t)]
			var y: float = [-0.24, -0.02, 0.32, 0.52][int(t)]
			return Vector3(cos(a) * 1.02 * r, y + (0.10 * absf(sin(a)) if t > 1.0 else 0.0), sin(a) * 1.62 * r)
		for i in steps:
			var a := TAU * i / steps
			var b := TAU * (i + 1) / steps
			for t in 3:
				var tone: Color = [SEA.darkened(0.12), SEA, CREAM][t]
				k.quad_out(hull.call(a, t + 1), hull.call(b, t + 1), hull.call(b, t), hull.call(a, t), tone, Vector3(0, 0.2, 0))
			var one: Vector3 = hull.call(a, 3)
			var two: Vector3 = hull.call(b, 3)
			var in_one := Vector3(one.x * 0.86, 0.26, one.z * 0.86)
			var in_two := Vector3(two.x * 0.86, 0.26, two.z * 0.86)
			k.quad_out(one * Vector3(0.95, 1, 0.95), two * Vector3(0.95, 1, 0.95), in_two, in_one, HONEY.darkened(0.12), one * 2.0)
			k.tri_out(Vector3(0, 0.26, 0), in_one, in_two, HONEY.darkened(0.05 if i % 2 else 0.12), Vector3(0, -1, 0))
			k.rod(one, two, 0.078, 0.078, 9, CORAL)
			k.blob(one, Vector3.ONE * 0.078, CORAL, 5, 9)
		# A bench with a cushion.
		Homely._soft(k, Vector3(0, 0.42, SEAT.z), Vector3(1.50, 0.12, 0.42), 0.05, WOOD)
		k.blob(Vector3(0, 0.52, SEAT.z), Vector3(0.36, 0.075, 0.22), GOLD, 7, 16)
		# Two fenders on ropes at each side, for bumping into piers.
		for s: float in [-1.0, 1.0]:
			for z: float in [-0.55, 0.55]:
				var x := s * 1.02 * sqrt(1.0 - (z / 1.62) ** 2)
				k.rod(Vector3(x * 1.02, 0.56, z), Vector3(x * 1.10, 0.34, z), 0.014, 0.014, 6, CREAM)
				k.blob(Vector3(x * 1.11, 0.23, z), Vector3(0.095, 0.15, 0.095), CREAM, 8, 12)
				k.blob(Vector3(x * 1.11, 0.23, z), Vector3(0.099, 0.045, 0.099), CORAL, 5, 12)
			k.blob(Vector3(s * 1.0, 0.60, 0.22), Vector3(0.075, 0.09, 0.075), BARK, 7, 10)
		# A lantern on a bent stick at the bow.
		k.rod(Vector3(0, 0.60, -1.52), Vector3(0, 1.36, -1.70), 0.036, 0.030, 9, WOOD)
		k.rod(Vector3(0, 1.36, -1.70), Vector3(0, 1.44, -1.96), 0.030, 0.024, 9, WOOD)
		k.blob(Vector3(0, 1.36, -1.70), Vector3.ONE * 0.034, WOOD, 6, 9)
		k.rod(Vector3(0, 1.44, -1.95), Vector3(0, 1.34, -1.95), 0.008, 0.008, 5, BARK)
		k.blob(Vector3(0, 1.32, -1.95), Vector3(0.095, 0.03, 0.095), BARK, 6, 14)
		k.blob(Vector3(0, 1.09, -1.95), Vector3(0.08, 0.025, 0.08), BARK, 6, 14))


static func lamp() -> ArrayMesh:
	return cached("lamp", func(k: MeshKit) -> void: k.blob(Vector3(0, 1.205, -1.95), Vector3(0.098, 0.115, 0.098), MeshKit.glow(Color("ffd591"), 0.8), 8, 14))


## Nobody we know: somebody round with a cap.
static func skipper() -> Dictionary:
	var out := Wardrobe.of_animal("rhino")
	out.body = "ball"
	out.pattern = "belly"
	out.eye_style = "button"
	out.cheeks = "blush"
	out.voice = -1
	out.wear = {"top": ["striped_shirt", 13], "hat": ["beanie", 1]}
	return out
