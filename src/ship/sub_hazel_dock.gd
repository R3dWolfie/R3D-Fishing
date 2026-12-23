class_name HazelDock
extends RefCounted
## Where the Hazelnut hangs: a hazel branch in a big glazed pot, bent over the water. One
## rope with a brass hook takes the nut by the ring on its hood, like the ones on the tree.

const KIND := "hazel_branch"
const OUT := 0.36                              # the ship hangs this far out, so its step clears the pier
const HOOK := Vector3(0.0, 2.86, OUT - 0.34)   # where the rope leaves the branch: over the ring
const HOLD := 0.13                             # the hook, from the ring up to where the rope is tied
const CONSOLE := Vector3(1.14, 0, -1.24)
const PIECES := {
	KIND: {"name": "Hazel branch", "tab": "Docks", "slot": "volume", "cost": {"plank": 6, "wood": 4, "rope": 4, "fibre": 4},
		"about": "Build and hang up the Hazelnut, a little submarine. Goes on the water beside a floor or the pier"},
}
const POWER := {"draw": 4.0, "external": true}
const BARK := Color("7d5b3e")
const POT := Color("4f8f8a")
const GLAZE := Color("e9dcb8")
const LEAF := Color("6da24c")
const ROPE := Color("e2c597")
const CATKIN := Color("d9c06a")

static var _sling: ArrayMesh
static var _rope: ArrayMesh
static var _leaves: ArrayMesh
static var _bough: Array[Vector3] = [Vector3(-1.10, 0.52, -1.02), Vector3(-1.17, 1.10, -0.98), Vector3(-1.10, 1.75, -0.86), Vector3(-0.84, 2.34, -0.70), Vector3(-0.44, 2.72, -0.38), Vector3(0.0, 2.90, -0.12), Vector3(0.42, 2.88, 0.14), Vector3(0.74, 2.72, 0.42)]


static func model(k: MeshKit) -> void:
	var s := Soft.new()
	# The walkway across the back and a round of boards to stand on by the bell.
	for i in 7:
		k.box(Vector3(-1.29 + 0.43 * i, -0.075, -1.37), Vector3(0.41, 0.15, 0.26), ShipDock.HONEY.darkened(0.05 * (i % 2)))
	k.box(Vector3(0, -0.25, -1.38), Vector3(2.9, 0.2, 0.18), ShipDock.BEAM)
	for i in 3:
		k.box(Vector3(1.17, -0.075, -1.05 + 0.30 * i), Vector3(0.62 - 0.05 * i, 0.15, 0.28), ShipDock.PINE.lightened(0.16 + 0.07 * (i % 2)))
	for at: Vector3 in [Vector3(1.32, 0, -0.45), Vector3(0.98, 0, -0.45)]:
		s.limb(at + Vector3.DOWN * 1.8, at + Vector3.DOWN * 0.10, 0.075, 0.07, ShipDock.BEAM, true, 9)
	ShipDock._console(k, CONSOLE)
	# The pot stands on two posts in the water, fat and glazed, with pebbles and moss in it.
	for x: float in [-1.28, -0.92]:
		s.limb(Vector3(x, -1.9, -0.98), Vector3(x, -0.12, -0.98), 0.085, 0.08, ShipDock.BEAM, true, 9)
	var pot := Vector3(-1.10, 0.0, -1.00)
	var rows: Array = []
	for line: Vector2 in [Vector2(-0.10, 0.02), Vector2(-0.10, 0.22), Vector2(0.00, 0.31), Vector2(0.18, 0.37), Vector2(0.34, 0.35), Vector2(0.44, 0.31), Vector2(0.49, 0.335), Vector2(0.52, 0.32), Vector2(0.47, 0.27)]:
		var ring: Array[Vector3] = []
		for j in 20:
			ring.append(pot + Vector3(cos(TAU * j / 20.0) * line.y, line.x, sin(TAU * j / 20.0) * line.y))
		rows.append(ring)
	s.sheet(rows, func(i: int, j: int) -> Color: return GLAZE if i >= 5 or i == 2 and (j / 2) % 2 == 0 else POT.lightened(0.05 * (i % 2)), pot + Vector3.UP * 0.2, true, false)
	s.ball(pot + Vector3.UP * 0.44, Vector3(0.28, 0.09, 0.28), Color("6f8f4a"), Basis.IDENTITY, 8)
	for i in 4:
		s.ball(pot + Vector3(cos(i * 1.9) * 0.18, 0.50, sin(i * 1.9) * 0.18), Vector3(0.06, 0.04, 0.05), Color("b9b2a4").darkened(0.08 * (i % 2)), Basis.IDENTITY, 6)
	# The bough, thick at the foot and thin where it bends down again.
	var thick := [0.155, 0.135, 0.12, 0.108, 0.095, 0.082, 0.056, 0.032]
	s.chain(_bough, thick, func(i: int) -> Color: return BARK.lightened(0.035 * (i % 2)))
	for i in 5:
		var at := _bough[i + 1].lerp(_bough[i + 2], 0.4)
		s.ring(at, Vector2(thick[i + 1] + 0.004, thick[i + 1] + 0.004), 0.010, BARK.lightened(0.22), Basis.looking_at(_bough[i + 2] - _bough[i + 1]) * Basis(Vector3.RIGHT, PI / 2))
	for twig: Array in _twigs():
		s.chain([twig[0], (twig[0] as Vector3).lerp(twig[1], 0.5) + Vector3.UP * 0.05, twig[1]], [0.036, 0.026, 0.016], func(_i: int) -> Color: return BARK.lightened(0.06))
	# A band and an eye of brass where the rope goes over.
	s.ring(HOOK + Vector3.UP * 0.035, Vector2(0.10, 0.10), 0.022, WalnutModel.BRASS, Basis(Vector3.UP, 1.2) * Basis(Vector3.RIGHT, PI / 2))
	s.ring(HOOK - Vector3.UP * 0.10, Vector2(0.05, 0.05), 0.016, WalnutModel.BRASS, Basis(Vector3.RIGHT, PI / 2))
	# A paper lantern the shape of a hazelnut.
	var lamp := Vector3(-0.80, 1.86, -0.54)
	s.limb(lamp + Vector3.UP * 0.14, Vector3(-0.90, 2.30, -0.63), 0.010, 0.010, ROPE, false, 6)
	s.ball(lamp, Vector3(0.125, 0.15, 0.125), MeshKit.glow(Color("ffd18d"), 0.65), Basis.IDENTITY, 8)
	s.ball(lamp + Vector3.UP * 0.12, Vector3(0.10, 0.045, 0.10), LEAF, Basis.IDENTITY, 7)
	DeepLooks.join(k, s)


