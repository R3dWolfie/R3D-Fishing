class_name ZipLooks
## A fat post with a round board to stand on, the rope, and what you hang from: a wheel, a bar and
## rings. One friend beside you and the bar is a long one, with the middle ring for both.

const KIND := "zip_post"
const WOOD := Color("b98455")
const WOOD_LIGHT := Color("d9ae78")
const WOOD_DARK := Color("85593c")
const ROPE := Color("f0dfba")
const CORAL := Color("ea6f5e")
const COPPER := Color("d98f5c")
const PAD := Color("f0b75e")
const APART := 0.66                  # each of two is this far from the middle
const RING_DOWN := 1.43              # from the rope to the rings
const RING_OUT := 0.69               # and from your middle

static var _kept := {}


static func build(k: MeshKit, kind: String) -> bool:
	if kind != KIND:
		return false
	var top := ZipCourse.PIN
	# A round board to stand on, on three stumps.
	ScoopLooks._turned(k, Vector3.ZERO, [[0.075, 0.0], [0.075, 0.56], [0.10, 0.60], [0.14, 0.60], [0.165, 0.56], [0.165, 0.0]], WOOD_LIGHT, 26, func(i: int, s: int) -> Color: return WOOD_LIGHT.darkened(0.05 * ((s / 3) % 2)) if i >= 4 else WOOD)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		k.rod(Vector3(cos(a) * 0.38, 0.0, sin(a) * 0.38), Vector3(cos(a) * 0.38, 0.09, sin(a) * 0.38), 0.115, 0.105, 11, WOOD_DARK)
	# The post, a bit thinner on top, with a cap like an acorn's.
	ScoopLooks._turned(k, Vector3.ZERO, [[0.10, 0.158], [0.9, 0.147], [1.7, 0.137], [2.5, 0.128], [top + 0.14, 0.118]], WOOD, 16, func(_i: int, s: int) -> Color: return WOOD.darkened(0.035 * (s % 3)))
	for spot: Vector2 in [Vector2(0.7, 0.9), Vector2(2.6, 1.9), Vector2(4.4, 1.35)]:
		k.blob(Vector3(cos(spot.x) * 0.136, spot.y, sin(spot.x) * 0.136), Vector3(0.030, 0.042, 0.030), WOOD_DARK, 5, 9)      # where branches were
	ScoopLooks._turned(k, Vector3(0, top + 0.12, 0), [[0.0, 0.0], [0.0, 0.17], [0.035, 0.195], [0.09, 0.175], [0.15, 0.10], [0.175, 0.03], [0.21, 0.025], [0.225, 0.0]], CORAL, 18)
	# Rope wound round it, where the line is tied.
	for i in 4:
		k.hoop(Vector3(0, top - 0.075 + 0.048 * i, 0), 0.128, 0.026, ROPE, Basis(Vector3.RIGHT, 0.06 * (1.0 if i % 2 else -1.0)), 20, 7)
	# Two slanted props.
	for side: float in [-1.0, 1.0]:
		k.rod(Vector3(0.40 * side, 0.15, 0.14), Vector3(0.10 * side, 1.02, 0.03), 0.062, 0.052, 10, WOOD_DARK)
		k.blob(Vector3(0.10 * side, 1.02, 0.03), Vector3.ONE * 0.056, WOOD_DARK, 5, 9)
	k.soften(0.8)
	return true


## A little flag on top, so you find it from afar.
static func flag() -> ArrayMesh:
	if not _kept.has("flag"):
		var k := MeshKit.new()
		k.parts = true
		var top := Vector3(0, ZipCourse.PIN + 0.33, 0)
		k.rod(top, top + Vector3(0, 0.62, 0), 0.016, 0.013, 7, WOOD_LIGHT)
		k.blob(top + Vector3(0, 0.63, 0), Vector3.ONE * 0.026, COPPER, 5, 8)
		k.cloth(top + Vector3(0, 0.60, 0), top + Vector3(0.44, 0.46, 0), top + Vector3(0, 0.32, 0), Vector3(0, 0.05, 0.10), 0.4, PAD)
		_kept["flag"] = k.commit()
	return _kept["flag"]


## The soft end of the lower post: a cushion tied round it, on the side you come from (+Z).
static func pad() -> ArrayMesh:
	if not _kept.has("pad"):
		var s := Soft.new()
		for i in 5:
			var a := -0.9 + 0.45 * i
			s.ball(Vector3(sin(a) * 0.20, 1.45, cos(a) * 0.20), Vector3(0.12, 0.40, 0.10), PAD if i % 2 == 0 else Color("fff3d9"), Basis(Vector3.UP, a), 9)
		for y: float in [1.22, 1.68]:
			s.ring(Vector3(0, y, 0.02), Vector2(0.275, 0.285), 0.016, ROPE)
		_kept["pad"] = s.commit()
	return _kept["pad"]


