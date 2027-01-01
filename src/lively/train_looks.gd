class_name TrainLooks
extends RefCounted
## The sushi train: round wooden counters with copper rails, a chubby engine and three wagons.

const BED := 0.112                  # how high a plate lies over the rails
const GAUGE := 0.075
const HONEY := Color("d9a36d")
const SLEEPER := Color("8a5f45")
const RAIL := Color("d98f5c")


static func build(k: MeshKit, kind: String) -> void:
	_counter(k, kind)
	if kind == LivelyData.STATION:
		_signal(k)
		# For its picture: the train on it.
		for i in SushiTrain.WAGONS + 1:
			var x := RailTrack.HALF - 0.03 - SushiTrain.NOSE - SushiTrain.PITCH * i
			TidyLooks.bake(k, engine() if i == 0 else wagon(i - 1), Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x, RailTrack.RAIL_Y, 0)))


## The line through a tile, a bit past both ends for things that should look joined.
static func _along(kind: String, steps: int) -> Array:
	var out: Array = []
	for i in steps + 1:
		var spot := RailTrack.local(kind, float(i) / steps)
		if kind == LivelyData.CORNER:
			spot[0] -= RailTrack.SHIFT
		out.append(spot)
	return out


## A band along the rails: rows of (how far to the side, how high), from the left over the top to the
## right. What's on the left of that way round is outside.
static func _band(k: MeshKit, line: Array, rows: Array, col: Color, caps := false) -> void:
	for i in line.size() - 1:
		for j in rows.size() - 1:
			var quad: Array = []
			for at: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var spot: Array = line[at[0]]
				var side: Vector3 = (spot[1] as Vector3).cross(Vector3.UP)
				quad.append(spot[0] + side * rows[at[1]].x + Vector3.UP * rows[at[1]].y)
			var mid: Vector3 = (quad[0] + quad[2]) * 0.5
			var out: Vector3 = (line[i][1] as Vector3).cross(Vector3.UP) * (rows[j].y - rows[j + 1].y) + Vector3.UP * (rows[j + 1].x - rows[j].x)
			k.quad_out(quad[0], quad[1], quad[2], quad[3], col, mid - out.normalized())
	if not caps:
		return
	for end: int in [0, line.size() - 1]:
		var side: Vector3 = (line[end][1] as Vector3).cross(Vector3.UP)
		var out: Vector3 = line[end][1] * (-1.0 if end == 0 else 1.0)
		var heart: Vector3 = line[end][0] + Vector3.UP * (rows[0].y + rows[rows.size() / 2].y) * 0.5
		for j in rows.size() - 1:
			k.tri_out(heart, line[end][0] + side * rows[j].x + Vector3.UP * rows[j].y, line[end][0] + side * rows[j + 1].x + Vector3.UP * rows[j + 1].y, col.darkened(0.06), heart - out)


