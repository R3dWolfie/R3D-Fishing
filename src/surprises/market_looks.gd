class_name MarketLooks
## Five small boats round a float, and the odd things that are swapped there. A boat's bow looks along
## -Z, zero is the waterline. The things stand on y 0 and look along +Z.

const PAINT := [[Color("d2604f"), Color("fdf3dc")], [Color("4f9c95"), Color("e9b94f")], [Color("6f9fc4"), Color("fdf3dc")], [Color("8a7099"), Color("f0a9ac")], [Color("e9b94f"), Color("7d5638")]]
const LONG := 1.55
const WIDE := 0.80
const BENCH := Vector3(0, 0.36, 0.42)        # where they sit
const SHELF := Vector3(0, 0.62, -0.86)       # and where their thing stands
const POLE := 3.1
const FLOAT_R := 1.75
const FLOAT_Y := 0.34


static func shapes() -> Dictionary:
	var out := {"market float": float_(), "market plank": plank()}
	for i in PAINT.size():
		out["market boat %d" % i] = boat(i)
	return out


static func _hull(u: float, t: float, in_ := 0.0) -> Vector3:
	# u along from bow to stern, t round from one side over the keel to the other.
	var full := pow(maxf(0.0, 1.0 - pow(absf(u), 3.2)), 0.55)
	var rim := 0.40 + 0.17 * pow(absf(u), 2.4)
	var a := PI * t
	return Vector3(cos(a) * (WIDE - in_) * full, rim - (rim + 0.26 - in_) * pow(sin(a), 0.75) * (0.35 + 0.65 * full), u * (LONG - in_))


## The inside of the edge, all the way round: no sea in there.
static func rim() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for a in 40:
		var u := cos(TAU * a / 40.0)
		out.append(_hull(u * 0.99, 0.0 if a < 20 else 1.0, 0.03))
	return out


static func boat(i: int) -> ArrayMesh:
	return OddLooks.made("market boat%d" % i, func(s: Soft) -> void:
		var paint: Array = PAINT[i]
		for in_: float in [0.0, 0.055]:
			var rows: Array = []
			for a in 23:
				var row: Array[Vector3] = []
				for b in 15:
					row.append(_hull(lerpf(-1.0, 1.0, a / 22.0), b / 14.0, in_))
				rows.append(row)
			s.sheet(rows, func(_a: int, b: int) -> Color: return (paint[1] if b in [0, 13] else paint[0]) if in_ == 0.0 else OddLooks.PALE.darkened(0.08), Vector3(0, 0.35, 0), false, in_ > 0.0)
		for side: float in [0.0, 1.0]:
			var rim: Array = []
			for a in 21:
				rim.append(_hull(lerpf(-0.995, 0.995, a / 20.0), side, 0.028) + Vector3(0, 0.012, 0))
			s.chain(rim, rim.map(func(_one: Vector3) -> float: return 0.036), func(_n: int) -> Color: return OddLooks.WOOD)
		for end: float in [-1.0, 1.0]:
			var a := _hull(0.985 * end, 0.0, 0.028) + Vector3(0, 0.012, 0)
			s.limb(a, a * Vector3(-1, 1, 1), 0.040, 0.040, OddLooks.WOOD, true, 10)
		DawnBoatModel.slab(s, Vector3(0, BENCH.y - 0.04, BENCH.z), Vector3(1.36, 0.07, 0.34), OddLooks.WOOD)
		DawnBoatModel.slab(s, Vector3(0, 0.02, 0.05), Vector3(0.92, 0.06, 1.75), OddLooks.WOOD.darkened(0.12))
		# A shelf at the bow with a cloth over it.
		DawnBoatModel.slab(s, Vector3(0, SHELF.y - 0.035, SHELF.z), Vector3(0.86, 0.06, 0.46), OddLooks.WOOD)
		for k in 9:
			var x := -0.40 + 0.10 * k
			s.drop(Vector3(x, SHELF.y - 0.01, SHELF.z - 0.225), Vector3(x, SHELF.y - 0.17, SHELF.z - 0.245), 0.056, 0.016, paint[k % 2], true)
		# Two hoops and a striped roof.
		var roof: Array = []
		for z: float in [-0.30, 0.02, 0.34, 0.66, 0.98]:
			var row: Array[Vector3] = []
			for k in 13:
				var a := PI * k / 12.0
				row.append(Vector3(cos(a) * 0.80, 1.30 + sin(a) * 0.50 + 0.02 * sin(z * 9.0 + k), z))
			roof.append(row)
		s.sheet(roof, func(_a: int, k: int) -> Color: return paint[(k / 2) % 2], Vector3(0, 0.9, 0.3), false, true)
		for z: float in [-0.28, 0.96]:
			for side: float in [-1.0, 1.0]:
				s.limb(Vector3(0.70 * side, 0.36, z), Vector3(0.80 * side, 1.30, z), 0.026, 0.024, OddLooks.DARK, true, 8)
			var hoop: Array = []
			for k in 13:
				var a := PI * k / 12.0
				hoop.append(Vector3(cos(a) * 0.79, 1.28 + sin(a) * 0.49, z))
			s.chain(hoop, hoop.map(func(_one: Vector3) -> float: return 0.024), func(_n: int) -> Color: return OddLooks.DARK))


