class_name SmallLooks
extends RefCounted
## Little things somebody made at a bench: a pot, a vase, a moon lamp, a candle, the stand of a
## figurine and the plush otter. All round, and as big as they always were, so whatever stands
## in them or on them still does.

const CREAM := Color("fff3da")
const TEAL := Color("4fa3a5")
const CORAL := Color("e2604f")
const PINK := Color("f2a3a0")
const CLAY := Color("d98850")
const DARK := Color("2a2233")
const SIDES := 18


static func build(k: MeshKit, kind: String) -> bool:
	var s := Soft.new()
	match kind:
		"pot":
			_turn(s, [[0.0, 0.004], [0.112, 0.0], [0.126, 0.014], [0.146, 0.10], [0.164, 0.19]], CLAY)
			_turn(s, [[0.164, 0.188], [0.190, 0.194], [0.203, 0.214], [0.203, 0.246], [0.192, 0.268], [0.176, 0.272], [0.164, 0.262], [0.160, 0.246]], CLAY.lightened(0.12))
			_turn(s, [[0.163, 0.248], [0.120, 0.256], [0.055, 0.262], [0.0, 0.264]], Color("5e4230"))
			for i in 9:
				var a := i * TAU / 9.0
				s.ball(Vector3(cos(a) * 0.150, 0.118, sin(a) * 0.150), Vector3(0.019, 0.026, 0.010), CREAM, Basis(Vector3.UP, PI / 2 - a), 6)
		"vase":
			_turn(s, [[0.0, 0.004], [0.074, 0.0], [0.092, 0.012], [0.128, 0.060], [0.144, 0.112]], TEAL)
			_turn(s, [[0.144, 0.112], [0.143, 0.142], [0.132, 0.172]], CREAM)
			_turn(s, [[0.132, 0.172], [0.105, 0.212], [0.074, 0.246], [0.063, 0.270]], TEAL.lightened(0.10))
			_turn(s, [[0.063, 0.270], [0.066, 0.294], [0.084, 0.326], [0.094, 0.338], [0.089, 0.346], [0.074, 0.334], [0.056, 0.296]], CREAM)
			_turn(s, [[0.056, 0.298], [0.0, 0.296]], TEAL.darkened(0.45))
			for i in 8:
				var a := i * TAU / 8.0
				s.ball(Vector3(cos(a) * 0.142, 0.140, sin(a) * 0.142), Vector3(0.020, 0.020, 0.010), CORAL, Basis(Vector3.UP, PI / 2 - a), 6)
		"moon_lamp":
			_turn(s, [[0.0, 0.002], [0.150, 0.0], [0.166, 0.014], [0.164, 0.040], [0.132, 0.066], [0.112, 0.092], [0.094, 0.100], [0.0, 0.100]], Pieces.WOOD)
			var moon := MeshKit.glow(Color("fbe6b4"), 0.42)
			s.ball(Vector3(0, 0.36, 0), Vector3.ONE * 0.28, moon, Basis.IDENTITY, 12)
			# Shallow dents all the way round, some of them side by side.
			for row: Array in [[0.55, 0.42, 0.070], [0.95, 0.20, 0.042], [2.10, -0.10, 0.082], [2.55, 0.38, 0.045], [3.55, 0.30, 0.074], [4.05, -0.28, 0.052], [5.10, 0.05, 0.080], [5.65, 0.52, 0.048], [0.15, -0.42, 0.050]]:
				var way := Vector3(cos(row[0]) * cos(row[1]), sin(row[1]), sin(row[0]) * cos(row[1]))
				var flat := Basis(Quaternion(Vector3.UP, way))
				s.ball(Vector3(0, 0.36, 0) + way * 0.274, Vector3(row[2], 0.012, row[2]), MeshKit.glow(Color("d6b673"), 0.30), flat, 7)
		"figurine":
			_turn(s, [[0.0, 0.002], [0.186, 0.0], [0.202, 0.012], [0.200, 0.034], [0.182, 0.052], [0.160, 0.060], [0.0, 0.062]], Pieces.DARK)
			s.ring(Vector3(0, 0.053, 0), Vector2(0.150, 0.150), 0.009, Color("d8a24a"))
			s.limb(Vector3(0, 0.06, 0), Vector3(0, 0.2, 0), 0.015, 0.012, Color("b9c0c9"))
		"candle":
			_turn(s, [[0.0, 0.004], [0.108, 0.0], [0.130, 0.012], [0.138, 0.036], [0.130, 0.042], [0.112, 0.026], [0.0, 0.022]], Pieces.WOOD)
			s.ring(Vector3(0.155, 0.034, 0), Vector2(0.036, 0.036), 0.010, Pieces.WOOD, Basis(Vector3.RIGHT, PI / 2))
			_turn(s, [[0.056, 0.022], [0.058, 0.050], [0.048, 0.062]], Pieces.PALE)
			_turn(s, [[0.042, 0.03], [0.043, 0.33], [0.038, 0.352], [0.022, 0.350], [0.0, 0.344]], CREAM)
			# Wax that ran down, and stopped.
			for row: Array in [[0.4, 0.255, 0.014], [2.2, 0.290, 0.011], [3.9, 0.215, 0.015], [5.3, 0.300, 0.010]]:
				var side := Vector3(cos(row[0]), 0, sin(row[0])) * 0.040
				s.limb(side + Vector3(0, 0.342, 0), side + Vector3(0, row[1], 0), 0.009, row[2], CREAM.lightened(0.3))
			s.limb(Vector3(0, 0.344, 0), Vector3(0.003, 0.376, 0), 0.005, 0.004, DARK, true, 6)
			s.drop(Vector3(0.002, 0.366, 0), Vector3(0.006, 0.492, 0), 0.030, 0.030, MeshKit.glow(Color("ffd25e"), 1.0))
		"plush":
			_plush(s)
		_:
			return false
	k.verts.append_array(s.verts)
	k.norms.append_array(s.norms)
	k.cols.append_array(s.cols)
	return true