static func _twigs() -> Array:
	return [
		[_bough[2], Vector3(-1.62, 2.16, -0.70)], [_bough[3], Vector3(-1.12, 2.86, -0.86)], [_bough[4], Vector3(-0.70, 3.20, -0.02)],
		[_bough[5], Vector3(0.14, 3.32, -0.42)], [_bough[6], Vector3(0.88, 3.16, 0.06)], [_bough[6], Vector3(0.24, 3.00, 0.62)],
	]


## Leaves that stir in the wind, catkins, and two nuts that aren't ripe yet.
static func _foliage(k: MeshKit) -> void:
	k.parts = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for twig: Array in _twigs():
		for i in 11:
			var at := (twig[0] as Vector3).lerp(twig[1], 0.34 + 0.70 * i / 10.0)
			var out := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.25, 0.75), rng.randf_range(-1, 1)).normalized()
			_leaf(k, at, out, rng.randf_range(0.34, 0.50), LEAF.lightened(rng.randf_range(-0.06, 0.22)), i)
	for i in 7:
		_leaf(k, _bough[7], Vector3(cos(i * 0.9), -0.35 + 0.1 * (i % 3), sin(i * 0.9)).normalized(), 0.42, LEAF.lightened(0.03 * i), i)
	for at: Vector3 in [Vector3(-1.60, 2.14, -0.70), Vector3(0.86, 3.14, 0.06), Vector3(-0.68, 3.18, -0.04)]:
		for i in 3:
			var top := at + Vector3(0.05 * (i - 1), 0.0, 0.04 * (i % 2))
			for j in 4:
				k.blob(top - Vector3.UP * (0.05 + j * 0.055), Vector3(0.026, 0.034, 0.026), CATKIN.darkened(0.06 * (j % 2)), 3, 6)
	for at: Vector3 in [Vector3(0.78, 2.62, 0.43), Vector3(-1.08, 2.74, -0.86)]:
		k.blob(at, Vector3(0.062, 0.070, 0.062), Color("c9b070"), 6, 10)
		k.blob(at + Vector3.UP * 0.035, Vector3(0.080, 0.058, 0.080), Color("93bd5c"), 5, 9)