## Round boards on four barrels, a pole with a lamp in the middle, a rope round it.
static func float_() -> ArrayMesh:
	return OddLooks.made("market float", func(s: Soft) -> void:
		for i in 10:
			var x := -1.53 + 0.34 * i
			var half := sqrt(maxf(0.0, FLOAT_R * FLOAT_R - x * x))
			DawnBoatModel.slab(s, Vector3(x, FLOAT_Y - 0.05, 0), Vector3(half * 2.0, 0.10, 0.325), OddLooks.PALE.darkened(0.05 * (i % 3)), Basis(Vector3.UP, PI * 0.5))
		for i in 4:
			var a := TAU * i / 4.0 + 0.4
			var at := Vector3(cos(a), 0, sin(a)) * 1.02
			var along := Vector3(-sin(a), 0, cos(a)) * 0.42
			s.limb(at - along, at + along, 0.24, 0.24, OddLooks.WOOD, false, 14)
			for end: float in [-1.0, 1.0]:
				s.ball(at + along * end, Vector3(0.24, 0.24, 0.24) * 0.98, OddLooks.WOOD.darkened(0.15), Basis.IDENTITY, 9)
			s.ring(at, Vector2(0.245, 0.245), 0.020, OddLooks.DARK, Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, PI * 0.5))
		s.limb(Vector3(0, FLOAT_Y, 0), Vector3(0, POLE, 0), 0.055, 0.042, OddLooks.DARK, true, 10)
		TokenLooks.turn(s, Vector3(0, FLOAT_Y, 0), [[0.0, 0.0], [0.0, 0.20], [0.06, 0.20], [0.10, 0.10], [0.10, 0.0]], func(_i: int, _j: int) -> Color: return OddLooks.WOOD, 16)
		s.ball(Vector3(0, POLE + 0.12, 0), Vector3(0.15, 0.17, 0.15), MeshKit.glow(Color("ffd890"), 0.6), Basis.IDENTITY, 10)
		s.ball(Vector3(0, POLE + 0.28, 0), Vector3(0.10, 0.045, 0.10), OddLooks.BRASS, Basis.IDENTITY, 8)
		s.star(Vector3(0, POLE + 0.42, 0), 0.12, OddLooks.MUSTARD))


## From the float to the end of the pier, its hinge at the origin, 3.1 m along +Z.
static func plank() -> ArrayMesh:
	return OddLooks.made("market plank", func(s: Soft) -> void:
		for x: float in [-0.21, 0.21]:
			DawnBoatModel.slab(s, Vector3(x, 0, 1.55), Vector3(3.2, 0.075, 0.40), OddLooks.WOOD.lightened(0.06 if x > 0.0 else 0.0), Basis(Vector3.UP, PI * 0.5))
		for i in 7:
			s.limb(Vector3(-0.38, 0.05, 0.30 + 0.42 * i), Vector3(0.38, 0.05, 0.30 + 0.42 * i), 0.024, 0.024, OddLooks.DARK, true, 7))


# ------------------------------------------------------------------ what there is

