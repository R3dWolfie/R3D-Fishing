class_name SmoresLooks
## The cocoa plant at each stage, the sweets, and the toasting stick.

const POD := Color("e3652f")
const POD_TOP := Color("f6a640")
const UNRIPE := Color("b9c45a")
const BARK := Color("8c6247")
const LEAF := Color("4f8a4c")
const YOUNG := Color("cf7c62")          # new cocoa leaves come out pink
const MALLOW := Color("fbf7ef")
const PINK := Color("f8d3dc")
const CHOC := Color("6b3f2c")
const BISCUIT := Color("dc9c55")
const HONEY := Color("e9922b")
const STICK := Color("b0835a")
const ITEMS := ["cocoa_beans", "chocolate", "marshmallow", "honey_biscuit", "toasted_marshmallow", "burnt_marshmallow", "smore"]

static var _meshes := {}


## Garden: the cocoa plant at `step` 0 to 4.
static func crop(k: MeshKit, id: String, step: int) -> bool:
	if id != Smores.CROP:
		return false
	var s: float = [0.30, 0.52, 0.78, 0.94, 1.0][step]
	var ripe := step == 4
	var top := Vector3(0.018, 0.40, -0.012) * s
	# A short, chubby trunk that thickens at the foot.
	k.rod(Vector3.ZERO, top * 0.55, 0.046 * s, 0.032 * s, 8, BARK)
	k.rod(top * 0.55, top, 0.032 * s, 0.02 * s, 8, BARK.lightened(0.06))
	k.blob(Vector3(0, 0.012, 0), Vector3(0.066, 0.03, 0.066) * s, BARK.darkened(0.12), 4, 9)
	# Broad leaves in a round crown: a lower ring that droops a little, an upper one that reaches.
	var leaves := 4 + step * 2
	for i in leaves:
		var a := i * 2.4
		var high := 0.5 + 0.5 * float(i) / leaves
		var at := top * high
		var length_ := (0.15 + 0.07 * (1.0 - high)) * s + 0.04
		var tint := LEAF.lightened(0.06 * (i % 3)) if i < leaves - 2 or step == 0 else YOUNG.lerp(LEAF, 0.45)
		leaf(k, at, a, length_, tint, -0.25 + 0.5 * high)
	for i in 3:
		leaf(k, top, i * 2.1 + 0.5, 0.06 * s + 0.025, YOUNG.lightened(0.08 * i), 0.9)
	if step == 2 or step == 3:
		# Tiny flowers straight on the trunk.
		for i in 4:
			var a := i * 1.9 + 0.4
			var at := top * (0.32 + 0.09 * i) + Vector3(cos(a), 0, sin(a)) * 0.03 * s
			GardenLooks._bloom(k, at, 0.017, Color("fbe3e8"), Color("e48aa0"), 5)
	if step >= 3:
		for i in 3:
			var a := i * 2.1 + 0.6
			var out := Vector3(cos(a), 0, sin(a))
			var foot := top * (0.33 + 0.1 * i) + out * 0.03 * s
			var length_ := (0.17 if ripe else 0.10) * (1.0 - 0.08 * i)
			var tip := foot + out * length_ * 0.35 + Vector3.DOWN * length_
			k.rod(foot - out * 0.012, foot + out * 0.008, 0.008, 0.007, 5, Color("7d8a4a"))
			pod(k, foot + out * 0.008, tip, length_ * 0.36, POD.lerp(Color("d84b33"), 0.2 * i) if ripe else UNRIPE, POD_TOP if ripe else UNRIPE.lightened(0.18))
	return true


## A soft, rounded leaf from `foot` outwards along `angle`. `lift` tips it up or lets it hang.
static func leaf(k: MeshKit, foot: Vector3, angle: float, length_: float, c: Color, lift: float) -> void:
	var out := Vector3(cos(angle), lift, sin(angle)).normalized()
	var soft := Soft.new()
	soft.drop(foot, foot + out * length_, length_ * 0.46, length_ * 0.1, c, true, Vector3.UP)
	soft.limb(foot, foot + out * length_ * 0.7, length_ * 0.035, length_ * 0.02, c.darkened(0.15), false, 5)
	_merge(k, soft)


