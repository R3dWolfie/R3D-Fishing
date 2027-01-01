class_name ShedLooks
extends RefCounted
## The tractor's shed: a barrel roof in soft stripes on round posts, a water butt, a plug on a post and a tin
## vane on top, a hen with its own opinion of the wind.

const VANE := Vector3(0, 3.02, 0)
const BULB := Vector3(0, 2.48, 0)


static func build(k: MeshKit) -> void:
	shed(k)
	var part := MeshKit.new()
	vane(part)
	FieldLooks.join(k, part, Transform3D(Basis(Vector3.UP, 0.5), VANE))
	part = MeshKit.new()
	bulb(part)
	FieldLooks.join(k, part, Transform3D(Basis.IDENTITY, BULB))


static func shed(k: MeshKit) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.45, 1.45]:
			k.rod(Vector3(x * 1.30, -0.45, z), Vector3(x * 1.30, 2.32, z), 0.095, 0.080, 11, FieldLooks.BARK)
			k.blob(Vector3(x * 1.30, 0.03, z), Vector3(0.15, 0.09, 0.15), Color("b9b2a6"), 6, 12)
			k.rod(Vector3(x * 1.30, 1.85, z), Vector3(x * 0.92, 2.42, z), 0.045, 0.045, 8, FieldLooks.BARK)
		# Low walls of round boards, and a rail for the trailer to lean on.
		for i in 3:
			Homely._soft(k, Vector3(x * 1.31, 0.16 + 0.24 * i, 0), Vector3(0.085, 0.215, 2.78), 0.038, FieldLooks.HONEY.darkened(0.05 * ((i + int(x > 0.0)) % 2)))
		k.rod(Vector3(x * 1.30, 0.80, -1.42), Vector3(x * 1.30, 0.80, 1.42), 0.055, 0.055, 9, FieldLooks.WOOD)
		k.rod(Vector3(x * 1.30, 2.32, -1.62), Vector3(x * 1.30, 2.32, 1.62), 0.065, 0.065, 9, FieldLooks.WOOD)
	for z: float in [-1.45, 1.45]:
		k.rod(Vector3(-1.30, 2.34, z), Vector3(1.30, 2.34, z), 0.06, 0.06, 9, FieldLooks.WOOD)
	_roof(k)
	# A sunflower of wood over each end.
	for z: float in [-1.66, 1.66]:
		for i in 9:
			var a := TAU * i / 9.0
			k.blob(Vector3(cos(a) * 0.125, 2.60 + sin(a) * 0.125, z), Vector3(0.070, 0.070, 0.022), FieldLooks.HONEY.lightened(0.15), 5, 9)
		k.blob(Vector3(0, 2.60, z), Vector3(0.095, 0.095, 0.045), FieldLooks.BARK, 6, 12)
	# The plug post by the front, with a round face and a curly cord.
	var c := TractorShed.CONSOLE
	k.rod(Vector3(c.x, -0.3, c.z), c, 0.070, 0.060, 10, FieldLooks.MINT)
	Homely._soft(k, c + Vector3(0, 0.05, 0), Vector3(0.28, 0.30, 0.20), 0.085, FieldLooks.CREAM)
	k.blob(c + Vector3(0, 0.07, 0.10), Vector3(0.080, 0.080, 0.020), FieldLooks.BRASS, 6, 14)
	for x: float in [-0.028, 0.028]:
		k.blob(c + Vector3(x, 0.07, 0.122), Vector3(0.014, 0.020, 0.008), FieldLooks.INK, 4, 7)
	var last := c + Vector3(-0.14, -0.02, 0)
	for i in range(1, 15):
		var next := c + Vector3(-0.16 - 0.035 * sin(i * 1.5), -0.02 - 0.045 * i, 0.035 * cos(i * 1.5))
		k.rod(last, next, 0.013, 0.013, 6, FieldLooks.CORAL, false)
		last = next
	# A water butt under the gutter, and three crates for the market boat.
	var b := Vector3(-1.66, 0.0, 0.85)
	KitchenLooks.profile(k, b, [Vector2(0.20, -0.30), Vector2(0.25, 0.0), Vector2(0.29, 0.34), Vector2(0.27, 0.72), Vector2(0.235, 0.72), Vector2(0.235, 0.64)], FieldLooks.WOOD, 1.0, 20)
	for y: float in [0.14, 0.56]:
		k.hoop(b + Vector3.UP * y, 0.275 if y < 0.3 else 0.285, 0.016, FieldLooks.BRASS, Basis.IDENTITY, 24, 6)
	k.blob(b + Vector3.UP * 0.655, Vector3(0.235, 0.012, 0.235), Color("8fd0dc"), 4, 20)
	k.rod(Vector3(-1.58, 2.28, 0.85), Vector3(-1.66, 0.80, 0.85), 0.032, 0.032, 8, FieldLooks.STEEL)
	for i in 3:
		var at := [Vector3(-1.68, 0.14, -0.55), Vector3(-1.68, 0.14, -0.98), Vector3(-1.67, 0.40, -0.76)][i] as Vector3
		for side: float in [-1.0, 1.0]:
			Homely._soft(k, at + Vector3(side * 0.16, 0, 0), Vector3(0.035, 0.24, 0.38), 0.014, FieldLooks.HONEY.darkened(0.05 * i))
			Homely._soft(k, at + Vector3(0, 0, side * 0.18), Vector3(0.34, 0.24, 0.035), 0.014, FieldLooks.HONEY)
		Homely._soft(k, at + Vector3(0, -0.07, 0), Vector3(0.32, 0.06, 0.36), 0.02, FieldLooks.WOOD)