static func _counter(k: MeshKit, kind: String) -> void:
	var bend := kind == LivelyData.CORNER
	var line := _along(kind, 12 if bend else 2)
	var top := LivelyData.TOP
	# Honey coloured wood with round edges, a teal belly set back for the knees, and feet.
	_band(k, line, [Vector2(-0.40, top - 0.075), Vector2(-0.47, top - 0.060), Vector2(-0.50, top - 0.034), Vector2(-0.485, top - 0.010), Vector2(-0.45, top), Vector2(-0.155, top), Vector2(-0.145, top - 0.012), Vector2(0.145, top - 0.012), Vector2(0.155, top), Vector2(0.45, top), Vector2(0.485, top - 0.010), Vector2(0.50, top - 0.034), Vector2(0.47, top - 0.060), Vector2(0.40, top - 0.075), Vector2(-0.40, top - 0.075)], HONEY, true)
	var belly := LivelyLooks.TEAL.lightened(0.12)
	_band(k, line, [Vector2(-0.19, 0.09), Vector2(-0.225, 0.13), Vector2(-0.23, 0.62), Vector2(-0.28, top - 0.070), Vector2(0.28, top - 0.070), Vector2(0.23, 0.62), Vector2(0.225, 0.13), Vector2(0.19, 0.09), Vector2(-0.19, 0.09)], belly, true)
	for s: float in [-1.0, 1.0]:
		var trim := [Vector2(s * 0.232, 0.20), Vector2(s * 0.246, 0.205), Vector2(s * 0.246, 0.235), Vector2(s * 0.232, 0.24)]
		if s > 0.0:
			trim.reverse()
		_band(k, line, trim, LivelyLooks.CREAM)
	var spots := _along(kind, 4)
	for i: int in [0, 4]:
		var side: Vector3 = (spots[i][1] as Vector3).cross(Vector3.UP)
		var inward: Vector3 = spots[i][1] * (0.12 if i == 0 else -0.12)
		for s: float in [-1.0, 1.0]:
			k.blob(spots[i][0] + inward + side * s * 0.13 + Vector3.UP * 0.055, Vector3(0.085, 0.065, 0.085), LivelyLooks.BARK, 6, 11)
	for i: int in [1, 3]:
		var side: Vector3 = (spots[i][1] as Vector3).cross(Vector3.UP)
		for s: float in [-1.0, 1.0]:
			CafeLooks.scallop(k, spots[i][0] + side * s * 0.238 + Vector3.UP * 0.36, 0.095, 0.012, LivelyLooks.CREAM, Basis(Vector3.UP, atan2(side.x * s, side.z * s)))
	# The bed with its sleepers, and two copper rails that meet the next tile's.
	var ties := 9 if bend else 11
	var fine := _along(kind, ties * 2)
	for i in ties:
		var spot: Array = fine[i * 2 + 1]
		var side: Vector3 = (spot[1] as Vector3).cross(Vector3.UP)
		k.rod(spot[0] - side * 0.112 + Vector3.UP * (top + 0.002), spot[0] + side * 0.112 + Vector3.UP * (top + 0.002), 0.017, 0.017, 7, SLEEPER)
	for s: float in [-1.0, 1.0]:
		var c := s * GAUGE
		_band(k, line, [Vector2(c - 0.011, top + 0.012), Vector2(c - 0.009, top + 0.030), Vector2(c, top + 0.035), Vector2(c + 0.009, top + 0.030), Vector2(c + 0.011, top + 0.012)], RAIL)


## A little signal and a bell, on the wood at the corner of the station.
static func _signal(k: MeshKit) -> void:
	var at := Vector3(-0.60, LivelyData.TOP, -0.36)
	k.blob(at + Vector3.UP * 0.010, Vector3(0.055, 0.020, 0.055), LivelyLooks.BRASS, 5, 13)
	k.rod(at, at + Vector3.UP * 0.30, 0.014, 0.012, 9, LivelyLooks.CREAM)
	Homely._path(k, [at + Vector3(0, 0.29, 0), at + Vector3(0.03, 0.325, 0), at + Vector3(0.085, 0.32, 0)], 0.010, LivelyLooks.CREAM)
	KitchenLooks.profile(k, at + Vector3(0.085, 0.235, 0), [Vector2(0.042, 0.0), Vector2(0.036, 0.018), Vector2(0.026, 0.048), Vector2(0.010, 0.066), Vector2(0.0, 0.068)], LivelyLooks.BRASS, 1.0, 16)
	k.blob(at + Vector3(0.085, 0.234, 0), Vector3.ONE * 0.011, LivelyLooks.INK, 5, 8)
	k.blob(at + Vector3.UP * 0.31, Vector3.ONE * 0.020, LivelyLooks.CORAL, 6, 10)