static func _leaf(k: MeshKit, at: Vector3, out: Vector3, long: float, c: Color, turn: int) -> void:
	var side := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(out).normalized()
	var points: Array[Vector3] = []
	for p: Vector2 in [Vector2(0.0, 0.0), Vector2(0.24, 0.34), Vector2(0.56, 0.42), Vector2(0.84, 0.24)]:
		points.append(at + out * long * p.x + side * long * p.y - up * long * 0.10 * p.y)
	var other: Array[Vector3] = []
	for p: Vector2 in [Vector2(0.0, 0.0), Vector2(0.24, 0.34), Vector2(0.56, 0.42), Vector2(0.84, 0.24)]:
		other.append(at + out * long * p.x - side * long * p.y - up * long * 0.10 * p.y)
	var mid := func(t: float) -> Vector3: return at + out * long * t + up * long * 0.05
	var steps := [0.0, 0.24, 0.56, 0.84]
	for half: Array in [points, other]:
		var tone := c if half == points else c.darkened(0.07)
		for i in 3:
			for flip in 2:
				var a: Vector3 = half[i]
				var b: Vector3 = half[i + 1]
				var m: Vector3 = mid.call(steps[i])
				var n: Vector3 = mid.call(steps[i + 1])
				if flip == 0:
					k.tri(a, b, n, tone)
					k.tri(a, n, m, tone)
				else:
					k.tri(a, n, b, tone.darkened(0.12))
					k.tri(a, m, n, tone.darkened(0.12))
	k.cloth(points[3], at + out * long * 1.06, other[3], (up * 0.5 - out * 0.2) * long * 0.5, turn * 0.7, c.lightened(0.08))


static func setup(base: Base, dock: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._block(body, CONSOLE + Vector3(0, 0.45, 0), Vector3(0.26, 0.90, 0.26))
	base._block(body, Vector3(0, -0.08, -1.37), Vector3(3, 0.16, 0.26))
	base._block(body, Vector3(1.17, -0.08, -0.80), Vector3(0.60, 0.16, 0.95))
	base._block(body, Vector3(-1.10, 0.20, -1.00), Vector3(0.62, 0.66, 0.62))
	base._block(body, Vector3(-1.14, 1.30, -0.93), Vector3(0.24, 1.6, 0.24))
	base._glow(root, Vector3(-0.80, 1.86, -0.54), Color("ffcd8b"), 7.0, 1.2)
	if _leaves == null:
		var kit := MeshKit.new()
		_foliage(kit)
		_leaves = kit.commit()
		var line := MeshKit.new()
		line.rod(Vector3.ZERO, Vector3.DOWN, 0.021, 0.021, 6, ROPE, false)
		_rope = line.commit()
		_sling = WalnutModel._make("hazel_hook", _hook)
	WalnutModel.mesh(root, _leaves, Scenery.moving(Scenery.Motion.CLOTH))
	dock.parts["cradle"] = WalnutModel.mesh(root, _sling)
	var rope := WalnutModel.mesh(root, _rope)
	rope.position = HOOK - Vector3.UP * 0.14
	dock.parts["ropes"] = [rope] as Array[MeshInstance3D]
	show_lift(dock, REST)


const REST := -0.55                            # the empty hook waits a little over the waves


## A brass hook with a wooden ball over it, drawn with the ring of the ship at its origin.
static func _hook(k: MeshKit) -> void:
	var s := Soft.new()
	var bend: Array = []
	for i in 9:
		var a := lerpf(-PI * 0.95, PI * 0.42, i / 8.0)
		bend.append(Vector3(0.036 * cos(a), 0.018 + 0.036 * sin(a), 0))
	HazelnutModel.line(s, bend, 0.010, 0.013, WalnutModel.BRASS, 7)
	HazelnutModel.line(s, [bend[-1], Vector3(0.0, 0.075, 0), Vector3(0, HOLD, 0)], 0.013, 0.013, WalnutModel.BRASS, 7)
	s.ball(Vector3(0, HOLD, 0), Vector3(0.052, 0.050, 0.052), WalnutModel.RIM, Basis.IDENTITY, 8)
	s.ring(Vector3(0, HOLD + 0.035, 0), Vector2(0.030, 0.030), 0.013, ROPE)
	DeepLooks.join(k, s)


## The ship lies with its bow out, so the ring on its hood is a little towards the pier.
static func show_lift(dock: Base.Piece, height: float) -> void:
	var ring := Vector3(HOOK.x, height + HazelnutModel.RING.y + 0.05, HOOK.z)
	dock.parts.cradle.position = ring
	var rope: MeshInstance3D = dock.parts.ropes[0]
	rope.scale.y = maxf(0.05, rope.position.y - ring.y - HOLD)
