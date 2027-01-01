class_name BoxLooks
extends RefCounted
## The packing table: a thick round-edged table, a rail with cards over it, an open box with a lid beside it, a
## ball of string, straw, and a tin for the coins. Its front is +Z.

const TOP := 0.60                     # low, so one looks into the box
const BOX := Vector3(-0.50, TOP, 0.10)
const FLOOR := 0.045                  # of the box, over the table
const WALL := 0.24
const OUT := Vector3(0.84, WALL, 0.60)
const LID_AT := Vector3(0.03, TOP + 0.24, 0.10)
const SHUT_AT := Vector3(0.69, TOP, 0.04)
const TIN := Vector3(-1.02, TOP, 0.40)
const LAMP := Vector3(1.12, 1.30, -0.28)
const CARD := Vector2(0.50, 0.37)


static func card_at(i: int) -> Vector3:
	return Vector3(-0.66 + 0.66 * i, 1.30 - 0.012 * (i % 2), -0.395)


static func build(k: MeshKit) -> void:
	table(k)
	crate(k)
	var part := MeshKit.new()
	lid(part)
	FieldLooks.join(k, part, lid_pose(0.0))
	part = MeshKit.new()
	card(part)
	for i in 2:
		FieldLooks.join(k, part, Transform3D(Basis.IDENTITY, card_at(i)))


static func table(k: MeshKit) -> void:
	for x: float in [-0.98, 0.98]:
		for z: float in [-0.36, 0.36]:
			k.rod(Vector3(x, 0.0, z), Vector3(x * 0.97, TOP - 0.05, z), 0.070, 0.082, 11, FieldLooks.BARK)
			k.blob(Vector3(x, 0.035, z), Vector3(0.095, 0.045, 0.095), FieldLooks.BARK.lightened(0.08), 6, 12)
	for i in 4:
		Homely._soft(k, Vector3(0, TOP - 0.045, -0.36 + 0.24 * i), Vector3(2.24, 0.09, 0.235), 0.036, FieldLooks.HONEY.darkened(0.06 * (i % 2)))
	# A shelf below with flat boxes waiting, and a basket of straw.
	Homely._soft(k, Vector3(0, 0.15, 0), Vector3(1.96, 0.055, 0.72), 0.026, FieldLooks.WOOD)
	for i in 3:
		Homely._soft(k, Vector3(-0.48 + 0.02 * (i % 2), 0.222 + 0.085 * i, 0.0), Vector3(0.80, 0.075, 0.56), 0.022, FieldLooks.HONEY.lightened(0.06 * (i % 2)), Basis(Vector3.UP, 0.05 * (i - 1)))
	KitchenLooks.profile(k, Vector3(0.52, 0.18, 0.02), [Vector2(0.20, 0.0), Vector2(0.27, 0.06), Vector2(0.30, 0.19), Vector2(0.285, 0.21), Vector2(0.26, 0.19), Vector2(0.0, 0.17)], FieldLooks.WOOD.lightened(0.08), 1.0, 22)
	for i in 26:
		var a := i * 2.4
		var r := 0.05 + 0.19 * fposmod(i * 0.618, 1.0)
		var at := Vector3(0.52 + cos(a) * r, 0.365 + 0.02 * sin(i * 1.7), 0.02 + sin(a) * r)
		k.rod(at, at + Vector3(cos(a + 1.3) * 0.10, 0.045, sin(a + 1.3) * 0.10), 0.010, 0.008, 5, Color("f0d68a").darkened(0.06 * (i % 3)))
	# Two posts with a rail for the cards, and a little roof on it.
	for x: float in [-1.04, 1.04]:
		k.rod(Vector3(x, TOP - 0.04, -0.43), Vector3(x, 1.60, -0.43), 0.048, 0.042, 10, FieldLooks.BARK)
		k.blob(Vector3(x, 1.62, -0.43), Vector3(0.062, 0.050, 0.062), FieldLooks.BRASS, 6, 12)
	Homely._soft(k, Vector3(0, 1.52, -0.43), Vector3(2.10, 0.085, 0.085), 0.034, FieldLooks.WOOD)
	Homely._soft(k, Vector3(0, 1.29, -0.45), Vector3(2.02, 0.48, 0.045), 0.02, FieldLooks.MINT.darkened(0.06))
	for i in 9:
		k.blob(Vector3(-0.92 + 0.23 * i, 1.485, -0.40), Vector3(0.118, 0.055, 0.045), FieldLooks.CREAM if i % 2 else FieldLooks.CORAL, 6, 12)
	# A lantern on a hook.
	Homely._path(k, [Vector3(1.04, 1.50, -0.43), Vector3(1.09, 1.52, -0.34), LAMP + Vector3.UP * 0.19, LAMP + Vector3.UP * 0.09], 0.013, FieldLooks.BRASS)
	k.rod(LAMP + Vector3.UP * 0.055, LAMP + Vector3.UP * 0.095, 0.062, 0.030, 12, FieldLooks.BRASS)
	k.blob(LAMP, Vector3(0.056, 0.070, 0.056), MeshKit.glow(Color("ffcb80"), 0.6), 7, 12)
	k.rod(LAMP - Vector3.UP * 0.075, LAMP - Vector3.UP * 0.052, 0.050, 0.058, 12, FieldLooks.BRASS)
	# The tin, a ball of string and a stamp with its pad.
	k.rod(TIN, TIN + Vector3.UP * 0.13, 0.075, 0.075, 16, FieldLooks.CORAL)
	k.rod(TIN + Vector3.UP * 0.13, TIN + Vector3.UP * 0.15, 0.080, 0.074, 16, FieldLooks.CREAM)
	k.box(TIN + Vector3.UP * 0.152, Vector3(0.055, 0.006, 0.013), FieldLooks.INK)
	var ball := Vector3(0.20, TOP + 0.065, 0.42)
	k.blob(ball, Vector3.ONE * 0.066, Color("e9d3a2"), 8, 16)
	for i in 4:
		k.hoop(ball, 0.064, 0.007, Color("d9bd86"), Basis(Vector3(1, 0.3 * i, 0.2).normalized(), 0.8 * i), 20, 5)
	k.blob(Vector3(1.02, TOP + 0.02, 0.42), Vector3(0.060, 0.022, 0.045), FieldLooks.MINT, 5, 12)
	k.rod(Vector3(1.02, TOP + 0.04, 0.42), Vector3(1.02, TOP + 0.115, 0.42), 0.022, 0.016, 9, FieldLooks.WOOD)
	k.blob(Vector3(1.02, TOP + 0.125, 0.42), Vector3.ONE * 0.027, FieldLooks.WOOD, 6, 11)


