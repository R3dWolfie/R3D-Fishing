class_name CableLooks
extends RefCounted
## The cable house with its drum, the drum by itself, and the post on an island's jetty.
## The house looks to +Z. The drum turns round its X.

const CREAM := Color("ffe9c6")
const TEAL := Color("5fa8a0")
const CORAL := Color("e8705c")
const HONEY := Color("e2b27a")
const OAK := Color("b57a4e")
const BARK := Color("6d463b")
const GOLD := Color("f2c24c")
const COPPER := Color("d98a5c")
const TIN := Color("9fb9bf")
const WARM := Color("ffd08a")

const DRUM_AT := Vector3(0.74, 0.50, 0.0)
const DRUM_R := 0.40
const TIN_AT := Vector3(-0.72, 0.60, 0.10)
const DIAL := Vector3(0, 0.74, 0.585)
const WHEEL := Vector3(0, 1.80, 0)
## On each boat: where the drum sits, and the roller at the stern the cable goes over. The Hazelnut has no
## room for it and pulls it along.
const MOUNTS := {
	Ship.ACORN: [Vector3(0.44, 0.44, -0.47), Vector3(0.50, 0.80, 1.60)],
	Ship.WILLOW: [Vector3(1.30, WillowModel.HIGH + 0.34, 3.46), Vector3(1.20, WillowModel.HIGH + 0.66, 4.00)],
	Ship.WALNUT: [Vector3(0, 0.98, 1.04), Vector3(0, 0.72, 1.52)],
	Ship.COCONUT: [Vector3(0.92, CocoHull.DECK + 0.36, 2.02), Vector3(0.92, CocoHull.DECK - 0.55, 3.52)],
}


static func cached(key: String, build_it: Callable) -> ArrayMesh:
	return LivelyLooks.cached("cable " + key, build_it)


static func build(k: MeshKit, kind: String) -> bool:
	if kind != CableData.HOUSE:
		return false
	_body(k)
	_drum(k, DRUM_AT)
	_wheel(k, WHEEL)
	for i in 5:
		k.blob(bulb(i), Vector3.ONE * 0.050, MeshKit.glow(lamp_colour(i), 0.5), 6, 11)
	_dial(k)
	return true


## A round little hut in the middle, the drum on its stand at one side and the tin on a shelf at the other.
static func _body(k: MeshKit) -> void:
	ScoopLooks._turned(k, Vector3.ZERO, [[0.0, 0.52], [0.0, 0.60], [0.06, 0.63], [0.13, 0.60], [0.13, 0.52]], BARK, 28)
	ScoopLooks._turned(k, Vector3.ZERO, [[0.10, 0.545], [0.35, 0.580], [0.70, 0.585], [1.00, 0.560], [1.24, 0.515]], CREAM, 28, func(_i: int, s: int) -> Color: return CREAM if (s / 2) % 2 else CREAM.darkened(0.07))
	k.hoop(Vector3(0, 0.26, 0), 0.575, 0.024, COPPER, Basis.IDENTITY, 30, 8)
	# A fat hat of a roof with a rolled rim.
	ScoopLooks._turned(k, Vector3.ZERO, [[1.20, 0.50], [1.17, 0.70], [1.20, 0.745], [1.26, 0.735], [1.40, 0.56], [1.54, 0.34], [1.63, 0.16], [1.66, 0.0]], TEAL, 28, func(i: int, s: int) -> Color: return TEAL.darkened(0.16) if i < 2 else (TEAL if (s / 4) % 2 else TEAL.lightened(0.12)))
	k.rod(Vector3(0, 1.62, 0), Vector3(0, 1.93, 0), 0.036, 0.030, 12, COPPER)
	k.blob(Vector3(0, 1.96, 0), Vector3.ONE * 0.062, GOLD, 8, 14)
	# The drum's stand: two fat legs and the cable going down into the ground behind it.
	for x: float in [-0.255, 0.255]:
		var at := Vector3(DRUM_AT.x + x, 0, 0)
		for z: float in [-0.27, 0.27]:
			k.rod(at + Vector3(0, 0.02, z), at + Vector3(0, DRUM_AT.y, z * 0.12), 0.042, 0.036, 10, OAK)
		k.blob(at + Vector3(0, DRUM_AT.y, 0), Vector3(0.045, 0.072, 0.072), GOLD, 7, 14)
	Homely._soft(k, Vector3(DRUM_AT.x, 0.05, -0.30), Vector3(0.64, 0.09, 0.15), 0.04, OAK.darkened(0.1))
	Homely._soft(k, Vector3(DRUM_AT.x, 0.05, 0.30), Vector3(0.64, 0.09, 0.15), 0.04, OAK.darkened(0.1))
	var last := Vector3(DRUM_AT.x, DRUM_AT.y + 0.1, -0.34)
	for at: Vector3 in [Vector3(DRUM_AT.x, 0.36, -0.44), Vector3(DRUM_AT.x, 0.16, -0.50), Vector3(DRUM_AT.x, -0.25, -0.52)]:
		k.rod(last, at, 0.045, 0.045, 9, CORAL)
		k.blob(at, Vector3.ONE * 0.046, CORAL, 5, 9)
		last = at
	# The shelf with the tin.
	Homely._soft(k, Vector3(-0.72, 0.555, 0.08), Vector3(0.42, 0.07, 0.42), 0.032, HONEY)
	k.rod(Vector3(-0.72, 0.0, 0.08), Vector3(-0.72, 0.54, 0.08), 0.060, 0.050, 12, OAK)
	k.blob(Vector3(-0.72, 0.02, 0.08), Vector3(0.14, 0.05, 0.14), BARK, 6, 14)
	k.rod(TIN_AT, TIN_AT + Vector3.UP * 0.17, 0.115, 0.115, 18, TIN)
	k.blob(TIN_AT + Vector3.UP * 0.175, Vector3(0.123, 0.030, 0.123), TIN.lightened(0.18), 6, 18)
	k.box(TIN_AT + Vector3(0, 0.204, 0), Vector3(0.085, 0.006, 0.018), Color("3d4b52"))
	k.blob(TIN_AT + Vector3(0, 0.085, 0.112), Vector3(0.045, 0.045, 0.013), GOLD, 6, 13)
	# The window the dial is in.
	k.hoop(DIAL, 0.205, 0.034, COPPER, Basis(Vector3.RIGHT, PI * 0.5), 28, 9)