## A ribbed pod hanging from `top` to its pointed `tip`.
static func pod(k: MeshKit, top: Vector3, tip: Vector3, width: float, c: Color, shoulder: Color) -> void:
	var axis := tip - top
	var side := axis.cross(Vector3.FORWARD if absf(axis.normalized().z) < 0.9 else Vector3.RIGHT).normalized()
	var front := axis.normalized().cross(side)
	const RIBS := 5
	const SIDES := RIBS * 4
	var rings: Array[PackedVector3Array] = []
	for i in 10:
		var t := i / 9.0
		var reach := width * pow(sin(PI * pow(t, 0.78)), 0.72)
		var ring := PackedVector3Array()
		for j in SIDES:
			var a := TAU * j / SIDES
			var lobe := 0.84 + 0.16 * cos(a * RIBS)
			ring.append(top + axis * t + (side * cos(a) + front * sin(a)) * reach * lobe)
		rings.append(ring)
	var middle := top + axis * 0.5
	for i in 9:
		var shade := shoulder.lerp(c, smoothstep(0.0, 0.45, i / 8.0)).darkened(0.08 * maxf(0.0, (i - 5) / 3.0))
		for j in SIDES:
			var n := (j + 1) % SIDES
			var groove := 0.07 * (1.0 - cos(TAU * (j + 0.5) / SIDES * RIBS)) * 0.5
			k.quad_out(rings[i][j], rings[i][n], rings[i + 1][n], rings[i + 1][j], shade.darkened(groove), middle)


