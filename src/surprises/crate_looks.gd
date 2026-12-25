class_name CrateLooks
## The crate that ticks, and the tin penguins in it. A penguin stands on y 0 and looks along -Z.

const TIN := Color("4d6480")
const BELLY := Color("f4efe2")
const KEY := Vector3(0, 0.225, 0.118)


static func shapes() -> Dictionary:
	return {"crate": crate(), "crate lid": lid(), "tin penguin": penguin(), "tin key": key()}


static func crate() -> ArrayMesh:
	return OddLooks.made("crate", func(s: Soft) -> void:
		for y: float in [0.13, 0.36, 0.59]:
			for side: float in [-1.0, 1.0]:
				DawnBoatModel.slab(s, Vector3(0, y, 0.44 * side), Vector3(1.10, 0.205, 0.05), OddLooks.PALE.darkened(0.05 * float(y > 0.3 and y < 0.5)))
				DawnBoatModel.slab(s, Vector3(0.53 * side, y, 0), Vector3(0.86, 0.205, 0.05), OddLooks.PALE.darkened(0.08), Basis(Vector3.UP, PI * 0.5))
		for x: float in [-0.53, 0.53]:
			for z: float in [-0.44, 0.44]:
				s.limb(Vector3(x, 0.03, z), Vector3(x, 0.70, z), 0.055, 0.055, OddLooks.WOOD, true, 9)
		DawnBoatModel.slab(s, Vector3(0, 0.05, 0), Vector3(1.0, 0.06, 0.84), OddLooks.DARK)
		# Handles of rope, and a red stamp on both sides: an arrow that points down.
		for side: float in [-1.0, 1.0]:
			s.arc(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.575 * side, 0.44, 0)), Vector2(0.13, 0.12), PI, TAU, 0.021, OddLooks.ROPE, 8)
			s.limb(Vector3(-0.30, 0.46, 0.472 * side), Vector3(-0.30, 0.28, 0.472 * side), 0.016, 0.016, OddLooks.RED, true, 6)
			for turn: float in [-1.0, 1.0]:
				s.limb(Vector3(-0.30, 0.25, 0.472 * side), Vector3(-0.30 + 0.065 * turn, 0.32, 0.472 * side), 0.016, 0.016, OddLooks.RED, true, 6))


## With a cloth of straw under it. Its hinge is at the back edge.
static func lid() -> ArrayMesh:
	return OddLooks.made("crate lid", func(s: Soft) -> void:
		for i in 4:
			DawnBoatModel.slab(s, Vector3(0, 0.035, -0.11 - 0.245 * i), Vector3(1.20, 0.06, 0.225), OddLooks.PALE.darkened(0.05 * (i % 2)))
		for x: float in [-0.40, 0.40]:
			DawnBoatModel.slab(s, Vector3(x, 0.085, -0.48), Vector3(0.12, 0.045, 0.94), OddLooks.WOOD))


static func penguin() -> ArrayMesh:
	return OddLooks.made("tin penguin", func(s: Soft) -> void:
		s.ball(Vector3(0, 0.185, 0), Vector3(0.128, 0.165, 0.118), TIN, Basis.IDENTITY, 12)
		s.ball(Vector3(0, 0.168, -0.026), Vector3(0.101, 0.132, 0.099), BELLY, Basis.IDENTITY, 11)
		s.ball(Vector3(0, 0.365, 0), Vector3(0.099, 0.092, 0.095), TIN, Basis.IDENTITY, 11)
		for side: float in [-1.0, 1.0]:
			# A pale face in two halves, with eyes painted on.
			s.ball(Vector3(0.037 * side, 0.368, -0.036), Vector3(0.049, 0.058, 0.064), BELLY, Basis.IDENTITY, 9)
			s.ball(Vector3(0.042 * side, 0.384, -0.089), Vector3(0.016, 0.019, 0.013), OddLooks.INK, Basis(Vector3.UP, -0.35 * side), 7)
			s.ball(Vector3(0.047 * side, 0.392, -0.101), Vector3.ONE * 0.0052, OddLooks.shine(), Basis.IDENTITY, 5)
			s.ball(Vector3(0.071 * side, 0.352, -0.074), Vector3(0.018, 0.012, 0.012), OddLooks.PINK, Basis(Vector3.UP, -0.7 * side), 6)
			s.drop(Vector3(0.116 * side, 0.265, 0.005), Vector3(0.178 * side, 0.100, 0.018), 0.042, 0.017, TIN.darkened(0.08), true, Vector3.RIGHT)
			s.ball(Vector3(0.056 * side, 0.017, -0.034), Vector3(0.050, 0.018, 0.068), OddLooks.BEAK, Basis(Vector3.UP, -0.22 * side), 8)
			for y: float in [0.13, 0.20, 0.27]:
				s.ball(Vector3(0.113 * side * (1.0 if y > 0.1 else 0.9), y, 0.050), Vector3.ONE * 0.0075, OddLooks.BRASS, Basis.IDENTITY, 5)
		s.drop(Vector3(0, 0.356, -0.088), Vector3(0, 0.345, -0.150), 0.024, 0.019, OddLooks.BEAK, false, Vector3.UP)
		s.bow(Vector3(0, 0.282, -0.108), 0.030, OddLooks.RED)
		s.ball(Vector3(0, 0.050, 0.108), Vector3(0.038, 0.017, 0.045), TIN, Basis.IDENTITY, 6)
		s.ring(Vector3(0, 0.286, 0), Vector2(0.089, 0.085), 0.008, OddLooks.BRASS)
		s.ball(KEY - Vector3(0, 0, 0.006), Vector3(0.019, 0.019, 0.012), OddLooks.BRASS, Basis.IDENTITY, 7))


## Turns round its own axis, along Z.
static func key() -> ArrayMesh:
	return OddLooks.made("tin key", func(s: Soft) -> void:
		s.limb(Vector3.ZERO, Vector3(0, 0, 0.055), 0.010, 0.010, OddLooks.BRASS, true, 7)
		for side: float in [-1.0, 1.0]:
			s.ring(Vector3(0.034 * side, 0, 0.066), Vector2(0.029, 0.024), 0.009, OddLooks.BRASS, Basis(Vector3.RIGHT, PI * 0.5)))
