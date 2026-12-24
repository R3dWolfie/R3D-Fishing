class_name BayLooks
## Round, warm things for the pier: lamp posts and their lanterns, the second boat, the market
## boat's mark, the tea stall, the fishing boats out in the bay, and gulls that sit still.

const POLE := Color("6a4c38")
const BRASS := Color("d9a350")
const CREAM := Color("f6e6c6")
const GLASS := Color("ffbf62")
const RIBBON := [Color("f0755f"), Color("f6c14e"), Color("7fb58c"), Color("6fa9cf"), Color("d58fc0")]
const HINGE := Vector3(0.46, 1.80, 0)            # from the top of a post, out over the water
const TIP := Vector3(0, 1.86, 0)                 # where strings are tied
const MARK_Z := 1.95                             # the market boat's board, from the middle of its berth
const STALL_BACK := Vector3(0.06, 0, -0.62)         # where whoever pours the tea stands

static var _made := {}


static func _cached(key: String, fill: Callable) -> ArrayMesh:
	if not _made.has(key):
		var k := MeshKit.new()
		fill.call(k)
		k.soften(0.9)
		_made[key] = k.commit()
	return _made[key]


## A lamp post on top of a pier post, bent out over the water at +X.
static func pole() -> ArrayMesh:
	return _cached("pole", func(k: MeshKit) -> void:
		k.blob(Vector3(0, 0.02, 0), Vector3(0.16, 0.075, 0.16), BRASS.darkened(0.12), 5, 10)
		k.rod(Vector3(0, -0.05, 0), Vector3(0, 1.62, 0), 0.062, 0.046, 8, POLE)
		k.blob(Vector3(0, 0.86, 0), Vector3(0.078, 0.05, 0.078), POLE.lightened(0.12), 4, 8)
		var last := Vector3(0, 1.60, 0)
		for i in range(1, 8):
			var a := PI * i / 8.0
			var at := Vector3(HINGE.x * 0.5 - cos(a) * HINGE.x * 0.5, 1.60 + sin(a) * 0.27 + 0.20 * i / 8.0, 0)
			k.rod(last, at, 0.044, 0.042, 7, POLE, false)
			k.blob(at, Vector3.ONE * 0.043, POLE, 4, 7)
			last = at
		k.rod(last, HINGE, 0.040, 0.032, 7, POLE, false)
		k.blob(HINGE, Vector3.ONE * 0.048, BRASS, 4, 7)
		k.blob(TIP, Vector3(0.07, 0.075, 0.07), BRASS, 5, 8))


## A round-bellied lantern. Its top is the hinge; alpha says how much is glass.
static func lantern() -> ArrayMesh:
	return _cached("lantern", func(k: MeshKit) -> void:
		k.rod(Vector3.ZERO, Vector3(0, -0.11, 0), 0.013, 0.013, 5, POLE.darkened(0.2))
		k.blob(Vector3(0, -0.12, 0), Vector3(0.075, 0.045, 0.075), BRASS, 4, 9)
		k.blob(Vector3(0, -0.165, 0), Vector3(0.155, 0.055, 0.155), BRASS.darkened(0.1), 5, 12)
		k.blob(Vector3(0, -0.345, 0), Vector3(0.20, 0.205, 0.20), Color(GLASS, 0.05), 8, 14)
		for i in 3:
			var a := TAU * i / 3.0
			var side := Vector3(cos(a), 0, sin(a))
			var last := Vector3(0, -0.17, 0) + side * 0.13
			for j in range(1, 7):
				var t := j / 6.0
				var at := Vector3(0, -0.17 - 0.35 * t, 0) + side * (0.13 + 0.085 * sin(PI * t))
				k.rod(last, at, 0.012, 0.012, 5, BRASS.darkened(0.15), false)
				last = at
		k.blob(Vector3(0, -0.525, 0), Vector3(0.135, 0.045, 0.135), BRASS.darkened(0.1), 5, 12)
		k.blob(Vector3(0, -0.585, 0), Vector3(0.036, 0.045, 0.036), BRASS, 4, 7))