## Pack icons and what's held in the paw, about one unit across.
static func item(k: MeshKit, id: String) -> bool:
	match id:
		"cocoa_beans":
			pod(k, Vector3(-0.34, 0.08, -0.06), Vector3(0.30, -0.04, -0.12), 0.21, POD, POD_TOP)
			k.rod(Vector3(-0.44, 0.11, -0.05), Vector3(-0.33, 0.08, -0.06), 0.035, 0.03, 6, Color("7d8a4a"))
			for i in 4:
				var at := Vector3(-0.27 + i * 0.17, -0.25 + 0.03 * (i % 2), 0.2 - 0.04 * (i % 2))
				var bean := Soft.new()
				bean.ball(at, Vector3(0.085, 0.055, 0.06), Color("5a3427").lightened(0.06 * (i % 2)), Basis(Vector3.UP, 0.5 + i))
				bean.ball(at + Vector3(0, 0.045, 0), Vector3(0.05, 0.016, 0.02), Color("8d5a3f"), Basis(Vector3.UP, 0.5 + i), 6)
				_merge(k, bean)
		"chocolate":
			var turn := Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, 0.55)
			Homely._soft(k, Vector3(0, -0.02, 0), Vector3(0.62, 0.08, 0.86), 0.035, CHOC.darkened(0.08), turn)
			for x in 2:
				for z in 3:
					if x == 1 and z == 0:
						continue      # someone had a piece already
					var at := Vector3(-0.15 + 0.3 * x, 0.04, -0.27 + 0.27 * z)
					Homely._soft(k, turn * at, Vector3(0.25, 0.07, 0.22), 0.04, CHOC.lightened(0.05 * ((x + z) % 2)), turn)
			Homely._soft(k, turn * Vector3(0, -0.01, 0.31), Vector3(0.66, 0.13, 0.3), 0.05, Color("d65a4a"), turn)
			Homely._soft(k, turn * Vector3(0, -0.01, 0.31), Vector3(0.67, 0.135, 0.06), 0.03, Color("f3c766"), turn)
		"marshmallow":
			mallow(k, Vector3(-0.2, -0.4, 0.06), Vector3(0.2, 0.3, 0.2), MALLOW, Basis(Vector3.BACK, 0.06))
			mallow(k, Vector3(0.21, -0.4, -0.02), Vector3(0.2, 0.3, 0.2), PINK, Basis(Vector3.UP, 0.4))
			mallow(k, Vector3(0.15, -0.0, 0.02), Vector3(0.19, 0.31, 0.19), MALLOW.darkened(0.02), Basis(Vector3.BACK, PI / 2.0 - 0.12) * Basis(Vector3.UP, 0.3))
		"honey_biscuit":
			for i in 2:
				biscuit(k, Vector3(0.04 * i, -0.26 + i * 0.17, -0.03 * i), 0.36, Basis(Vector3.RIGHT, 0.14 - 0.1 * i) * Basis(Vector3.UP, i * 0.3))
			var drip := Soft.new()
			var top := Basis(Vector3.RIGHT, 0.04)
			drip.ball(top * Vector3(0.06, 0.06, 0.02), Vector3(0.2, 0.035, 0.16), HONEY)
			drip.ball(top * Vector3(0.24, 0.0, 0.1), Vector3(0.05, 0.08, 0.045), HONEY)
			drip.ball(top * Vector3(0.25, -0.08, 0.11), Vector3(0.04, 0.045, 0.04), HONEY.darkened(0.05))
			drip.ball(top * Vector3(0.0, 0.085, 0.07), Vector3(0.07, 0.015, 0.03), HONEY.lightened(0.3))
			_merge(k, drip)
		"toasted_marshmallow", "burnt_marshmallow":
			var burnt := id == "burnt_marshmallow"
			k.rod(Vector3(-0.42, -0.46, 0), Vector3(0.12, 0.08, 0), 0.035, 0.025, 6, STICK)
			var turn := Basis(Vector3.BACK, -PI / 4.0)
			var c := Smores.tint(Smores.BLACK + 0.5) if burnt else Smores.tint(Smores.GOLDEN + 0.8)
			mallow(k, Vector3(0.04, 0.0, 0), Vector3(0.25, 0.32, 0.25), c, turn, c.darkened(0.35 if burnt else 0.28))
			if burnt:
				var peek := Soft.new()
				peek.ball(Vector3(0.21, 0.2, 0.17), Vector3(0.1, 0.07, 0.05), Color("fbefd9"), turn)
				for i in 5:
					peek.ball(Vector3(0.02 + 0.07 * i, 0.03 + 0.07 * i, 0.22 - 0.02 * (i % 2)), Vector3.ONE * 0.022, Color("6e5a52"))
				_merge(k, peek)
			else:
				var shine := Soft.new()
				shine.ball(Vector3(0.12, 0.1, 0.19), Vector3(0.12, 0.08, 0.04), Smores.tint(Smores.GOLDEN - 0.4), turn)
				_merge(k, shine)
		"smore":
			biscuit(k, Vector3(0, -0.3, 0), 0.4, Basis.IDENTITY)
			Homely._soft(k, Vector3(0.02, -0.19, 0.0), Vector3(0.5, 0.07, 0.46), 0.03, CHOC)
			var goo := Soft.new()
			goo.ball(Vector3(0, -0.07, 0), Vector3(0.38, 0.12, 0.36), Smores.tint(Smores.GOLDEN + 1.6))
			goo.ball(Vector3(0.0, -0.04, 0.0), Vector3(0.32, 0.12, 0.3), Smores.tint(Smores.GOLDEN + 0.5))
			for i in 3:
				var a := 0.6 + i * 2.2
				goo.ball(Vector3(cos(a) * 0.33, -0.13, sin(a) * 0.31), Vector3(0.06, 0.09, 0.06), MALLOW.darkened(0.03))
			_merge(k, goo)
			biscuit(k, Vector3(0.02, 0.12, 0.01), 0.4, Basis(Vector3.BACK, 0.08) * Basis(Vector3.RIGHT, -0.06))
		_:
			return false
	return true