static func _dial(k: MeshKit) -> void:
	k.blob(DIAL - Vector3(0, 0, 0.012), Vector3(0.195, 0.195, 0.030), MeshKit.glow(WARM, 0.72), 9, 24)
	for i in 5:
		var a := lerpf(-1.9, 1.9, i / 4.0)
		k.blob(DIAL + Vector3(sin(a) * 0.145, cos(a) * 0.145, 0.014), Vector3(0.011, 0.011, 0.006), BARK, 4, 8)


static func needle() -> ArrayMesh:
	return cached("needle", func(k: MeshKit) -> void:
		k.rod(Vector3(0, -0.035, 0), Vector3(0, 0.125, 0), 0.014, 0.006, 8, CORAL)
		k.blob(Vector3.ZERO, Vector3(0.024, 0.024, 0.014), BARK, 6, 12))


## One lamp over the window for each island.
static func bulb(i: int) -> Vector3:
	var a := lerpf(-1.12, 1.12, i / 4.0)
	var x := sin(a) * 0.345
	var y := DIAL.y + cos(a) * 0.335
	return Vector3(x, y, sqrt(maxf(0.575 * 0.575 - x * x, 0.0)) + 0.012)


static func lamp_colour(isle: int) -> Color:
	return (IsleStories.PEOPLE[isle].color as Color).lightened(0.18)


static func _wheel(k: MeshKit, at: Vector3) -> void:
	k.hoop(at, 0.155, 0.016, GOLD, Basis.IDENTITY, 22, 7)
	for i in 3:
		var dir := Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0))
		k.rod(at + dir * 0.03, at + dir * 0.155, 0.011, 0.011, 7, GOLD)
		k.blob(at + dir * 0.165, Vector3.ONE * 0.036, CORAL, 6, 11)