## Folded, and one sleeve too many.
static func jumper(s: Soft) -> void:
	for i in 5:
		DawnBoatModel.slab(s, Vector3(0, 0.030 + 0.030 * i, 0), Vector3(0.36 - 0.012 * i, 0.040, 0.27), OddLooks.RED if i % 2 else OddLooks.CREAM)
	s.ring(Vector3(0, 0.180, -0.05), Vector2(0.075, 0.055), 0.020, OddLooks.TEAL)
	for one: Array in [[Vector3(-0.15, 0.165, 0.02), Vector3(-0.05, 0.185, 0.125), Vector3(-0.06, 0.12, 0.175)], [Vector3(0.15, 0.165, 0.02), Vector3(0.07, 0.185, 0.115), Vector3(0.09, 0.11, 0.175)], [Vector3(0.02, 0.165, 0.05), Vector3(0.02, 0.200, 0.13), Vector3(0.015, 0.07, 0.185)]]:
		s.chain(one, [0.040, 0.038, 0.034], func(_i: int) -> Color: return OddLooks.RED)
		s.ball(one[2], Vector3(0.037, 0.022, 0.037), OddLooks.TEAL, Basis.IDENTITY, 7)


static func fog(s: Soft) -> void:
	TokenLooks.turn(s, Vector3.ZERO, [[0.0, 0.0], [0.0, 0.100], [0.015, 0.118], [0.17, 0.118], [0.215, 0.085], [0.225, 0.078], [0.225, 0.0]], func(_i: int, _j: int) -> Color: return Color("cfe0e4"), 22)
	TokenLooks.turn(s, Vector3(0, 0.215, 0), [[0.0, 0.0], [0.0, 0.092], [0.045, 0.092], [0.055, 0.075], [0.055, 0.0]], func(_i: int, _j: int) -> Color: return OddLooks.BRASS, 20)
	for i in 6:
		s.ball(Vector3(0.055 * sin(i * 2.4), 0.055 + 0.024 * i, 0.055 * cos(i * 2.4)), Vector3(0.080, 0.036, 0.080), Color(1, 1, 1, 0.9), Basis.IDENTITY, 7)
	DawnBoatModel.slab(s, Vector3(0, 0.10, 0.119), Vector3(0.130, 0.075, 0.012), OddLooks.CREAM)
	for i in 2:
		s.limb(Vector3(-0.045, 0.114 - 0.026 * i, 0.127), Vector3(0.045 - 0.03 * i, 0.114 - 0.026 * i, 0.127), 0.0045, 0.0045, OddLooks.INK, true, 5)


## Tuck's metre, folded once, on a block.
static func metre(s: Soft) -> void:
	DawnBoatModel.slab(s, Vector3(0, 0.03, 0), Vector3(0.36, 0.06, 0.14), OddLooks.WOOD)
	for side: float in [-1.0, 1.0]:
		var tip := Vector3(0.150 * side, 0.055, 0.0)
		var top := Vector3(0.0, 0.40, 0.012 * side)
		var way := (top - tip).normalized()
		DawnBoatModel.slab(s, (tip + top) * 0.5, Vector3(tip.distance_to(top), 0.052, 0.018), Color("f2c230"), Basis(way, Vector3.BACK.cross(way).normalized(), Vector3.BACK))
		for i in 7:
			var on := tip.lerp(top, 0.12 + 0.125 * i)
			s.limb(on + Vector3(0, 0, 0.012), on + Vector3.BACK.cross(way).normalized() * 0.018 + Vector3(0, 0, 0.012), 0.0032, 0.0032, OddLooks.INK, true, 5)
	s.ball(Vector3(0, 0.40, 0.0), Vector3(0.026, 0.026, 0.026), OddLooks.BRASS, Basis.IDENTITY, 8)