## A step ladder with round steps, on the +Z side. Its foot is the middle of the floor.
static func ladder() -> ArrayMesh:
	return _cached("ladder", func(k: MeshKit) -> void:
		var wood := Color("c08a58")
		for s: float in [-1.0, 1.0]:
			k.rod(Vector3(0.27 * s, 0.02, 0.44), Vector3(0.20 * s, 1.46, 0.06), 0.037, 0.032, 7, wood)
			k.rod(Vector3(0.26 * s, 0.02, -0.34), Vector3(0.20 * s, 1.44, -0.03), 0.030, 0.028, 7, wood.darkened(0.14))
			k.blob(Vector3(0.20 * s, 1.47, 0.02), Vector3.ONE * 0.05, BRASS, 4, 7)
		for i in 4:
			var t := (i + 1) / 4.7
			RoundLooks._board(k, Vector3(0, lerpf(0.02, 1.46, t), lerpf(0.44, 0.06, t)), Vector3(0.52 - 0.04 * i, 0.055, 0.16), 0.05, 0.02, wood.lightened(0.10))
		k.rod(Vector3(-0.24, 0.55, -0.23), Vector3(0.24, 0.55, -0.23), 0.02, 0.02, 6, wood.darkened(0.14)))


## Two tails that stick out of the bucket.
static func tails() -> ArrayMesh:
	return _cached("tails", func(k: MeshKit) -> void:
		for i in 2:
			var foot := Vector3(0.05 - 0.11 * i, 0.20, 0.03 - 0.05 * i)
			var top := foot + Vector3(0.03 - 0.07 * i, 0.16, 0.03 * i)
			var col: Color = [Color("5fa8c9"), Color("f2b632")][i]
			k.rod(foot, top, 0.045, 0.018, 8, col)
			for s: float in [-1.0, 1.0]:
				k.blob(top + Vector3(0.035 * s, 0.045, 0), Vector3(0.036, 0.055, 0.014), col.darkened(0.12), 5, 8))


## The boat that lies on the sand: as big as the first one, with a blanket and a bucket in it.
static func beach_boat() -> ArrayMesh:
	return _cached("beach", func(k: MeshKit) -> void:
		Scenery.boat(k, Color("ecb145"), Color("5f94a6"), 0.80)
		k.blob(Vector3(0.10, 0.70, 1.52), Vector3(0.52, 0.10, 0.24), Color("d9705f"), 5, 12)
		k.blob(Vector3(0.10, 0.77, 1.52), Vector3(0.44, 0.08, 0.20), CREAM, 5, 12)
		k.rod(Vector3(-0.35, 0.28, -0.42), Vector3(-0.35, 0.56, -0.42), 0.13, 0.17, 12, Color("8fa6b4"))
		k.blob(Vector3(-0.35, 0.55, -0.42), Vector3(0.15, 0.04, 0.15), Color("6fb3c4"), 4, 12))


## A stake in the sand with a rope to tie a boat to.
static func stake() -> ArrayMesh:
	return _cached("stake", func(k: MeshKit) -> void:
		k.rod(Vector3(0, -0.3, 0), Vector3(0.06, 0.52, 0), 0.075, 0.06, 8, POLE)
		k.blob(Vector3(0.06, 0.53, 0), Vector3(0.075, 0.05, 0.075), POLE.lightened(0.15), 4, 8)
		k.hoop(Vector3(0.04, 0.34, 0), 0.085, 0.022, Color("d9c492"), Basis.IDENTITY, 12, 6)
		k.hoop(Vector3(0.045, 0.385, 0), 0.080, 0.022, Color("cbb482"), Basis.IDENTITY, 12, 6))