## The open box on the table, with a bed of straw.
static func crate(k: MeshKit, at := BOX) -> void:
	var half := OUT * 0.5
	Homely._soft(k, at + Vector3(0, 0.02, 0), Vector3(OUT.x - 0.03, 0.036, OUT.z - 0.03), 0.012, FieldLooks.WOOD)
	for i in 2:
		var y := 0.070 + 0.116 * i
		for s: float in [-1.0, 1.0]:
			Homely._soft(k, at + Vector3(0, y, s * (half.z - 0.018)), Vector3(OUT.x, 0.106, 0.036), 0.015, FieldLooks.HONEY.lightened(0.08 - 0.05 * i))
			Homely._soft(k, at + Vector3(s * (half.x - 0.018), y, 0), Vector3(0.036, 0.106, OUT.z - 0.06), 0.015, FieldLooks.HONEY.lightened(0.03 + 0.03 * i))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			k.rod(at + Vector3(x * (half.x - 0.055), 0.01, z * (half.z - 0.055)), at + Vector3(x * (half.x - 0.055), WALL - 0.01, z * (half.z - 0.055)), 0.020, 0.020, 7, FieldLooks.WOOD)
	for i in 34:
		var a := i * 2.4
		var spot := Vector3((fposmod(i * 0.618, 1.0) - 0.5) * 0.66, 0.040, (fposmod(i * 0.414, 1.0) - 0.5) * 0.42)
		k.rod(at + spot, at + spot + Vector3(cos(a) * 0.095, 0.010, sin(a) * 0.095), 0.0085, 0.0075, 5, Color("f0d68a").darkened(0.05 * (i % 3)))


## Lies flat with its middle at the origin.
static func lid(k: MeshKit) -> void:
	for i in 3:
		Homely._soft(k, Vector3(0, 0, -0.205 + 0.205 * i), Vector3(OUT.x + 0.02, 0.036, 0.198), 0.015, FieldLooks.HONEY.lightened(0.05 * (i % 2)))
	for x: float in [-0.29, 0.29]:
		Homely._soft(k, Vector3(x, 0.024, 0), Vector3(0.075, 0.026, 0.56), 0.012, FieldLooks.WOOD)
	# A leaf burnt into the wood.
	for side: float in [-1.0, 1.0]:
		k.blob(Vector3(side * 0.050, 0.019, -0.02), Vector3(0.060, 0.006, 0.032), FieldLooks.LEAF, 5, 12)
	k.rod(Vector3(0, 0.020, -0.03), Vector3(0, 0.020, 0.07), 0.009, 0.007, 6, FieldLooks.LEAF.darkened(0.2))


## Leaning beside the box, or on it. 0 to 1.
static func lid_pose(shut: float) -> Transform3D:
	var t := smoothstep(0.0, 1.0, shut)
	var at := LID_AT.lerp(BOX + Vector3.UP * (WALL + 0.012), t) + Vector3.UP * 0.34 * sin(PI * t)
	return Transform3D(Basis(Vector3.BACK, lerpf(-1.28, 0.0, t)) * Basis.from_scale(Vector3(lerpf(0.60, 1.0, t), 1, 1)), at)


## A closed one tied up with string, its middle on the table.
static func packed(k: MeshKit) -> void:
	crate(k, Vector3.ZERO)
	var part := MeshKit.new()
	lid(part)
	FieldLooks.join(k, part, Transform3D(Basis.IDENTITY, Vector3.UP * (WALL + 0.012)))
	var s := Color("f3e6c4")
	for x: float in [-0.13, 0.13]:
		k.box(Vector3(x, WALL + 0.040, 0), Vector3(0.016, 0.012, OUT.z + 0.03), s)
		for z: float in [-1.0, 1.0]:
			k.box(Vector3(x, WALL * 0.5 + 0.02, z * (OUT.z * 0.5 + 0.008)), Vector3(0.016, WALL + 0.045, 0.012), s)
	for side: float in [-1.0, 1.0]:
		k.hoop(Vector3(-0.13 + side * 0.052, WALL + 0.062, 0), 0.042, 0.010, s, Basis(Vector3.BACK, side * 0.45), 16, 6)
	k.blob(Vector3(-0.13, WALL + 0.055, 0), Vector3.ONE * 0.019, s, 5, 9)


## Paper with a pin.
static func card(k: MeshKit) -> void:
	Homely._soft(k, Vector3.ZERO, Vector3(CARD.x, CARD.y, 0.012), 0.005, Color("fff6e2"))
	k.blob(Vector3(0, CARD.y * 0.5 - 0.035, 0.012), Vector3(0.020, 0.020, 0.014), FieldLooks.CORAL, 6, 11)