## A round clock on two feet with two bells, its hands on midnight.
static func clock(s: Soft) -> void:
	var up := Vector3(0, 0.165, 0)
	s.ball(up, Vector3(0.130, 0.130, 0.060), OddLooks.PLUM, Basis.IDENTITY, 13)
	s.ball(up + Vector3(0, 0, 0.032), Vector3(0.106, 0.106, 0.036), OddLooks.CREAM, Basis.IDENTITY, 12)
	s.ring(up + Vector3(0, 0, 0.044), Vector2(0.108, 0.108), 0.011, OddLooks.BRASS, Basis(Vector3.RIGHT, PI * 0.5))
	for i in 12:
		var a := TAU * i / 12.0
		s.ball(up + Vector3(sin(a) * 0.082, cos(a) * 0.082, 0.062), Vector3.ONE * (0.0085 if i % 3 == 0 else 0.005), OddLooks.INK, Basis.IDENTITY, 5)
	s.limb(up + Vector3(0, 0, 0.071), up + Vector3(-0.004, 0.050, 0.068), 0.0065, 0.005, OddLooks.INK, true, 6)
	s.limb(up + Vector3(0, 0, 0.072), up + Vector3(0.004, 0.072, 0.066), 0.0050, 0.004, OddLooks.RED, true, 6)
	for side: float in [-1.0, 1.0]:
		s.limb(up + Vector3(0.07 * side, -0.10, 0), Vector3(0.095 * side, 0.012, 0), 0.016, 0.014, OddLooks.BRASS, true, 7)
		s.ball(up + Vector3(0.075 * side, 0.142, 0), Vector3(0.050, 0.036, 0.050), OddLooks.BRASS, Basis(Vector3.BACK, -0.5 * side), 9)
	s.limb(up + Vector3(0, 0.12, 0), up + Vector3(0, 0.19, 0), 0.010, 0.010, OddLooks.DARK, true, 6)
	s.ball(up + Vector3(0, 0.195, 0), Vector3.ONE * 0.019, OddLooks.DARK, Basis.IDENTITY, 7)


## A grand piano for one paw: three legs, a lid that stands up and ten keys.
static func piano(s: Soft) -> void:
	var wood := Color("4a3f58")
	for at: Vector3 in [Vector3(-0.14, 0, 0.08), Vector3(0.14, 0, 0.08), Vector3(-0.05, 0, -0.17)]:
		s.limb(at + Vector3(0, 0.018, 0), at + Vector3(0, 0.15, 0), 0.016, 0.022, wood, true, 9)
		s.ball(at + Vector3(0, 0.014, 0), Vector3.ONE * 0.018, OddLooks.BRASS, Basis.IDENTITY, 6)
	var edge: Array[Vector3] = []
	for i in 24:
		var a := TAU * i / 24.0
		var r := 0.185 + 0.035 * cos(a * 2.0 + 0.9)
		edge.append(Vector3(cos(a) * r, 0, sin(a) * r * 1.05 - 0.035))
	for one: Array in [[0.15, 0.225, wood], [0.226, 0.232, OddLooks.BRASS.darkened(0.1)]]:
		var rows: Array = []
		for part: Array in [[one[0], 0.0], [one[0], 0.98], [lerpf(one[0], one[1], 0.5), 1.0], [one[1], 0.98], [one[1], 0.0]]:
			var row: Array[Vector3] = []
			for p in edge:
				row.append(Vector3(p.x * part[1], part[0], (p.z + 0.035) * part[1] - 0.035))
			rows.append(row)
		s.sheet(rows, func(_i: int, _j: int) -> Color: return one[2], Vector3(0, (one[0] + one[1]) * 0.5, -0.035), true, false)
	DawnBoatModel.slab(s, Vector3(0, 0.185, 0.185), Vector3(0.36, 0.060, 0.090), wood)
	for i in 10:
		DawnBoatModel.slab(s, Vector3(-0.148 + 0.033 * i, 0.220, 0.190), Vector3(0.030, 0.014, 0.080), OddLooks.CREAM)
		if not i in [2, 6, 9]:
			DawnBoatModel.slab(s, Vector3(-0.1315 + 0.033 * i, 0.232, 0.172), Vector3(0.016, 0.014, 0.046), OddLooks.INK)
	# The lid, propped open.
	var lid: Array = []
	for part: Array in [[0.0, 0.007], [1.0, 0.007], [1.0, -0.007], [0.0, -0.007]]:
		var row: Array[Vector3] = []
		for p in edge:
			var flat := Vector3((p.x + 0.19) * part[0], part[1], (p.z + 0.035) * part[0])
			row.append(Vector3(-0.19, 0.240, -0.035) + Basis(Vector3.BACK, 0.75) * flat)
		lid.append(row)
	s.sheet(lid, func(_i: int, _j: int) -> Color: return wood.lightened(0.08), Vector3(-0.05, 0.36, -0.035), true, false)
	s.limb(Vector3(0.10, 0.225, 0.02), Vector3(0.035, 0.445, 0.02), 0.006, 0.006, OddLooks.BRASS, true, 6)