## Where the market boat lies: a round board with a lemon on it, on its own little post, and two fat
## fenders on ropes down the side of the pier. The sea is at +X.
static func market_mark() -> ArrayMesh:
	return _cached("market", func(k: MeshKit) -> void:
		var z := MARK_Z
		k.rod(Vector3(0.10, -0.55, z), Vector3(0.10, 0.92, z), 0.052, 0.045, 8, POLE)
		k.blob(Vector3(0.10, 0.94, z), Vector3(0.07, 0.06, 0.07), BRASS, 4, 8)
		k.rod(Vector3(0.015, 0.66, z), Vector3(0.075, 0.66, z), 0.255, 0.255, 18, Color("5f94a6"))
		k.rod(Vector3(-0.005, 0.66, z), Vector3(0.03, 0.66, z), 0.215, 0.215, 18, CREAM)
		k.blob(Vector3(-0.012, 0.655, z), Vector3(0.022, 0.105, 0.135), Color("f4cf45"), 6, 12)
		k.blob(Vector3(-0.012, 0.675, z + 0.135), Vector3(0.018, 0.028, 0.034), Color("e0b732"), 4, 7)
		k.blob(Vector3(-0.014, 0.775, z - 0.055), Vector3(0.016, 0.030, 0.062), Color("6fae55"), 4, 7)
		for by: float in [-1.15, 0.85]:
			k.rod(Vector3(0.02, -0.03, by), Vector3(0.14, -0.62, by), 0.016, 0.016, 5, Color("d9c492"), false)
			k.blob(Vector3(0.16, -0.78, by), Vector3(0.15, 0.20, 0.15), Color("f0e2c0"), 7, 11)
			k.blob(Vector3(0.16, -0.78, by), Vector3(0.156, 0.07, 0.156), Color("e8705f"), 5, 11))


## Somebody out in the bay in a small boat, with a lamp on a stick. Seen from far away.
static func night_boat() -> ArrayMesh:
	return _cached("night boat", func(k: MeshKit) -> void:
		NeighbourLooks._boat(k)
		k.rod(Vector3(0, 0.3, -1.05), Vector3(0, 1.72, -1.05), 0.032, 0.026, 6, POLE)
		k.blob(Vector3(0, 1.74, -1.05), Vector3(0.14, 0.05, 0.14), BRASS, 4, 9)
		k.blob(Vector3(0, 1.58, -1.05), Vector3(0.13, 0.14, 0.13), MeshKit.glow(GLASS, 1.0), 6, 10)
		# A round back, a hat, and a line in the water.
		k.blob(Vector3(0, 0.72, 0.35), Vector3(0.30, 0.38, 0.27), Color("4f7f93"), 7, 12)
		k.blob(Vector3(0, 1.22, 0.33), Vector3(0.29, 0.27, 0.27), Color("b98a62"), 7, 12)
		k.blob(Vector3(0, 1.40, 0.35), Vector3(0.36, 0.06, 0.34), Color("e2bf6b"), 4, 12)
		k.blob(Vector3(0, 1.47, 0.35), Vector3(0.21, 0.13, 0.20), Color("e2bf6b"), 5, 11)
		k.rod(Vector3(0.24, 0.78, 0.12), Vector3(1.55, 1.75, -0.25), 0.026, 0.012, 6, Color("a9794f"))
		k.rod(Vector3(1.55, 1.75, -0.25), Vector3(1.85, -0.05, -0.32), 0.008, 0.008, 4, CREAM))


