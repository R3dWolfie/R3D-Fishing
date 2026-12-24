class_name IsleFish
## The five island fish, each shaped after its island. They use the eyes and the swimming
## of the fish book. What they do when startled (the Wickflash: at night) is made of loose
## parts that the fish shader moves, so nothing runs per fish in script.

## How each one swims, merged into its FishDB entry: side to side, and wings that beat.
const SWIM := [{"sway": 0.13}, {"sway": 0.07}, {}, {"sway": 0.08}, {"sway": 0.02, "flap": 0.5}]


static func shape(k: MeshKit, spec: Dictionary) -> void:
	k.parts = true
	var top: Color = spec.top
	var belly: Color = spec.belly
	var fin: Color = spec.fin
	match int(spec.isle):
		0: _seamfin(k, top, belly, fin)
		1: _brickback(k, top, belly, fin)
		2: _wickflash(k, top, belly, fin)
		3: _velvet_dace(k, top, belly, fin)
		_: _acorn_skate(k, top, belly, fin)
	k.part = 0.0
	k.away = Vector3.ZERO
	if k is FishKit:
		(k as FishKit).gloss(0)


# ------------------------------------------------------------------ the five

## Threadwind: long and slim, hemmed with a ribbon fin above and below and cross stitched
## down its side. Startled, the stitches spring loose.
static func _seamfin(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var r := FishMesh.smooth([[-0.5, 0.042, 0.038, -0.008], [-0.46, 0.085, 0.068, -0.002], [-0.36, 0.108, 0.08, 0.0],
		[-0.18, 0.114, 0.082, 0.0], [0.04, 0.1, 0.07, 0.0], [0.22, 0.066, 0.045, 0.0], [0.33, 0.038, 0.025, 0.0],
		[0.39, 0.024, 0.015, 0.0]], 3)
	FishMesh.skin(k, r, 14, func(_t: float, h: float) -> Color:
		var c := belly.lerp(top, smoothstep(-0.6, 0.3, h))
		return c.darkened(0.1) if h > 0.85 else c)
	var hem := fin.lightened(0.32)
	_ribbon(k, r, -0.27, 0.37, 1.0, func(z: float) -> float:
		return 0.075 * smoothstep(-0.29, -0.1, z) * (1.0 - 0.25 * smoothstep(0.15, 0.37, z)), fin, hem, belly)
	_ribbon(k, r, -0.08, 0.37, -1.0, func(z: float) -> float:
		return 0.055 * smoothstep(-0.1, 0.06, z), fin, hem, belly)
	_fan(k, Vector3(0, 0, 0.355), Vector3.BACK, Vector3.UP, 0.17, 1.2, fin, hem)
	_fins(k, r, -0.27, -0.3, Vector3(0.6, -0.25, 0.75), 0.085, 0.75, fin, hem, 1.0, 1.0, true)
	_eyes(k, r, -0.37, 0.42, 0.06, Color("f0c27a"))
	_cheeks(k, r, -0.33, -0.22, 0.02, fin.lightened(0.15))
	_smile(k, r, -0.016, 0.022, top.darkened(0.5))
	for i in 7:
		var z := -0.21 + i * 0.068
		var n := _out(r, z, 0.06)
		# Lifted clear of the little drift loose parts have at rest.
		var at := FishMesh.on_skin(r, z, 0.06, 0.016)
		var along := (FishMesh.on_skin(r, z + 0.01, 0.06) - FishMesh.on_skin(r, z - 0.01, 0.06)).normalized()
		for s: float in [-1.0, 1.0]:
			var m := Vector3(s, 1, 1)
			var own := MeshKit.new()
			_stitch(own, at * m, n * m, along * m, 0.036, belly)
			var twist := Basis((n * m).normalized(), 0.8 * s)
			var from := at * m
			var off := n * m * 0.1 + Vector3(0, 0.02 * (i % 2), 0)
			_loose(k, 0.1 + i * 0.11 + (0.04 if s > 0.0 else 0.0), own, func(p: Vector3) -> Vector3:
				return from + twist * (p - from) + off)


## Kettle Bank: deep and square as a little stove, brick tiles laid on its back, short
## stubby fins. Startled, the bricks lift like raised scales.
static func _brickback(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var sq := 0.6
	var r := FishMesh.smooth([[-0.47, 0.085, 0.07, 0.0], [-0.43, 0.165, 0.13, 0.0], [-0.33, 0.215, 0.155, 0.005],
		[-0.15, 0.23, 0.16, 0.01], [0.03, 0.215, 0.15, 0.01], [0.18, 0.15, 0.105, 0.005], [0.28, 0.08, 0.055, 0.0],
		[0.34, 0.045, 0.032, 0.0]], 2)
	_skin(k, r, 20, sq, sq, func(_t: float, h: float) -> Color:
		return belly.lerp(top, smoothstep(-0.7, 0.1, h)))
	var edge := fin.lightened(0.3)
	_fan(k, Vector3(0, 0, 0.32), Vector3.BACK, Vector3.UP, 0.13, 1.05, fin, edge)
	_fins(k, r, -0.22, -0.35, Vector3(0.75, -0.25, 0.6), 0.095, 0.85, fin, edge, sq, sq)
	_fins(k, r, -0.02, -1.2, Vector3(0.35, -0.75, 0.55), 0.07, 0.75, fin, edge, sq, sq)
	_eyes(k, r, -0.36, 0.28, 0.07, Color("ffc56b"), sq, sq)
	_cheeks(k, r, -0.3, -0.15, 0.026, fin.lightened(0.35), sq, sq)
	_smile(k, r, -0.03, 0.03, top.darkened(0.45), sq, sq)
	# Courses along the back, every other one half a brick on. A ripple runs down them.
	var courses := [0.0, -0.46, 0.46, -0.92, 0.92]
	for c in courses.size():
		var a: float = PI / 2 + courses[c]
		var stop: float = 0.19 - absf(courses[c]) * 0.06
		var z := -0.3 + (0.06 if c in [1, 2] else 0.0)
		var n := 0
		while z + 0.11 <= stop:
			var shade: Color = [fin, fin.lerp(belly, 0.22), fin.darkened(0.08)][(n + c) % 3]
			_brick(k, r, z + 0.055, a, sq, Vector2(0.053, 0.033), shade, 0.12 + 0.6 * clampf((z + 0.3) / 0.48, 0.0, 1.0) + c * 0.02)
			z += 0.122
			n += 1


## Wickwater: slender, with a candle flame for a fin and a lamp line down each side.
## At night the flame rises off its wick and burns brighter.
static func _wickflash(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var r := FishMesh.smooth([[-0.5, 0.03, 0.026, -0.008], [-0.45, 0.08, 0.06, -0.003], [-0.33, 0.118, 0.08, 0.0],
		[-0.12, 0.128, 0.085, 0.0], [0.1, 0.1, 0.064, 0.0], [0.27, 0.055, 0.035, 0.0], [0.37, 0.03, 0.018, 0.0]], 3)
	FishMesh.skin(k, r, 14, func(_t: float, h: float) -> Color:
		return belly.lerp(top, smoothstep(-0.5, 0.25, h)))
	FishMesh.vein(k, r, [[-0.3, 0.02], [-0.12, 0.08], [0.08, 0.04], [0.24, 0.08], [0.35, 0.02]], 0.02, MeshKit.glow(fin.lightened(0.36), 0.95))
	var edge := MeshKit.glow(fin.lightened(0.25), 0.5)
	_fan(k, Vector3(0, 0, 0.35), Vector3.BACK, Vector3.UP, 0.2, 1.05, fin, edge, 0.5)
	_fins(k, r, -0.26, -0.3, Vector3(0.55, -0.3, 0.78), 0.08, 0.7, fin, edge)
	_eyes(k, r, -0.37, 0.4, 0.06, Color("ffe27a"))
	_smile(k, r, -0.012, 0.018, top.darkened(0.5))
	# The wick stays put. The flame around it is loose.
	var base := FishMesh.on_skin(r, -0.06, PI / 2, -0.03)
	_flame(k, base, 0.17, 0.05, 0.8, 0.03, MeshKit.glow(belly, 1.0))
	var own := MeshKit.new()
	_flame(own, base, 0.27, 0.085, 0.34, 0.07, MeshKit.glow(fin, 0.4), MeshKit.glow(fin.lerp(belly, 0.55), 0.6))
	_loose(k, 0.5, own, func(p: Vector3) -> Vector3:
		return base + (p - base) * Vector3(1.15, 1.45, 1.1) + Vector3(0, 0.05, 0))


## Velvet Brim: soft and plump, a cape over its back and long soft fins laid back like a
## rabbit's ears. Startled, the cape flares.
static func _velvet_dace(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var r := FishMesh.smooth([[-0.47, 0.05, 0.045, -0.01], [-0.42, 0.13, 0.11, 0.0], [-0.3, 0.175, 0.135, 0.005],
		[-0.1, 0.185, 0.14, 0.01], [0.1, 0.155, 0.115, 0.005], [0.25, 0.08, 0.06, 0.0], [0.33, 0.04, 0.03, 0.0]], 3)
	FishMesh.skin(k, r, 14, func(_t: float, h: float) -> Color:
		return belly.lerp(top, smoothstep(-0.55, 0.2, h)))
	var soft := belly.lerp(fin, 0.3)
	_fan(k, Vector3(0, 0, 0.31), Vector3.BACK, Vector3.UP, 0.16, 1.15, fin, soft)
	_ears(k, r, top.lightened(0.12), fin.lightened(0.3))
	_eyes(k, r, -0.33, 0.3, 0.068, Color("d9a7f0"))
	_cheeks(k, r, -0.27, -0.18, 0.03, fin.lightened(0.12))
	_smile(k, r, -0.02, 0.022, top.darkened(0.4))
	_cape(k, r, fin, fin.darkened(0.14), soft, top.lightened(0.22))


## Bobbin Hill: a skate, flat and wide with wings that beat and a thin tail with finlets.
## Eyes on top, and an acorn cap worn like a beret. Startled, the cap tips up.
static func _acorn_skate(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var thin := 1.7
	var disc := FishMesh.smooth([[-0.5, 0.012, 0.035, 0.004], [-0.43, 0.022, 0.13, 0.006], [-0.31, 0.03, 0.27, 0.006],
		[-0.17, 0.034, 0.39, 0.004], [-0.07, 0.034, 0.44, 0.0], [0.03, 0.03, 0.36, 0.0], [0.11, 0.024, 0.19, 0.0],
		[0.16, 0.016, 0.06, 0.0]], 3)
	_skin(k, disc, 18, 1.0, thin, func(_t: float, h: float) -> Color:
		return belly if h < -0.1 else top.lerp(fin, 0.4 * (1.0 - smoothstep(0.1, 0.5, h))))
	var hump := FishMesh.smooth([[-0.44, 0.012, 0.04, 0.012], [-0.36, 0.04, 0.09, 0.016], [-0.22, 0.062, 0.12, 0.02],
		[-0.06, 0.066, 0.12, 0.018], [0.08, 0.045, 0.08, 0.012], [0.18, 0.02, 0.035, 0.006]], 2)
	FishMesh.skin(k, hump, 12, func(_t: float, h: float) -> Color:
		return belly if h < -0.2 else top.darkened(0.06 * smoothstep(0.6, 1.0, h)))
	var tail := FishMesh.smooth([[0.1, 0.024, 0.032, 0.004], [0.22, 0.017, 0.02, 0.008], [0.36, 0.012, 0.013, 0.012],
		[0.47, 0.007, 0.007, 0.014], [0.5, 0.003, 0.003, 0.014]], 2)
	FishMesh.skin(k, tail, 8, func(_t: float, h: float) -> Color: return belly if h < -0.3 else top)
	var edge := fin.lightened(0.3)
	for z: float in [0.33, 0.41]:
		var root := FishMesh.on_skin(tail, z, PI / 2, -0.004)
		_fan(k, root, Vector3(0, 0.6, 0.8), Vector3(0, 0.8, -0.6), 0.045, 0.9, fin, edge, 0.0, 5)
	_fan(k, Vector3(0, 0.014, 0.485), Vector3.BACK, Vector3.UP, 0.05, 1.2, fin, edge, 0.0, 6)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(0.085 * s, 0.0, 0.15), Vector3(0.065, 0.016, 0.07), top, 4, 9, 0.0, null, belly)
	# A round spot on each wing.
	for s: float in [-1.0, 1.0]:
		var at := _on(disc, -0.06, 0.98, 1.0, thin, 0.0)
		var n := _out(disc, -0.06, 0.98, 1.0, thin)
		var m := Vector3(s, 1, 1)
		k.rod((at - n * 0.004) * m, (at + n * 0.004) * m, 0.05, 0.048, 12, fin)
		k.rod((at - n * 0.002) * m, (at + n * 0.007) * m, 0.027, 0.025, 10, belly.lerp(fin, 0.3))
	var out := _out(hump, -0.26, 1.05)
	_eye_up(k, FishMesh.on_skin(hump, -0.26, 1.05, 0.0) + out * 0.006, out, 0.05, Color("f2c879"))
	# The cap is loose, and tips up from its back edge.
	var seat := FishMesh.on_skin(hump, -0.1, PI / 2, 0.0)
	var cap := MeshKit.new()
	_acorn_cap(cap, seat, fin)
	var pivot := seat + Vector3(0, 0, 0.09)
	_loose(k, 0.6, cap, func(p: Vector3) -> Vector3:
		return pivot + Basis(Vector3.RIGHT, 0.55) * (p - pivot) + Vector3(0, 0.03, 0))


# ------------------------------------------------------------------ bodies

## A ring point at angle `a`: an oval when both are 1, squarer below 1, thinner at the
## edges above 1.
static func _round(a: float, ex: float, ey: float) -> Vector2:
	var c := cos(a)
	var s := sin(a)
	if ex == 1.0 and ey == 1.0:
		return Vector2(c, s)
	return Vector2(signf(c) * pow(absf(c), ex), signf(s) * pow(absf(s), ey))


## FishMesh.skin for rings that aren't plain ovals.
static func _skin(k: MeshKit, rings: Array, sides: int, ex: float, ey: float, paint: Callable) -> void:
	if ex == 1.0 and ey == 1.0:
		FishMesh.skin(k, rings, sides, paint)
		return
	if k is FishKit:
		(k as FishKit).skin(rings, sides, paint, 22.0, Vector2(ex, ey))
		return
	var loops: Array = []
	for r: Array in rings:
		var loop: Array[Vector3] = []
		for s in sides:
			var q := _round(TAU * (s + 0.5) / sides - PI / 2, ex, ey)
			loop.append(Vector3(q.x * r[2], q.y * r[1] + r[3], r[0]))
		loops.append(loop)
	var first: float = rings[0][0]
	var last: float = rings[-1][0]
	for i in rings.size() - 1:
		var inside := Vector3(0, (rings[i][3] + rings[i + 1][3]) * 0.5, (rings[i][0] + rings[i + 1][0]) * 0.5)
		for s in sides:
			var n := (s + 1) % sides
			var c: Color = paint.call(((rings[i][0] + rings[i + 1][0]) * 0.5 - first) / (last - first), sin(TAU * (s + 1.0) / sides - PI / 2))
			k.quad_out(loops[i][s], loops[i][n], loops[i + 1][n], loops[i + 1][s], c, inside)
	for end: int in [0, rings.size() - 1]:
		var mid := Vector3(0, rings[end][3], rings[end][0])
		var other := Vector3(0, 0, (first + last) * 0.5)
		for s in sides:
			k.tri_out(mid, loops[end][s], loops[end][(s + 1) % sides], paint.call(float(end > 0), 0.2), other)


## Half width, half height and how high the middle is, at `z`.
static func _ring(r: Array, z: float) -> Vector3:
	var side := FishMesh.on_skin(r, z, 0.0, 0.0)
	return Vector3(side.x, FishMesh.on_skin(r, z, PI / 2, 0.0).y - side.y, side.y)


## FishMesh.on_skin for those rings too.
static func _on(r: Array, z: float, a: float, ex := 1.0, ey := 1.0, lift := 0.004) -> Vector3:
	if ex == 1.0 and ey == 1.0:
		return FishMesh.on_skin(r, z, a, lift)
	var size := _ring(r, z)
	var q := _round(a, ex, ey)
	return Vector3(q.x * (size.x + lift), q.y * (size.y + lift) + size.z, z)


## Which way is out of the skin there.
static func _out(r: Array, z: float, a: float, ex := 1.0, ey := 1.0) -> Vector3:
	var around := _on(r, z, a + 0.02, ex, ey, 0.0) - _on(r, z, a - 0.02, ex, ey, 0.0)
	var along := _on(r, z + 0.01, a, ex, ey, 0.0) - _on(r, z - 0.01, a, ex, ey, 0.0)
	var n := around.cross(along).normalized()
	return n if n.dot(_on(r, z, a, ex, ey, 0.0) - Vector3(0, _ring(r, z).z, z)) >= 0.0 else -n


## Where the face is at this height and this far to the side, seen from in front.
static func _front(r: Array, x: float, y: float, ex := 1.0, ey := 1.0) -> Vector3:
	var z: float = r[0][0]
	while z < r[-1][0]:
		var size := _ring(r, z)
		if pow(absf(x) / size.x, 2.0 / ex) + pow(absf(y - size.z) / size.y, 2.0 / ey) <= 1.0:
			break
		z += 0.002
	return Vector3(x, y, z)


## Moves what was made in `own` into the fish as one loose part, numbered `part`. `open`
## says where each point goes when the fish acts.
static func _loose(k: MeshKit, part: float, own: MeshKit, open: Callable) -> void:
	k.part = part
	k.away = Vector3.ZERO
	for i in range(0, own.verts.size(), 3):
		var a := own.verts[i]
		var b := own.verts[i + 1]
		var c := own.verts[i + 2]
		var a2: Vector3 = open.call(a)
		var b2: Vector3 = open.call(b)
		var c2: Vector3 = open.call(c)
		k.tri_to(a, b, c, a2, b2, c2, own.cols[i])
	k.part = 0.0


# ------------------------------------------------------------------ faces and fins

## Big round eyes seated on the skin, bulging out of it a little.
static func _eyes(k: MeshKit, r: Array, z: float, a: float, size: float, iris: Color, ex := 1.0, ey := 1.0) -> void:
	var out := _out(r, z, a, ex, ey)
	FishMesh.eye(k, _on(r, z, a, ex, ey, 0.0) + out * size * 0.12, out, size, iris)


## FishMesh.eye for eyes that look up out of the head, with the glint lying on the eye.
static func _eye_up(k: MeshKit, at: Vector3, out: Vector3, r: float, iris: Color) -> void:
	if k is FishKit:
		(k as FishKit).eyes(at, out, r * 1.1, iris)
		return
	for s: float in [-1.0, 1.0]:
		var p := Vector3(at.x * s, at.y, at.z)
		var o := Vector3(out.x * s, out.y, out.z).normalized()
		var ahead := (Vector3.FORWARD - o * o.dot(Vector3.FORWARD)).normalized()
		k.rod(p - o * r * 0.7, p + o * r * 0.2, r * 1.02, r * 0.98, 10, Color("f6f1e4"))
		k.rod(p + o * r * 0.2, p + o * r * 0.36, r * 0.84, r * 0.72, 10, MeshKit.glow(iris, 0.35))
		k.rod(p + o * r * 0.36, p + o * r * 0.39, r * 0.52, r * 0.5, 8, MeshKit.glow(iris.lightened(0.3), 0.35))
		k.rod(p + o * r * 0.39, p + o * r * 0.46, r * 0.4, r * 0.34, 8, FishMesh.DARK)
		k.box(p + o * r * 0.47 + ahead * r * 0.22, Vector3.ONE * r * 0.2, MeshKit.glow(Color.WHITE, 0.5), Basis.looking_at(o))


## Rosy round cheeks lying on the skin.
static func _cheeks(k: MeshKit, r: Array, z: float, a: float, size: float, col: Color, ex := 1.0, ey := 1.0) -> void:
	var n := _out(r, z, a, ex, ey)
	var p := _on(r, z, a, ex, ey, 0.0)
	for s: float in [-1.0, 1.0]:
		var m := Vector3(s, 1, 1)
		k.rod((p - n * 0.004) * m, (p + n * 0.003) * m, size, size * 0.9, 9, col)


## A small smile on the front of the face, `wide` either side of the middle.
static func _smile(k: MeshKit, r: Array, y: float, wide: float, col: Color, ex := 1.0, ey := 1.0) -> void:
	var points: Array[Vector3] = []
	for i in 7:
		var t := lerpf(-1.0, 1.0, i / 6.0)
		points.append(_front(r, t * wide, y - wide * 0.3 * (1.0 - t * t), ex, ey) + Vector3(0, 0, -0.003))
	for i in 6:
		k.rod(points[i], points[i + 1], 0.0055, 0.0055, 5, col)


## A round fin fanned out from `root`: `back` points to the middle of its edge, `across`
## along it. `notch` bites into the middle, for a tail with two lobes.
static func _fan(k: MeshKit, root: Vector3, back: Vector3, across: Vector3, radius: float, spread: float,
		col: Color, edge: Color, notch := 0.0, steps := 9) -> void:
	if k is FishKit:
		(k as FishKit).fan(root, back, across, radius * 1.25, spread, col, edge, notch, steps, radius * 0.16, 0.0, absf(back.x) > 0.3)
		return
	var b := back.normalized()
	var c := across.normalized()
	var rim: Array[Vector3] = []
	for i in steps + 1:
		var t := lerpf(-spread, spread, float(i) / steps)
		var reach := radius * (1.0 - notch * exp(-t * t * 10.0)) * (1.0 - 0.06 * (i % 2))
		rim.append((b * cos(t) + c * sin(t)) * reach)
	for i in steps:
		var p := rim[i]
		var q := rim[i + 1]
		k.fin(root, root + p * 0.78, root + q * 0.78, col.darkened(0.06 * (i % 2)))
		k.fin(root + p * 0.78, root + p, root + q, edge)
		k.fin(root + p * 0.78, root + q, root + q * 0.78, edge)


## A pair of small round fins from the skin at (z, a), out along `dir` on the right.
## Upright fans by default, `flat` ones lie level and show from above.
static func _fins(k: MeshKit, r: Array, z: float, a: float, dir: Vector3, radius: float, spread: float,
		col: Color, edge: Color, ex := 1.0, ey := 1.0, flat := false) -> void:
	var root := _on(r, z, a, ex, ey, -0.012)
	var back := dir.normalized()
	var across := back.cross(Vector3.UP).normalized() if flat else (Vector3.UP - back * back.y).normalized()
	for s: float in [-1.0, 1.0]:
		var m := Vector3(s, 1, 1)
		_fan(k, root * m, back * m, across * m, radius, spread, col, edge)


## A low fin along the back (`up` 1) or the belly (-1), wavy at the edge, hemmed in a
## lighter colour with a running stitch along it.
static func _ribbon(k: MeshKit, r: Array, from: float, to: float, up: float, tall: Callable, col: Color, hem: Color, thread: Color) -> void:
	var steps := 18
	var d := Vector3(0, up, 0)
	for i in steps:
		var z0 := lerpf(from, to, float(i) / steps)
		var z1 := lerpf(from, to, float(i + 1) / steps)
		var h0: float = tall.call(z0) * (1.0 + 0.1 * sin(i * 1.6))
		var h1: float = tall.call(z1) * (1.0 + 0.1 * sin((i + 1) * 1.6))
		var b0 := FishMesh.on_skin(r, z0, PI / 2 * up, -0.006)
		var b1 := FishMesh.on_skin(r, z1, PI / 2 * up, -0.006)
		for band: Array in [[0.0, 0.76, col if i % 2 else col.darkened(0.05)], [0.76, 1.0, hem]]:
			k.fin(b0 + d * h0 * band[0], b1 + d * h1 * band[0], b1 + d * h1 * band[1], band[2])
			k.fin(b0 + d * h0 * band[0], b1 + d * h1 * band[1], b0 + d * h0 * band[1], band[2])
		if i % 2 == 0 and h0 > 0.02:
			k.box((b0 + b1) * 0.5 + d * (h0 + h1) * 0.22, Vector3(0.012, 0.007, (z1 - z0) * 0.75), thread)


## A little cross stitch lying on the skin.
static func _stitch(k: MeshKit, at: Vector3, n: Vector3, along: Vector3, size: float, col: Color) -> void:
	var across := n.cross(along).normalized()
	for d: Vector3 in [along + across, along - across]:
		var arm := d.normalized() * size * 0.5
		k.rod(at - arm, at + arm, 0.0055, 0.0055, 5, col)


## One raised brick, rounded like a pillow, that tips up from its front edge.
static func _brick(k: MeshKit, r: Array, z: float, a: float, sq: float, half: Vector2, col: Color, part: float) -> void:
	var p := _on(r, z, a, sq, sq, 0.0)
	var n := _out(r, z, a, sq, sq)
	var u := (_on(r, z + 0.01, a, sq, sq, 0.0) - _on(r, z - 0.01, a, sq, sq, 0.0)).normalized()
	var v := n.cross(u).normalized()
	u = v.cross(n).normalized()
	var outline: Array[Vector2] = []
	for j in 12:
		var t := TAU * (j + 0.5) / 12
		outline.append(Vector2(signf(cos(t)) * pow(absf(cos(t)), 0.4) * half.x, signf(sin(t)) * pow(absf(sin(t)), 0.4) * half.y))
	var own := MeshKit.new()
	var steps := [[1.0, -0.016], [1.0, 0.004], [0.86, 0.014], [0.55, 0.021], [0.0, 0.024]]
	for i in steps.size() - 1:
		var shade := col.darkened(0.1) if i == 0 else col
		for j in 12:
			var corners: Array[Vector3] = []
			for step: Array in [steps[i], steps[i + 1]]:
				for q: Vector2 in [outline[j], outline[(j + 1) % 12]]:
					corners.append(p + (u * q.x + v * q.y) * step[0] + n * step[1])
			own.quad_out(corners[0], corners[1], corners[3], corners[2], shade, p - n * 0.05)
	var pivot := p - u * half.x
	var tip := Basis(v, -0.38)
	_loose(k, part, own, func(q: Vector3) -> Vector3:
		return pivot + tip * (q - pivot) + n * 0.015)


## A candle flame standing on `base`: round below, a point leaning back on top.
static func _flame(k: MeshKit, base: Vector3, tall: float, deep: float, thick: float, lean: float, col: Color, tip := Color(0, 0, 0, 0)) -> void:
	var rows := 8
	var around := 8
	var loops: Array = []
	var mids: Array[Vector3] = []
	for i in rows + 1:
		var t := float(i) / rows
		var d := deep * pow(sin(PI * clampf(t * 0.9 + 0.1, 0.0, 1.0)), 0.6) * (1.0 - 0.55 * t)
		var mid := base + Vector3(0, tall * t, lean * t * t - lean * 0.4 * sin(PI * t))
		var loop: Array[Vector3] = []
		for j in around:
			var a := TAU * j / around
			loop.append(mid + Vector3(cos(a) * d * thick, 0, sin(a) * d))
		loops.append(loop)
		mids.append(mid)
	for i in rows:
		for j in around:
			var n := (j + 1) % around
			var c := tip if tip.a > 0.0 and i >= rows * 0.55 else col
			k.quad_out(loops[i][j], loops[i][n], loops[i + 1][n], loops[i + 1][j], c, (mids[i] + mids[i + 1]) * 0.5)
	for j in around:
		k.tri_out(base, loops[0][j], loops[0][(j + 1) % around], col, base + Vector3.UP * tall * 0.3)


## A cape over the back and down both sides, folded a little, with a light hem and a bow
## at the collar. Startled, it flares out.
static func _cape(k: MeshKit, r: Array, outside: Color, inside: Color, trim: Color, ribbon: Color) -> void:
	var own := MeshKit.new()
	var rows := 12
	var cols := 7
	for s: float in [-1.0, 1.0]:
		var grid: Array = []
		for i in rows + 1:
			var f := float(i) / rows
			var z := lerpf(-0.25, 0.2, f)
			# Narrow at the neck, long down the sides, rounded off at the back.
			var hem := lerpf(0.62, -0.16, smoothstep(0.0, 0.7, f)) + 0.38 * smoothstep(0.72, 1.0, f) - 0.035 * absf(sin(f * PI * 4.0))
			var row: Array[Vector3] = []
			for j in cols + 1:
				var g := float(j) / cols
				var lift := 0.016 + 0.02 * g + 0.006 * sin(z * 45.0) * g
				row.append(FishMesh.on_skin(r, z, lerpf(PI / 2, hem, g), lift) * Vector3(s, 1, 1))
			grid.append(row)
		for i in rows:
			for j in cols:
				var p: Array[Vector3] = [grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]]
				var axis := Vector3(0, 0, (p[0].z + p[2].z) * 0.5)
				var mid := (p[0] + p[1] + p[2] + p[3]) * 0.25
				own.quad_out(p[0], p[1], p[2], p[3], trim if j == cols - 1 or i == 0 else outside, axis)
				own.quad_out(p[0], p[1], p[2], p[3], inside, mid * 2.0 - axis)
	var bow := FishMesh.on_skin(r, -0.24, PI / 2, 0.036)
	for s: float in [-1.0, 1.0]:
		own.blob(bow + Vector3(0.04 * s, 0.008, 0.004), Vector3(0.036, 0.026, 0.014), ribbon, 4, 9)
	own.blob(bow, Vector3(0.019, 0.019, 0.018), ribbon.darkened(0.12), 4, 8)
	_loose(k, 0.4, own, func(p: Vector3) -> Vector3:
		var back := FishMesh.on_skin(r, p.z, PI / 2, 0.0).y
		var f := clampf((back - p.y) / 0.22, 0.0, 1.0)
		return p + Vector3(signf(p.x) * 0.2 * pow(f, 1.2), 0.075 * f + 0.012, 0.03 * f))


## Long soft fins laid back along the sides like a rabbit's ears, pale inside.
static func _ears(k: MeshKit, r: Array, col: Color, inner: Color) -> void:
	var root := FishMesh.on_skin(r, -0.2, 0.0, -0.02)
	var along := Vector3(0.3, 0.34, 0.89).normalized()
	var wide := (Vector3.UP - along * along.y).normalized()
	var flat := along.cross(wide).normalized()
	if flat.x < 0.0:
		flat = -flat
	# Turned so the pale inside faces up and out.
	var turn := Basis(along, -0.7)
	wide = turn * wide
	flat = turn * flat
	var steps := 9
	for s: float in [-1.0, 1.0]:
		var m := Vector3(s, 1, 1)
		var middle: Array[Vector3] = []
		var half: Array[float] = []
		for i in steps + 1:
			var t := float(i) / steps
			middle.append((root + along * 0.4 * t + wide * 0.03 * sin(PI * t) + flat * 0.05 * t * t) * m)
			half.append(0.068 * sqrt(maxf(0.0, 1.0 - pow(2.0 * t - 1.0, 2.0))))
		var w := wide * m
		var out := flat * m
		for i in steps:
			for side: float in [-1.0, 1.0]:
				k.fin(middle[i], middle[i + 1], middle[i + 1] + w * half[i + 1] * side, col)
				k.fin(middle[i], middle[i + 1] + w * half[i + 1] * side, middle[i] + w * half[i] * side, col)
				if i > 0 and i < steps - 1:
					var a := middle[i] + out * 0.004
					var b := middle[i + 1] + out * 0.004
					k.quad_out(a, b, b + w * half[i + 1] * 0.55 * side, a + w * half[i] * 0.55 * side, inner, a - out)


## A domed acorn cap: little round scales in a crosshatch, a rolled rim and a tiny stalk.
static func _acorn_cap(k: MeshKit, seat: Vector3, fin: Color) -> void:
	var brown := fin.darkened(0.4)
	var scale := fin.darkened(0.2)
	var c := seat + Vector3(0, -0.004, 0)
	var radii := Vector3(0.1, 0.068, 0.095)
	k.blob(c, radii, brown, 6, 14, 0.0, null, brown.darkened(0.4))
	for i in 16:
		var a0 := TAU * i / 16.0
		var a1 := TAU * (i + 1) / 16.0
		k.rod(c + Vector3(cos(a0) * radii.x, 0.002, sin(a0) * radii.z), c + Vector3(cos(a1) * radii.x, 0.002, sin(a1) * radii.z), 0.014, 0.014, 6, fin)
	# Rows half a scale apart, so they cross like a woven basket.
	var rows := [[0.5, 6], [0.86, 10], [1.2, 13]]
	for row in rows.size():
		var tilt: float = rows[row][0]
		var count: int = rows[row][1]
		for j in count:
			var lon := TAU * (j + 0.5 * (row % 2)) / count
			var d := Vector3(sin(tilt) * cos(lon), cos(tilt), sin(tilt) * sin(lon))
			var n := (d / radii).normalized()
			var p := c + d * radii
			k.rod(p - n * 0.004, p + n * 0.007, 0.016 - row * 0.001, 0.011, 7, scale.lightened(0.05 * (j % 2)))
	k.rod(c + Vector3(0, radii.y - 0.006, 0), c + Vector3(0.008, radii.y + 0.04, 0.014), 0.011, 0.007, 6, fin.darkened(0.55))