## The rope between two ends, in the world. Thicker than it is, or nobody would see it from the pier.
static func line(c: ZipCourse) -> ArrayMesh:
	var s := Soft.new()
	var n := clampi(ceili(c.long / 1.4), 8, 64)
	for i in n:
		s.limb(c.rope(c.long * i / n) - c.from, c.rope(c.long * (i + 1) / n) - c.from, 0.026, 0.026, ROPE if i % 2 else ROPE.darkened(0.05), false, 6)
	# The spring that catches you.
	for i in 5:
		var at := c.long - 1.05 + 0.13 * i
		s.ring(c.rope(at) - c.from, Vector2(0.058, 0.058), 0.014, COPPER, Basis(Quaternion(Vector3.UP, c.along(at))))
	return s.commit()


## What you hang from. The rope runs through the origin along Z, everything else is below it.
static func handle(two: bool) -> ArrayMesh:
	var key := "handle%s" % two
	if not _kept.has(key):
		var s := Soft.new()
		var half := APART + RING_OUT if two else RING_OUT
		for side: float in [-1.0, 1.0]:
			s.limb(Vector3(0.055 * side, 0.075, 0), Vector3(0.055 * side, -0.26, 0), 0.020, 0.020, COPPER, true, 8)
		s.limb(Vector3(-0.07, 0.075, 0), Vector3(0.07, 0.075, 0), 0.016, 0.016, COPPER.darkened(0.15), true, 8)
		s.limb(Vector3(0, -0.24, 0), Vector3(0, -0.42, 0), 0.026, 0.026, ROPE, true, 8)
		# The bar bends a little under your weight.
		var way: Array = []
		var thick: Array = []
		for i in 9:
			var t := i / 4.0 - 1.0
			way.append(Vector3(half * t, -0.44 - 0.045 * t * t, 0))
			thick.append(0.040 - 0.008 * absf(t))
		s.chain(way, thick, func(i: int) -> Color: return WOOD_LIGHT if i % 2 else WOOD_LIGHT.darkened(0.06))
		s.ball(Vector3(0, -0.44, 0), Vector3(0.075, 0.060, 0.060), CORAL)
		for x: float in ([-half, 0.0, half] if two else [-half, half]):
			var from := Vector3(x, -0.485 if x != 0.0 else -0.46, 0)
			s.limb(from, Vector3(x, -RING_DOWN + 0.10, 0), 0.015, 0.015, ROPE, true, 7)
			s.ball(from, Vector3.ONE * 0.048, CORAL, Basis.IDENTITY, 7)
			s.ring(Vector3(x, -RING_DOWN, 0), Vector2(0.105, 0.105), 0.024, CORAL if x == 0.0 else PAD, Basis(Vector3.RIGHT, PI / 2))
		_kept[key] = s.commit()
	return _kept[key]


## The wheel, turning about X.
static func wheel() -> ArrayMesh:
	if not _kept.has("wheel"):
		var s := Soft.new()
		var side := Basis(Vector3.BACK, PI / 2)
		s.ring(Vector3.ZERO, Vector2(0.075, 0.075), 0.028, COPPER, side)
		s.ball(Vector3.ZERO, Vector3(0.024, 0.066, 0.066), WOOD_DARK, Basis.IDENTITY, 9)
		for i in 3:
			var a := TAU * i / 3.0
			s.ball(Vector3(0, cos(a) * 0.040, sin(a) * 0.040), Vector3(0.030, 0.014, 0.014), PAD, Basis.IDENTITY, 6)
		_kept["wheel"] = s.commit()
	return _kept["wheel"]


## Our own two rings, as we see them right in front of us.
static func own_ring() -> ArrayMesh:
	if not _kept.has("own_ring"):
		var s := Soft.new()
		s.ring(Vector3.ZERO, Vector2(0.088, 0.088), 0.021, PAD, Basis(Vector3.RIGHT, PI / 2))
		s.limb(Vector3(0, 0.095, 0), Vector3(0, 0.75, 0.02), 0.013, 0.013, ROPE, true, 8)
		s.ball(Vector3(0, 0.104, 0), Vector3(0.026, 0.020, 0.026), CORAL, Basis.IDENTITY, 7)
		_kept["own_ring"] = s.commit()
	return _kept["own_ring"]


static func furnish(base: Base, p: Base.Piece, root: Node3D, solid: StaticBody3D) -> void:
	base._mesh(root, Pieces.plain(KIND))
	base._wind_mesh(p, base._mesh(root, flag(), Scenery.moving(Scenery.Motion.CLOTH, 0.0)))
	base._block(solid, Vector3(0, 0.0825, 0), Vector3(1.04, 0.165, 1.04))
	base._block(solid, Vector3(0, 1.6, 0), Vector3(0.28, 3.2, 0.28))