## A small round counter with a kettle, cups, and an umbrella over it. Its front is +Z.
static func stall() -> ArrayMesh:
	return _cached("stall", func(k: MeshKit) -> void:
		var oak := Color("c4966a")
		# The counter: half a barrel with a thick top.
		KitchenLooks.profile(k, Vector3.ZERO, [Vector2(0.001, 0.0), Vector2(0.56, 0.0), Vector2(0.64, 0.24), Vector2(0.66, 0.46), Vector2(0.60, 0.78), Vector2(0.001, 0.80)], oak, 0.72, 20)
		for y: float in [0.15, 0.64]:
			for i in 20:
				var a := TAU * i / 20.0
				var b := TAU * (i + 1) / 20.0
				var r := 0.625 if y < 0.4 else 0.645
				k.rod(Vector3(cos(a) * r, y, sin(a) * r * 0.72), Vector3(cos(b) * r, y, sin(b) * r * 0.72), 0.026, 0.026, 5, BRASS.darkened(0.2), false)
		KitchenLooks.profile(k, Vector3(0, 0.78, 0), [Vector2(0.001, 0.0), Vector2(0.76, 0.0), Vector2(0.80, 0.035), Vector2(0.76, 0.075), Vector2(0.001, 0.08)], CREAM.darkened(0.06), 0.74, 24)
		# The kettle on its little burner.
		k.rod(Vector3(-0.44, 0.86, 0.02), Vector3(-0.44, 0.92, 0.02), 0.13, 0.12, 12, POLE)
		k.blob(Vector3(-0.44, 1.06, 0.02), Vector3(0.20, 0.165, 0.20), Color("d9705f"), 8, 14)
		k.blob(Vector3(-0.44, 1.215, 0.02), Vector3(0.09, 0.03, 0.09), Color("c25e50"), 4, 10)
		k.blob(Vector3(-0.44, 1.255, 0.02), Vector3.ONE * 0.034, BRASS, 4, 7)
		k.rod(Vector3(-0.28, 1.04, 0.06), Vector3(-0.13, 1.17, 0.12), 0.042, 0.024, 7, Color("c25e50"))
		var last := Vector3(-0.58, 1.16, 0.02)
		for i in range(1, 7):
			var a := PI * i / 6.0
			var at := Vector3(-0.44 - cos(a) * 0.14, 1.16 + sin(a) * 0.17, 0.02)
			k.rod(last, at, 0.016, 0.016, 5, POLE, false)
			last = at
		# Cups that don't match, a lemon and a jar of honey.
		for i in 5:
			var at := Vector3(0.10 + 0.155 * (i % 3), 0.86, 0.16 - 0.20 * (i / 3) + 0.03 * (i % 2))
			KitchenLooks.profile(k, at, [Vector2(0.001, 0.0), Vector2(0.042, 0.0), Vector2(0.060, 0.045), Vector2(0.062, 0.095), Vector2(0.052, 0.094), Vector2(0.050, 0.075), Vector2(0.001, 0.075)], RIBBON[i], 1.0, 12)
			k.hoop(at + Vector3(0.068, 0.05, 0), 0.024, 0.009, RIBBON[i], Basis(Vector3.RIGHT, PI * 0.5), 9, 5)
		k.blob(Vector3(0.50, 0.905, -0.10), Vector3(0.062, 0.050, 0.050), Color("f4cf45"), 6, 10)
		k.blob(Vector3(0.02, 0.93, -0.16), Vector3(0.062, 0.078, 0.062), Color("e9a53a"), 6, 10)
		k.rod(Vector3(0.02, 0.995, -0.16), Vector3(0.02, 1.02, -0.16), 0.052, 0.050, 10, CREAM)
		# The umbrella: eight soft gores with round ends, on a pole at the side.
		k.rod(Vector3(0.86, 0.0, -0.42), Vector3(0.52, 2.46, -0.18), 0.042, 0.036, 8, POLE)
		var top := Vector3(0.50, 2.62, -0.16)
		var out := 1.42
		for i in 8:
			var col: Color = CREAM if i % 2 == 0 else Color("e8705f")
			var points: Array = []
			for j in 5:
				var a := TAU * (i + j / 4.0) / 8.0
				points.append(Vector3(cos(a), 0, sin(a)))
			for j in 4:
				var rows: Array = []
				for r in 7:
					var t := r / 6.0
					var drop := -0.62 * pow(t, 1.8)
					var fat := 1.0 + 0.035 * sin(PI * (j + 0.0) / 4.0) * t
					var fat2 := 1.0 + 0.035 * sin(PI * (j + 1.0) / 4.0) * t
					rows.append([top + points[j] * out * t * fat + Vector3.UP * drop, top + points[j + 1] * out * t * fat2 + Vector3.UP * drop])
				for r in 6:
					k.quad_out(rows[r][0], rows[r][1], rows[r + 1][1], rows[r + 1][0], col, top + Vector3.DOWN * 4.0)
					var low := Vector3.DOWN * 0.025
					k.quad_out(rows[r][0] + low, rows[r][1] + low, rows[r + 1][1] + low, rows[r + 1][0] + low, col.darkened(0.16), top + Vector3.UP * 6.0)
			var mid := TAU * (i + 0.5) / 8.0
			k.blob(top + Vector3(cos(mid) * out * 0.99, -0.645, sin(mid) * out * 0.99), Vector3(0.21 * absf(sin(mid)) + 0.05, 0.10, 0.21 * absf(cos(mid)) + 0.05), col, 4, 9)
		k.blob(top + Vector3.UP * 0.05, Vector3(0.075, 0.08, 0.075), BRASS, 5, 9))