## Half a barrel in coral and cream, with a round lip.
static func _roof(k: MeshKit) -> void:
	var steps := 18
	var bays := 10
	var at := func(i: int, z: float, out: float) -> Vector3:
		var a := PI * (0.045 + 0.91 * i / steps)
		return Vector3(-cos(a) * (1.58 + out), 2.20 + sin(a) * (0.76 + out), z)
	for j in bays:
		var z0 := -1.66 + 3.32 * j / bays
		var z1 := -1.66 + 3.32 * (j + 1) / bays
		var c := FieldLooks.CORAL if j % 2 == 0 else FieldLooks.CREAM
		for i in steps:
			k.quad_out(at.call(i, z0, 0.0), at.call(i + 1, z0, 0.0), at.call(i + 1, z1, 0.0), at.call(i, z1, 0.0), c, Vector3(0, 0.5, (z0 + z1) * 0.5))
			k.quad_out(at.call(i, z0, -0.07), at.call(i + 1, z0, -0.07), at.call(i + 1, z1, -0.07), at.call(i, z1, -0.07), FieldLooks.WOOD.lightened(0.05 * (j % 2)), Vector3(0, 9.0, (z0 + z1) * 0.5))
	for z: float in [-1.66, 1.66]:
		for i in steps:
			k.rod(at.call(i, z, -0.035), at.call(i + 1, z, -0.035), 0.055, 0.055, 9, FieldLooks.HONEY, false)
			k.blob(at.call(i, z, -0.035), Vector3.ONE * 0.055, FieldLooks.HONEY, 5, 9)
		k.blob(at.call(steps, z, -0.035), Vector3.ONE * 0.055, FieldLooks.HONEY, 5, 9)
	for i in [0, steps]:
		k.rod(at.call(i, -1.70, -0.03), at.call(i, 1.70, -0.03), 0.060, 0.060, 9, FieldLooks.STEEL)


## Turns with the wind: a hen made of tin on an arrow.
static func vane(k: MeshKit) -> void:
	k.rod(Vector3(0, -0.10, 0), Vector3(0, 0.20, 0), 0.022, 0.018, 8, FieldLooks.BRASS)
	k.rod(Vector3(0, 0.20, -0.34), Vector3(0, 0.20, 0.34), 0.014, 0.014, 7, FieldLooks.BRASS)
	k.blob(Vector3(0, 0.20, -0.36), Vector3(0.018, 0.042, 0.065), FieldLooks.BRASS, 5, 9)
	k.blob(Vector3(0, 0.34, 0.02), Vector3(0.040, 0.105, 0.135), FieldLooks.CREAM, 7, 14)
	k.blob(Vector3(0, 0.44, -0.095), Vector3(0.034, 0.062, 0.058), FieldLooks.CREAM, 6, 12)
	k.blob(Vector3(0, 0.43, 0.15), Vector3(0.022, 0.085, 0.060), FieldLooks.CREAM.darkened(0.08), 6, 10, 0.0, null)
	for i in 3:
		k.blob(Vector3(0, 0.505 - 0.006 * i, -0.125 + 0.032 * i), Vector3(0.013, 0.025, 0.018), FieldLooks.CORAL, 4, 7)
	k.blob(Vector3(0, 0.435, -0.16), Vector3(0.012, 0.014, 0.026), FieldLooks.HONEY, 4, 7)
	for side: float in [-1.0, 1.0]:
		k.blob(Vector3(side * 0.030, 0.452, -0.115), Vector3.ONE * 0.009, FieldLooks.INK, 4, 6)


static func bulb(k: MeshKit) -> void:
	k.rod(Vector3(0, 0.0, 0), Vector3(0, 0.46, 0), 0.010, 0.010, 6, FieldLooks.BARK)
	k.rod(Vector3(0, 0.0, 0), Vector3(0, 0.06, 0), 0.085, 0.030, 14, FieldLooks.MINT)
	k.blob(Vector3(0, -0.035, 0), Vector3(0.060, 0.065, 0.060), MeshKit.glow(Color("ffe0a0"), 0.9), 7, 14)