## Turned on a wheel: [how wide, how high] from the foot outwards, up, and over the rim inside.
static func _turn(s: Soft, profile: Array, c: Color) -> void:
	var lean: Array[Vector2] = []
	for i in profile.size():
		var a: Array = profile[maxi(i - 1, 0)]
		var b: Array = profile[mini(i + 1, profile.size() - 1)]
		lean.append(Vector2(float(b[1]) - float(a[1]), float(a[0]) - float(b[0])).normalized())
	var point := func(i: int, a: float) -> Vector3: return Vector3(cos(a) * float(profile[i][0]), profile[i][1], sin(a) * float(profile[i][0]))
	var out := func(i: int, a: float) -> Vector3: return Vector3(cos(a) * lean[i].x, lean[i].y, sin(a) * lean[i].x)
	for i in profile.size() - 1:
		for n in SIDES:
			var a := TAU * n / SIDES
			var b := TAU * (n + 1) / SIDES
			for t: Array in [[[i, a], [i + 1, b], [i + 1, a]], [[i, a], [i, b], [i + 1, b]]]:
				for q: Array in t:
					s.verts.append(point.call(q[0], q[1]))
					s.norms.append(out.call(q[0], q[1]))
					s.cols.append(c)


## An otter that has been hugged a lot: a stitched tummy, button eyes, and a shell to hold on to.
static func _plush(s: Soft) -> void:
	var fur := Color("c98a55")
	var deep := fur.darkened(0.16)
	s.drop(Vector3(0.05, 0.050, 0.07), Vector3(0.245, 0.044, 0.02), 0.058, 0.034, deep, true, Vector3.UP)
	s.ball(Vector3(0, 0.155, 0), Vector3(0.150, 0.155, 0.135), fur, Basis.IDENTITY, 10)
	s.ball(Vector3(0, 0.150, -0.050), Vector3(0.106, 0.118, 0.096), CREAM, Basis.IDENTITY, 10)
	for i in 5:                                       # the seam
		s.limb(Vector3(-0.010, 0.080 + i * 0.030, -0.1435 - sin((i + 0.6) / 5.2 * PI) * 0.0035), Vector3(0.010, 0.084 + i * 0.030, -0.1435 - sin((i + 0.6) / 5.2 * PI) * 0.0035), 0.0032, 0.0032, deep, true, 6)
	s.ball(Vector3(0, 0.372, -0.005), Vector3(0.176, 0.128, 0.146), fur, Basis.IDENTITY, 12)
	for x: float in [-1.0, 1.0]:
		s.ball(Vector3(0.150 * x, 0.443, 0.012), Vector3(0.030, 0.028, 0.020), deep, Basis.IDENTITY, 8)
		s.ball(Vector3(0.040 * x, 0.333, -0.132), Vector3(0.058, 0.042, 0.034), CREAM, Basis.IDENTITY, 9)
		for w in 3:                                  # whiskers of thick thread
			s.limb(Vector3(0.076 * x, 0.338 - w * 0.012, -0.146), Vector3((0.176 - w * 0.012) * x, 0.350 - w * 0.026, -0.150), 0.0036, 0.0026, deep.darkened(0.3), true, 6)
		s.ball(Vector3(0.076 * x, 0.392, -0.128), Vector3(0.021, 0.024, 0.012), DARK, Basis(Vector3.UP, -0.42 * x), 8)
		s.ball(Vector3(0.071 * x, 0.401, -0.139), Vector3(0.007, 0.008, 0.004), Color.WHITE, Basis(Vector3.UP, -0.42 * x), 5)
		s.ball(Vector3(0.124 * x, 0.352, -0.102), Vector3(0.024, 0.016, 0.010), PINK, Basis(Vector3.UP, -0.75 * x), 7)
		s.ball(Vector3(0.094 * x, 0.045, -0.118), Vector3(0.052, 0.050, 0.060), fur, Basis.IDENTITY, 9)
		s.ball(Vector3(0.096 * x, 0.048, -0.166), Vector3(0.030, 0.031, 0.015), CREAM, Basis.IDENTITY, 7)
		s.limb(Vector3(0.128 * x, 0.232, -0.030), Vector3(0.050 * x, 0.178, -0.150), 0.036, 0.031, fur)
	s.ball(Vector3(0, 0.360, -0.166), Vector3(0.025, 0.016, 0.012), DARK, Basis.IDENTITY, 7)
	# The shell between its paws.
	for i in 5:
		var a := (i - 2) * 0.42
		s.limb(Vector3(0, 0.150, -0.172), Vector3(sin(a) * 0.050, 0.150 + cos(a) * 0.058, -0.176), 0.010, 0.017, [PINK, CREAM][i % 2], true, 8)
	s.bow(Vector3(0, 0.262, -0.132), 0.075, CORAL)