## Where the stall's own lantern hangs, under the edge of the umbrella.
const STALL_LIGHT := Vector3(-0.62, 2.02, 0.42)


## A chubby gull with its wings folded, looking along -Z. Its feet are at the bottom.
static func gull() -> ArrayMesh:
	return _cached("gull", func(k: MeshKit) -> void:
		var white := Color("fbf8f2")
		var grey := Color("b4bec8")
		k.blob(Vector3(0, 0.185, 0.03), Vector3(0.125, 0.115, 0.185), white, 7, 12)
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(0.095 * s, 0.205, 0.07), Vector3(0.045, 0.080, 0.165), grey, 6, 10)
			k.rod(Vector3(0.05 * s, 0.09, 0.02), Vector3(0.05 * s, 0.01, 0.01), 0.013, 0.013, 5, Color("f0a14a"))
			k.blob(Vector3(0.05 * s, 0.01, -0.02), Vector3(0.032, 0.010, 0.045), Color("f0a14a"), 3, 6)
			k.blob(Vector3(0.062 * s, 0.375, -0.150), Vector3(0.015, 0.019, 0.013), Color("2a2233"), 4, 6)
		k.blob(Vector3(0, 0.195, 0.235), Vector3(0.055, 0.028, 0.085), Color("6f7a86"), 4, 8)
		k.blob(Vector3(0, 0.345, -0.085), Vector3(0.094, 0.098, 0.095), white, 7, 12)
		k.rod(Vector3(0, 0.335, -0.165), Vector3(0, 0.318, -0.250), 0.026, 0.008, 7, Color("f5a53c")))


## Bulbs on a wire from one place to the next, all of them in two meshes: the wires, and what glows
## (shaders/gift_lights.gdshader, which lights them at dusk). `rows` is a list of [from, to, sag].
static func strings(rows: Array) -> Array[ArrayMesh]:
	var wire := MeshKit.new()
	var glow := MeshKit.new()
	var n := 0
	for row: Array in rows:
		var a: Vector3 = row[0]
		var b: Vector3 = row[1]
		var steps := maxi(4, roundi(a.distance_to(b) / 0.46))
		var last := a
		for i in range(1, steps + 1):
			var t := float(i) / steps
			var p := a.lerp(b, t) - Vector3.UP * float(row[2]) * 4.0 * t * (1.0 - t)
			wire.rod(last, p, 0.012, 0.012, 4, Color("4f4a44"), false)
			last = p
			if i == steps:
				break
			var col: Color = GLASS if n % 2 == 0 else RIBBON[(n / 2) % RIBBON.size()]
			glow.blob(p - Vector3(0, 0.055, 0), Vector3(0.050, 0.064, 0.050), Color(col, fposmod(n * 0.37, 1.0)), 5, 8)
			n += 1
	return [wire.commit(), glow.commit()]