static func _drum(k: MeshKit, at: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		var out := Vector3(side, 0, 0)
		k.rod(at + out * 0.150, at + out * 0.205, DRUM_R, DRUM_R, 26, HONEY)
		k.hoop(at + out * 0.178, DRUM_R - 0.004, 0.032, OAK, Basis(Vector3.BACK, PI * 0.5), 26, 8)
		for i in 5:
			var a := TAU * i / 5.0
			k.blob(at + out * 0.205 + Vector3(0, cos(a), sin(a)) * 0.24, Vector3(0.012, 0.062, 0.062), TEAL if side > 0.0 else CREAM, 5, 12)
		k.blob(at + out * 0.205, Vector3(0.035, 0.085, 0.085), GOLD, 7, 14)
	for i in 5:
		k.hoop(at + Vector3(lerpf(-0.118, 0.118, i / 4.0), 0, 0), 0.285, 0.036, CORAL.darkened(0.06 * (i % 2)), Basis(Vector3.BACK, PI * 0.5), 24, 7)


static func drum() -> ArrayMesh:
	return cached("drum", func(k: MeshKit) -> void: _drum(k, Vector3.ZERO))


## A little flag for a drum that waits in the water.
static func flag() -> ArrayMesh:
	return cached("flag", func(k: MeshKit) -> void:
		k.rod(Vector3(0, 0.1, 0), Vector3(0, 1.25, 0), 0.022, 0.018, 9, CREAM)
		k.blob(Vector3(0, 1.27, 0), Vector3.ONE * 0.048, MeshKit.glow(WARM, 0.9), 7, 12)
		for side: float in [-0.006, 0.006]:
			k.tri_out(Vector3(0.018, 1.17, side), Vector3(0.018, 0.83, side), Vector3(0.46, 1.0, side), CORAL, Vector3(0.1, 1.0, 0)))


## What holds the drum on a boat: a cradle, and the roller. In the boat's own space.
static func cradle(kind: String) -> ArrayMesh:
	return cached("cradle " + kind, func(k: MeshKit) -> void:
		var at: Vector3 = MOUNTS[kind][0]
		var roll: Vector3 = MOUNTS[kind][1]
		var r := DRUM_R * 0.8
		for x: float in [-0.215, 0.215]:
			for z: float in [-0.20, 0.20]:
				k.rod(at + Vector3(x, -r - 0.02, z), at + Vector3(x, 0, z * 0.15), 0.030, 0.026, 9, OAK)
			k.blob(at + Vector3(x, 0, 0), Vector3(0.032, 0.055, 0.055), GOLD, 6, 12)
		k.rod(roll + Vector3(-0.11, -0.03, 0), roll + Vector3(0.11, -0.03, 0), 0.040, 0.040, 12, GOLD)
		for x: float in [-0.12, 0.12]:
			k.rod(roll + Vector3(x, -0.34, -0.03), roll + Vector3(x, 0.05, 0), 0.026, 0.024, 9, OAK)
			k.blob(roll + Vector3(x, 0.05, 0), Vector3.ONE * 0.036, CORAL, 6, 10))


# ------------------------------------------------------------------ the post

const SOCKET := Vector3(0, 0.80, 0.215)
const JAR_AT := Vector3(0, 1.05, 0)
const JAR_HIGH := 0.27


static func post() -> ArrayMesh:
	return cached("post", func(k: MeshKit) -> void:
		ScoopLooks._turned(k, Vector3.ZERO, [[0.0, 0.0], [0.0, 0.22], [0.05, 0.235], [0.10, 0.215], [0.14, 0.165]], BARK, 20)
		ScoopLooks._turned(k, Vector3.ZERO, [[0.10, 0.165], [0.55, 0.175], [0.98, 0.160]], CREAM, 20, func(_i: int, s: int) -> Color: return CREAM if (s / 2) % 2 else CREAM.darkened(0.07))
		ScoopLooks._turned(k, Vector3.ZERO, [[0.94, 0.16], [0.94, 0.20], [0.98, 0.215], [1.03, 0.20], [1.05, 0.15], [1.05, 0.0]], TEAL, 20)
		k.hoop(SOCKET - Vector3(0, 0, 0.045), 0.098, 0.028, GOLD, Basis(Vector3.RIGHT, PI * 0.5), 20, 8)
		k.blob(SOCKET - Vector3(0, 0, 0.055), Vector3(0.088, 0.088, 0.030), BARK, 7, 16)
		# The jar's lid, on three little posts.
		for i in 3:
			var a := TAU * i / 3.0 + 0.5
			k.rod(JAR_AT + Vector3(cos(a) * 0.145, -0.01, sin(a) * 0.145), JAR_AT + Vector3(cos(a) * 0.145, JAR_HIGH + 0.03, sin(a) * 0.145), 0.014, 0.014, 7, COPPER)
		ScoopLooks._turned(k, JAR_AT + Vector3.UP * (JAR_HIGH + 0.02), [[0.0, 0.0], [0.0, 0.16], [0.03, 0.175], [0.07, 0.13], [0.10, 0.05], [0.12, 0.0]], CORAL, 18))


static func post_glass() -> ArrayMesh:
	return cached("post glass", func(k: MeshKit) -> void:
		k.rod(JAR_AT + Vector3.UP * 0.01, JAR_AT + Vector3.UP * (JAR_HIGH + 0.01), 0.128, 0.128, 18, Color.WHITE, false))


## What's in the jar. Its foot is at zero, so it can be made lower.
static func post_fill() -> ArrayMesh:
	return cached("post fill", func(k: MeshKit) -> void:
		k.rod(Vector3.ZERO, Vector3.UP * JAR_HIGH, 0.108, 0.108, 16, MeshKit.glow(PowerLooks.JAR, 0.75)))


## The plug in its socket, and the cable over the edge of the jetty down into the water.
static func plug(down: float) -> ArrayMesh:
	var k := MeshKit.new()
	k.rod(SOCKET - Vector3(0, 0, 0.03), SOCKET + Vector3(0, 0, 0.10), 0.072, 0.060, 14, CORAL.darkened(0.1))
	k.hoop(SOCKET + Vector3(0, 0, 0.02), 0.073, 0.014, CREAM, Basis(Vector3.RIGHT, PI * 0.5), 16, 7)
	var last := SOCKET + Vector3(0, 0, 0.10)
	for at: Vector3 in [Vector3(-0.03, 0.72, 0.43), Vector3(-0.12, 0.45, 0.50), Vector3(-0.24, 0.18, 0.46), Vector3(-0.38, 0.09, 0.34), Vector3(-0.47, -0.02, 0.24), Vector3(-0.50, -0.30, 0.18), Vector3(-0.50, down, 0.10)]:
		k.rod(last, at, 0.046, 0.046, 9, CORAL)
		k.blob(at, Vector3.ONE * 0.0465, CORAL, 5, 9)
		last = at
	k.soften()
	return k.commit()


# ------------------------------------------------------------------ the piece in the world

static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, cached("house", _body))
	var drum_ := base._mesh(root, drum())
	drum_.position = DRUM_AT
	var wheel := base._mesh(root, cached("wheel", func(k: MeshKit) -> void: _wheel(k, Vector3.ZERO)))
	wheel.position = WHEEL
	var dial := base._mesh(root, cached("dial", _dial), LivelyLooks.lamps())
	var hand := base._mesh(root, needle())
	hand.position = DIAL + Vector3(0, 0, 0.030)
	hand.rotation.z = 1.9
	var bulbs: Array[MeshInstance3D] = []
	for i in 5:
		var one := base._mesh(root, cached("bulb %d" % i, func(k: MeshKit) -> void: k.blob(Vector3.ZERO, Vector3.ONE * 0.052, MeshKit.glow(lamp_colour(i), 0.9), 7, 12)), LivelyLooks.lamps())
		one.position = bulb(i)
		one.scale = Vector3.ONE * 0.72
		bulbs.append(one)
	var coins := base._mesh(root, null)
	p.parts["cable"] = {"drum": drum_, "wheel": wheel, "dial": dial, "needle": hand, "bulbs": bulbs, "coins": coins}
	base._block(body, Vector3(0, 0.70, 0), Vector3(1.06, 1.40, 1.06))
	base._block(body, Vector3(0.74, 0.46, -0.03), Vector3(0.58, 0.92, 0.82))
	base._block(body, Vector3(-0.72, 0.40, 0.08), Vector3(0.42, 0.80, 0.42))


static func dress(p: Base.Piece) -> void:
	var parts: Dictionary = p.parts.get("cable", {})
	if parts.is_empty():
		return
	parts.drum.visible = CableData.lay(p).is_empty()
	var all := CableData.lines(p)
	for i in 5:
		(parts.bulbs[i] as MeshInstance3D).scale = Vector3.ONE * (1.0 if all.has(i) else 0.72)
	var n := clampi(ceili(CableData.in_tin(p) / 90.0), 0, 8)
	if n != int(p.parts.get("cable_coins", 0)):
		p.parts["cable_coins"] = n
		parts.coins.mesh = null if n == 0 else cached("coins %d" % n, func(k: MeshKit) -> void:
			for i in n:
				var at: Vector3 = TIN_AT + ([Vector3(0.155, 0, 0.105), Vector3(-0.145, 0, 0.13)][i % 2] as Vector3) + Vector3(0.006 * (i % 3), 0.012 + 0.024 * (i / 2), 0)
				k.rod(at - Vector3.UP * 0.010, at + Vector3.UP * 0.010, 0.046, 0.046, 14, GOLD.darkened(0.08 * (i % 2))))