## A rounded pillow of a marshmallow, standing on `foot` along the basis' up.
## A rounded pillow of a marshmallow, standing on `foot` along the basis' up. `ends` browns its rims.
static func mallow(k: MeshKit, foot: Vector3, size: Vector3, c: Color, turn := Basis.IDENTITY, ends := Color(0, 0, 0, 0)) -> void:
	var soft := Soft.new()
	var shape := _pillow()
	soft.add(shape, Transform3D(turn * Basis.from_scale(size), foot), c)
	if ends.a > 0.0:
		var local: PackedVector3Array = shape[0]
		for i in local.size():
			soft.cols[i] = c.lerp(ends, smoothstep(0.25, 0.5, absf(local[i].y - 0.5)))
	_merge(k, soft)


static func biscuit(k: MeshKit, at: Vector3, wide: float, turn: Basis) -> void:
	var soft := Soft.new()
	soft.add(_pillow(), Transform3D(turn * Basis.from_scale(Vector3(wide, 0.13, wide)), at), BISCUIT)
	soft.ring(at + turn * Vector3(0, 0.065, 0), Vector2.ONE * wide * 0.97, 0.03, BISCUIT.darkened(0.1), turn)
	for i in 5:
		var a := i * 2.4 + 0.3
		var r := wide * 0.42 * float(i > 0)
		soft.ball(at + turn * Vector3(cos(a) * r, 0.135, sin(a) * r), Vector3(0.018, 0.008, 0.018), BISCUIT.darkened(0.32))
	_merge(k, soft)


static func _pillow() -> Array:
	var profile := PackedVector2Array([Vector2(-0.06, 0), Vector2(-0.04, 0.42), Vector2(0.01, 0.7), Vector2(0.08, 0.88),
		Vector2(0.2, 0.98), Vector2(0.5, 1.02), Vector2(0.8, 0.98), Vector2(0.92, 0.88), Vector2(0.99, 0.7), Vector2(1.04, 0.42), Vector2(1.06, 0)])
	return Soft._turned("smores_pillow", profile, 16)


static func _merge(k: MeshKit, soft: Soft) -> void:
	k.verts.append_array(soft.verts)
	k.norms.append_array(soft.norms)
	k.cols.append_array(soft.cols)


static func cached(key: String, build: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var k := MeshKit.new()
		build.call(k)
		_meshes[key] = k.commit()
	return _meshes[key]


## The stick runs one unit along -Z, so it can be stretched to any fire.
static func shaft() -> ArrayMesh:
	return cached("shaft", func(k: MeshKit) -> void:
		k.rod(Vector3.ZERO, Vector3(0, 0, -0.55), 0.013, 0.011, 6, STICK)
		k.rod(Vector3(0, 0, -0.55), Vector3(0, 0, -1.0), 0.011, 0.007, 6, STICK.lightened(0.08)))


## Where the paw holds it: a little fork with a leaf still on.
static func handle() -> ArrayMesh:
	return cached("handle", func(k: MeshKit) -> void:
		k.rod(Vector3(0, 0, 0.09), Vector3(0, 0, -0.05), 0.017, 0.014, 6, STICK.darkened(0.12))
		k.rod(Vector3(0, 0, -0.02), Vector3(0.05, 0.035, -0.09), 0.007, 0.004, 5, STICK)
		leaf(k, Vector3(0.05, 0.035, -0.09), -1.2, 0.05, LEAF.lightened(0.1), 0.6))


## A marshmallow skewered on the tip, white so the toasting can paint it.
static func stuck() -> ArrayMesh:
	return cached("stuck", func(k: MeshKit) -> void:
		mallow(k, Vector3(0, 0, 0.055), Vector3(0.062, 0.11, 0.062), Color.WHITE, Basis(Vector3.RIGHT, -PI / 2.0)))


static func flame() -> ArrayMesh:
	return cached("flame", func(k: MeshKit) -> void:
		for i in 3:
			var a := i * TAU / 3.0
			var foot := Vector3(cos(a), 0, sin(a)) * 0.018
			k.rod(foot, foot * 0.4 + Vector3.UP * (0.11 + 0.03 * (i % 2)), 0.026, 0.0, 6, MeshKit.glow(Color("ffd25e") if i % 2 else Color("ff9a3c"), 1.0)))