## Round in front, with a cab at the back. It looks along -Z, its wheels on the rails at y 0.
static func engine() -> ArrayMesh:
	return LivelyLooks.cached("engine", func(k: MeshKit) -> void:
		_wheels(k, 0.105)
		Homely._soft(k, Vector3(0, 0.048, 0.0), Vector3(0.205, 0.040, 0.345), 0.018, LivelyLooks.INK)
		k.rod(Vector3(0, 0.120, -0.130), Vector3(0, 0.120, 0.045), 0.070, 0.070, 18, LivelyLooks.CORAL)
		k.blob(Vector3(0, 0.120, -0.130), Vector3(0.070, 0.070, 0.040), LivelyLooks.CORAL, 8, 18)
		for z: float in [-0.100, -0.030]:
			Homely._hoop(k, Vector3(0, 0.120, z), 0.070, 0.0065, LivelyLooks.BRASS, Basis(Vector3.RIGHT, PI * 0.5), 20)
		# A stubby chimney with a rice ball on it, a dome, and the cab with a round roof.
		k.rod(Vector3(0, 0.180, -0.105), Vector3(0, 0.222, -0.105), 0.020, 0.027, 12, LivelyLooks.INK)
		k.blob(Vector3(0, 0.236, -0.105), Vector3(0.030, 0.024, 0.030), Color("fffaf0"), 6, 12)
		k.blob(Vector3(0, 0.190, -0.050), Vector3(0.026, 0.024, 0.026), LivelyLooks.BRASS, 6, 12)
		Homely._soft(k, Vector3(0, 0.132, 0.098), Vector3(0.168, 0.150, 0.120), 0.030, LivelyLooks.CREAM)
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(s * 0.082, 0.160, 0.098), Vector3(0.007, 0.028, 0.030), Color("9fd6dd"), 6, 14)
		k.blob(Vector3(0, 0.215, 0.098), Vector3(0.108, 0.026, 0.086), LivelyLooks.TEAL, 7, 20)
		_hook(k, 0.178))


static func lamp() -> ArrayMesh:
	return LivelyLooks.cached("engine_lamp", func(k: MeshKit) -> void:
		k.blob(Vector3(0, 0.135, -0.166), Vector3(0.022, 0.022, 0.014), MeshKit.glow(Color("ffdf9a"), 0.95), 6, 14))


## An open wagon with a round rim a plate sits in.
static func wagon(n: int) -> ArrayMesh:
	var col: Color = [LivelyLooks.MINT, LivelyLooks.HONEY, Color("c79bc0")][n % 3]
	return LivelyLooks.cached("wagon%d" % (n % 3), func(k: MeshKit) -> void:
		_wheels(k, 0.095)
		Homely._soft(k, Vector3(0, 0.050, 0), Vector3(0.180, 0.034, 0.270), 0.016, LivelyLooks.INK)
		KitchenLooks.profile(k, Vector3.ZERO, [Vector2(0.0, 0.066), Vector2(0.100, 0.066), Vector2(0.135, 0.076), Vector2(0.158, 0.098), Vector2(0.166, 0.122), Vector2(0.158, 0.132), Vector2(0.149, 0.122), Vector2(0.140, 0.104), Vector2(0.0, 0.102)], col, 1.0, 28)
		_hook(k, 0.172))


static func _hook(k: MeshKit, z: float) -> void:
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(0, 0.050, s * z * 0.74), Vector3(0, 0.050, s * (z + 0.012)), 0.008, 0.008, 7, LivelyLooks.BRASS)


static func _wheels(k: MeshKit, z: float) -> void:
	for x: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			var at := Vector3(x * GAUGE, 0.030, s * z)
			k.rod(at - Vector3.RIGHT * 0.011, at + Vector3.RIGHT * 0.011, 0.030, 0.030, 14, LivelyLooks.BRASS)
			k.rod(at + Vector3.RIGHT * x * 0.011, at + Vector3.RIGHT * x * 0.018, 0.013, 0.010, 9, LivelyLooks.CREAM)


static func solid(base: Base, p: Base.Piece, body: StaticBody3D) -> void:
	var top := LivelyData.TOP + 0.03
	if p.kind != LivelyData.CORNER:
		base._block(body, Vector3(0, top * 0.5, 0), Vector3(RailTrack.HALF * 2.0, top, RailTrack.DEEP * 1.96))
		return
	var line := _along(p.kind, 4)
	for i in 4:
		var mid: Vector3 = (line[i][0] + line[i + 1][0]) * 0.5
		var way: Vector3 = (line[i + 1][0] - line[i][0]).normalized()
		base._block(body, mid + Vector3.UP * top * 0.5, Vector3(0.36, top, RailTrack.DEEP * 1.94), Basis(Vector3.UP, atan2(-way.z, way.x)))
