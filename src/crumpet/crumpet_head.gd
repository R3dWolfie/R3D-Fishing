class_name CrumpetHead
extends RefCounted
## Crumpet's head and neck: a very old turtle's. The head is one long round shape, higher at the
## back, that ends in a small soft beak. It's cut along the mouth, and what's under the cut goes
## down with the jaw. The neck is thick and full of folds, comes from under the shell's front
## edge and can stretch. All of it follows from the rows of numbers below, also for whoever
## walks up there (CrumpetWalk), so feet and picture agree.

const AT := Vector3(0, 1.30, -11.55)          # the middle of the head, level with its mouth
const JOINT := Vector3(0, 1.36, -10.60)       # where the head sits on the neck and turns
const BASE := Vector3(0, -0.78, -7.30)        # and the neck on the body, under the shell
const HINGE := Vector3(0, 0.12, 0.10)         # of the jaw. From here on in the head's own space

## From the back to the tip of the beak: how far along, half as wide, top, widest place, bottom.
const ROWS := [
	[1.74, 0.0, 0.60, 0.60, 0.60], [1.58, 0.56, 1.07, 0.54, 0.02], [1.16, 1.00, 1.43, 0.46, -0.44], [0.60, 1.27, 1.64, 0.40, -0.68],
	[0.00, 1.36, 1.67, 0.35, -0.77], [-0.55, 1.29, 1.56, 0.31, -0.77], [-1.05, 1.08, 1.31, 0.24, -0.71], [-1.48, 0.82, 0.97, 0.14, -0.63],
	[-1.80, 0.55, 0.64, 0.02, -0.56], [-2.03, 0.31, 0.32, -0.12, -0.55], [-2.15, 0.0, -0.16, -0.16, -0.16],
]
## The mouth: how far along, how high. It's short, comes down in the middle to the beak, and its
## corners go up behind.
const MOUTH := [[-0.22, 0.37], [-0.36, 0.23], [-0.68, 0.07], [-1.20, -0.04], [-1.62, -0.10], [-1.87, -0.22], [-2.05, -0.52]]
const CORNER := -0.22
const TIP := -2.05

const EYE_AT := Vector2(-0.98, 0.80)          # how far along and how high
const EYE_R := 0.32
const EYE_OUT := 0.74                         # it looks to the side and a little ahead

const NECK := [[Vector3(0, -0.36, -6.10), 0.60], [Vector3(0, -0.50, -7.15), 0.80], [Vector3(0, -0.28, -8.05), 0.87], [Vector3(0, 0.18, -8.85), 0.88],
	[Vector3(0, 0.77, -9.50), 0.88], [Vector3(0, 1.24, -10.20), 0.84], [Vector3(0, 1.42, -10.95), 0.64]]
const FOLDS := 10.0

const DUSK := Color("68877f")                 # between the scales
const SCALES := [Color("93ab98"), Color("a3b08a"), Color("86a49b"), Color("aab792"), Color("97a67f")]
const HORN := Color("cdbd90")                 # its beak
const GREY := [Color("b4bba9"), Color("c6cabb"), Color("a2ab96")]
const LINE := Color("4d5a52")
## Where the scales sit: along and round, both sides alike. The ones on the crown are the big ones.
const PATTERN := [
	[1.25, 0.0], [0.55, 0.36], [-0.12, 0.0], [-0.62, 0.40], [-1.06, 0.0], [-1.34, 0.44], [1.05, 0.72], [0.12, 0.80], [0.62, 1.16], [-0.30, 1.22],
	[1.20, 1.48], [0.22, 1.62], [0.70, 1.92], [-0.20, 2.02], [-1.28, 1.00], [-0.62, 1.60], [-1.12, 1.52], [-1.58, 0.78], [0.30, 2.40],
]

static var _seeds := PackedVector3Array()


# ------------------------------------------------------------------ the shape as sums

## Half as wide, top, widest place and bottom of the head, `z` along it.
static func ring(z: float) -> Vector4:
	var n := ROWS.size()
	var i := 0
	while i < n - 2 and z < float(ROWS[i + 1][0]):
		i += 1
	var a: Array = ROWS[i]
	var b: Array = ROWS[i + 1]
	var before: Array = ROWS[maxi(i - 1, 0)]
	var after: Array = ROWS[mini(i + 2, n - 1)]
	var long: float = a[0] - b[0]
	var t := clampf((float(a[0]) - z) / long, 0.0, 1.0)
	var out := Vector4()
	for k in 4:
		out[k] = cubic_interpolate_in_time(a[k + 1], b[k + 1], before[k + 1], after[k + 1], t, long, minf(float(a[0]) - float(before[0]), -0.0001), maxf(float(a[0]) - float(after[0]), long + 0.0001))
	return out


static func _spot(r: Vector4, z: float, a: float) -> Vector3:
	var c := cos(a)
	return Vector3(maxf(r.x, 0.0) * sin(a), r.z + ((r.y - r.z) if c >= 0.0 else (r.z - r.w)) * c, z)


## A spot on it: `a` is 0 on top, half a turn under the chin, and below zero on the left.
static func on(z: float, a: float, lip := 0.0) -> Vector3:
	var p := _spot(ring(z), z, a)
	return p if lip == 0.0 else p + out_of(z, a) * lip


static func out_of(z: float, a: float) -> Vector3:
	var fore := clampf(z - 0.02, -2.149, 1.739)
	var back := clampf(z + 0.02, -2.149, 1.739)
	return _way_out(ring(z), ring(fore), ring(back), z, fore, back, a)


static func _way_out(r: Vector4, f: Vector4, b: Vector4, z: float, fore: float, back: float, a: float) -> Vector3:
	var n := (_spot(f, fore, a) - _spot(b, back, a)).cross(_spot(r, z, a + 0.02) - _spot(r, z, a - 0.02))
	if n.length_squared() < 1e-12:
		return Vector3.FORWARD if z < 0.0 else Vector3.BACK
	n = n.normalized()
	return n if n.dot(_spot(r, z, a) - Vector3(0, r.z, lerpf(z, -0.2, 0.3))) > 0.0 else -n


## How far round the mouth runs there. Half a turn where it's all one: behind the corner and at the tip.
static func cut(z: float) -> float:
	if z > CORNER + 0.0005 or z < TIP - 0.0005:       # packed numbers are a hair off
		return PI
	var i := 0
	while i < MOUTH.size() - 2 and z < float(MOUTH[i + 1][0]):
		i += 1
	var t := (float(MOUTH[i][0]) - z) / (float(MOUTH[i][0]) - float(MOUTH[i + 1][0]))
	var y := lerpf(MOUTH[i][1], MOUTH[i + 1][1], t)
	var r := ring(z)
	return acos(clampf((y - r.z) / (r.y - r.z if y > r.z else r.z - r.w), -1.0, 1.0))


## The angle round it of a height, on the right.
static func round_at(z: float, y: float) -> float:
	var r := ring(z)
	return acos(clampf((y - r.z) / (r.y - r.z if y > r.z else r.z - r.w), -1.0, 1.0))


## How high somebody stands on the head or the neck, in Crumpet's space. Far below when beside it.
static func top(x: float, z: float) -> float:
	var y := -9.0
	var along := z - AT.z
	if along < 1.73 and along > -2.14:
		var r := ring(along)
		if absf(x) < r.x:
			y = AT.y + r.z + (r.y - r.z) * sqrt(1.0 - (x / r.x) ** 2)
	for i in NECK.size() - 1:
		var a: Vector3 = NECK[i][0]
		var b: Vector3 = NECK[i + 1][0]
		if z <= a.z and z > b.z:
			var t := (a.z - z) / (a.z - b.z)
			var wide := lerpf(NECK[i][1], NECK[i + 1][1], t)
			if absf(x) < wide:
				# The neck climbs, so straight up it's a little more than its half width.
				y = maxf(y, lerpf(a.y, b.y, t) + sqrt(wide * wide - x * x) * 1.13)
	return y


# ------------------------------------------------------------------ skin

static func _scale_at(p: Vector3) -> Vector2:
	if _seeds.is_empty():
		for spot: Array in PATTERN:
			_seeds.append(on(spot[0], spot[1]))
			if float(spot[1]) > 0.01:
				_seeds.append(on(spot[0], -float(spot[1])))
	var first := INF
	var second := INF
	var which := 0
	for i in _seeds.size():
		var d := _seeds[i].distance_to(p)
		if d < first:
			second = first
			first = d
			which = i
		elif d < second:
			second = d
	return Vector2(second - first, which)


static func _skin_at(p: Vector3, z: float, a: float) -> Color:
	var under := smoothstep(1.95, 2.45, absf(a))
	var s := _scale_at(p)
	var n := int(s.y)
	# Olive on the crown, bluer down the sides, and an old light spot in the middle of each scale.
	var c: Color = SCALES[(n * 3 + 1) % SCALES.size()]
	c = c.lerp(Color("9aa676"), 0.45 * (1.0 - smoothstep(0.2, 1.0, absf(a)))).lerp(Color("7f9f9a"), 0.30 * smoothstep(0.9, 1.6, absf(a)))
	c = c.lightened(0.10 * smoothstep(0.25, 0.75, s.x))
	c = c.lerp(DUSK, exp(-s.x * s.x * 85.0) * 0.80)
	c = c.lerp(CrumpetModel.PALE.lerp(SCALES[0], 0.22), under)
	# Only the very end of it is beak.
	return c.lerp(HORN, smoothstep(0.80, 0.34, p.distance_to(Vector3(0, -0.30, -2.12))) * 0.95)


## Rows along the head, each from one angle to another and maybe a little deeper, as one smooth
## surface.
static func _sheet(s: Soft, rows: Array, wide: int, paint: Callable, from: Vector3) -> void:
	var points: Array = []
	var norms: Array = []
	var cols: Array = []
	for row: Array in rows:
		var line := PackedVector3Array()
		var ways := PackedVector3Array()
		var tones := PackedColorArray()
		var z: float = row[0]
		var under: float = row[3] if row.size() > 3 else 0.0
		var fore := clampf(z - 0.02, -2.149, 1.739)
		var back := clampf(z + 0.02, -2.149, 1.739)
		var r := ring(z)
		var f := ring(fore)
		var b := ring(back)
		for j in wide + 1:
			var a := lerpf(row[1], row[2], float(j) / wide)
			var p := _spot(r, z, a)
			var n := _way_out(r, f, b, z, fore, back, a)
			line.append(p - n * under - from)
			ways.append(n)
			tones.append(paint.call(p, z, wrapf(a, -PI, PI)))
		points.append(line)
		norms.append(ways)
		cols.append(tones)
	_weave(s, points, norms, cols)


static func _weave(s: Soft, points: Array, norms: Array, cols: Array) -> void:
	for i in points.size() - 1:
		for j in points[i].size() - 1:
			# Split along the pair of corners that look most alike, or lines across get teeth.
			var one := absf(cols[i][j].g - cols[i + 1][j + 1].g)
			var two := absf(cols[i][j + 1].g - cols[i + 1][j].g)
			for t: Array in ([[i, j, i, j + 1, i + 1, j + 1], [i, j, i + 1, j + 1, i + 1, j]] if one <= two else [[i, j, i, j + 1, i + 1, j], [i, j + 1, i + 1, j + 1, i + 1, j]]):
				var a: Vector3 = points[t[0]][t[1]]
				var b: Vector3 = points[t[2]][t[3]]
				var c: Vector3 = points[t[4]][t[5]]
				var face := (c - a).cross(b - a)
				if face.length_squared() < 1e-13:
					continue
				var order := [0, 2, 4]
				if face.dot(norms[t[0]][t[1]] + norms[t[2]][t[3]] + norms[t[4]][t[5]]) < 0.0:
					order = [0, 4, 2]
				for k: int in order:
					s.verts.append(points[t[k]][t[k + 1]])
					s.norms.append(norms[t[k]][t[k + 1]])
					s.cols.append(cols[t[k]][t[k + 1]])


static func _steps(from: float, to: float, n: int, soft := true) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n + 1:
		var u := float(i) / n
		out.append(lerpf(from, to, 0.5 - 0.5 * cos(PI * u) if soft else u))
	return out


## The pink inside, from the edge all round to a place in the middle. `up` bulges it.
static func _inside(s: Soft, edge: PackedVector3Array, middle: Vector3, up: float, look: Vector3, from: Vector3) -> void:
	var points: Array = []
	var norms: Array = []
	var cols: Array = []
	for i in 8:
		var k := 1.0 - i / 7.0
		var line := PackedVector3Array()
		var ways := PackedVector3Array()
		var tones := PackedColorArray()
		for p in edge:
			line.append(middle.lerp(p, k) + Vector3.UP * up * sin(k * PI) - from)
			ways.append((look + (middle - p) * 0.35 * k).normalized())
			tones.append(Color("d08a86").lerp(Color("93505a"), minf(1.0, (1.0 - k) * 1.7)))
		points.append(line)
		norms.append(ways)
		cols.append(tones)
	_weave(s, points, norms, cols)


## A bent tube with pointed ends, for lines, folds and whiskers. Much lighter than Soft.chain.
static func _tube(s: Soft, points: Array, radii: Array, paint: Callable, sides := 6) -> void:
	var rows: Array = []
	var norms: Array = []
	var cols: Array = []
	var last := points.size() - 1
	var side := Vector3.ZERO
	for i in last + 1:
		var along: Vector3 = (points[mini(i + 1, last)] - points[maxi(i - 1, 0)]).normalized()
		side = side - along * side.dot(along)
		if side.length_squared() < 0.01:
			side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT)
		side = side.normalized()
		var up := along.cross(side)
		for end: float in ([-1.0, 0.0] if i == 0 else ([0.0, 1.0] if i == last else [0.0])):
			var line := PackedVector3Array()
			var ways := PackedVector3Array()
			var tones := PackedColorArray()
			for j in sides + 1:
				var way := side * cos(TAU * j / sides) + up * sin(TAU * j / sides)
				line.append(points[i] + (way * radii[i] if end == 0.0 else along * end * radii[i]))
				ways.append(way if end == 0.0 else along * end)
				tones.append(paint.call(i))
			rows.append(line)
			norms.append(ways)
			cols.append(tones)
	_weave(s, rows, norms, cols)


## Part of a ring, thinner towards its ends: the folds round the eyes.
static func _fold(s: Soft, at: Transform3D, r: Vector2, from: float, to: float, thick: float, c: Color, steps := 11) -> void:
	var points: Array = []
	var radii: Array = []
	for i in steps + 1:
		var u := float(i) / steps
		var a := lerpf(from, to, u)
		points.append(at * Vector3(cos(a) * r.x, sin(a) * r.y, 0))
		radii.append(thick * (0.35 + 0.65 * sqrt(sin(PI * clampf(u, 0.03, 0.97)))))
	_tube(s, points, radii, func(_i: int) -> Color: return c, 7)


static func _wrinkle(s: Soft, path: Array, thick: float, c: Color, from: Vector3) -> void:
	var points: Array = []
	var radii: Array = []
	for i in path.size():
		points.append(on(path[i].x, path[i].y, -thick * 0.35) - from)
		radii.append(thick * (0.45 + 0.55 * sin(PI * (i + 0.6) / (path.size() + 0.2))))
	_tube(s, points, radii, func(_i: int) -> Color: return c)


# ------------------------------------------------------------------ the meshes

static func neck(s: Soft) -> void:
	var points: Array = []
	var norms: Array = []
	var cols: Array = []
	var last := NECK.size() - 1
	for i in 65:
		var u := i / 64.0 * last
		var n := mini(int(u), last - 1)
		var t := u - n
		var a: Vector3 = NECK[maxi(n - 1, 0)][0]
		var b: Vector3 = NECK[n][0]
		var c: Vector3 = NECK[n + 1][0]
		var d: Vector3 = NECK[mini(n + 2, last)][0]
		var mid := b.cubic_interpolate(c, a, d, t)
		var ahead := (b.cubic_interpolate(c, a, d, minf(t + 0.05, 1.0)) - b.cubic_interpolate(c, a, d, maxf(t - 0.05, 0.0))).normalized()
		var up := Vector3.RIGHT.cross(ahead).normalized()
		up = up if up.y > 0.0 else -up
		var wide := lerpf(NECK[n][1], NECK[n + 1][1], t)
		var line := PackedVector3Array()
		var ways := PackedVector3Array()
		var tones := PackedColorArray()
		for j in 41:
			var w := TAU * j / 40.0
			# Fat folds that don't run quite straight, deeper under the throat.
			var turn := u / last * FOLDS + 0.16 * sin(w * 2.0 + u) + 0.10 * sin(w * 3.0 - u * 2.3)
			var fold := absf(sin(PI * turn))
			var low := smoothstep(0.1, -0.7, cos(w))
			var fat := 1.0 + (0.060 + 0.045 * low) * (pow(fold, 0.55) - 0.75)
			var way := up * cos(w) + Vector3.RIGHT * sin(w)
			line.append(mid + way * wide * fat - BASE)
			# Each fold is round: at its two ends the skin turns towards the crease.
			var bend := cos(PI * turn) * signf(sin(PI * turn)) * exp(-fold * 2.2) * 0.95
			ways.append((way - ahead * bend).normalized())
			var tone: Color = SCALES[(int(turn) * 2) % SCALES.size()].lerp(SCALES[2], 0.45)
			tone = tone.lerp(CrumpetModel.PALE.lerp(SCALES[0], 0.25), low)
			tones.append(tone.lerp(DUSK.darkened(0.12), exp(-fold * fold * 26.0) * (0.75 - 0.25 * low)))
		points.append(line)
		norms.append(ways)
		cols.append(tones)
	_weave(s, points, norms, cols)


static func skull(s: Soft) -> void:
	var from := JOINT - AT
	var rows: Array = []
	for z in _steps(1.739, CORNER, 27):
		rows.append([z, -PI, PI])
	_sheet(s, rows, 76, _skin_at, from)
	rows = []
	var edge := PackedVector3Array()
	var left := PackedVector3Array()
	# Each piece starts a little under the one before, so no crack shows between them.
	rows.append([CORNER + 0.05, -cut(CORNER), cut(CORNER), 0.008])
	for z in _steps(CORNER, TIP, 27, false):
		var a := cut(z)
		rows.append([z, -a, a])
		edge.append(on(z, a))
		left.append(on(z, -a))
	_sheet(s, rows, 76, _skin_at, from)
	rows = []
	rows.append([TIP + 0.04, -PI, PI, 0.008])
	for z in _steps(TIP, -2.149, 6, false):
		rows.append([z, -PI, PI])
	_sheet(s, rows, 76, _skin_at, from)
	for i in 4:
		var a := lerpf(cut(TIP), PI, (i + 1) / 4.0)       # and the underside of the beak
		edge.append(on(TIP, a))
		left.append(on(TIP, -a))
	# The roof of the mouth and the throat behind it: from the tip along the right to the corner,
	# round below, and back along the left.
	edge.reverse()
	for i in range(1, 16):
		edge.append(on(CORNER, lerpf(cut(CORNER), TAU - cut(CORNER), i / 16.0), -0.12))
	edge.append_array(left)
	_inside(s, edge, Vector3(0, 0.24, -0.62), 0.12, Vector3(0, -0.8, -0.6), from)
	# The line of the mouth, soft and thin.
	var points: Array = []
	var radii: Array = []
	for i in 33:
		var u := i / 16.0 - 1.0
		var z := lerpf(TIP + 0.004, CORNER - 0.002, pow(absf(u), 1.25))
		points.append(on(z, cut(z) * signf(u + 0.0001), 0.015) - from)
		radii.append(0.019 + 0.007 * (1.0 - absf(u)))
	_tube(s, points, radii, func(_i: int) -> Color: return LINE)
	for side: float in [-1.0, 1.0]:
		s.ball(on(-2.045, 0.60 * side, 0.0) - from, Vector3(0.042, 0.032, 0.036), LINE.darkened(0.25), Basis.IDENTITY, 7)
		_eyelids(s, side, from)
		var eye_a := round_at(EYE_AT.x, EYE_AT.y)
		# A small mossy brow.
		for i in 5:
			var u := i / 4.0
			var fat := 0.60 + 0.40 * sin((0.15 + 0.75 * u) * PI)
			s.ball(on(-1.20 + 0.52 * u, (eye_a - 0.50 + 0.06 * u * u + 0.05 * absf(u - 0.4)) * side, 0.02) - from, Vector3(0.12, 0.085, 0.125) * fat, CrumpetModel.MOSS[i % 3].lerp(GREY[0], 0.30), Basis.IDENTITY, 7)
	var dim_ := DUSK.lerp(SCALES[2], 0.15)
	for z: float in [-1.30, -1.42]:
		var path: Array = []
		for i in 9:
			var u := i / 4.0 - 1.0
			path.append(Vector2(z - 0.05 * u * u, u * 0.42))
		_wrinkle(s, path, 0.015, dim_, from)


static func eye_at(side: float) -> Vector3:
	return on(EYE_AT.x, round_at(EYE_AT.x, EYE_AT.y) * side, -0.13)


static func eye_turn(side: float) -> Vector3:
	return Vector3(0.06, -EYE_OUT * side, 0)


## The soft mound round the eye, with fold over fold above it and bags below. They don't move.
static func _eyelids(s: Soft, side: float, from: Vector3) -> void:
	var turn := Basis.from_euler(eye_turn(side))
	var at := eye_at(side) - from
	s.ball(at + turn * Vector3(0, 0.0, 0.14), Vector3(0.58, 0.54, 0.36), SCALES[0].lerp(DUSK, 0.12), turn, 14)
	# Fine lines at the outer corner, one round the other.
	for i in 3:
		var r := 0.43 + 0.062 * i
		var back := 0.14 - 0.36 * sqrt(maxf(0.0, 1.0 - (r / 0.57) ** 2)) + 0.004
		var out := 0.0 if side > 0.0 else PI
		_fold(s, Transform3D(turn, at + turn * Vector3(0, 0, back)), Vector2(r * 1.04, r * 0.97), out - 0.62 + 0.12 * i, out + 0.50 - 0.10 * i, 0.012, DUSK, 8)
	# Each fold lies on the round of the mound, the outer ones further back.
	for i in 3:
		var r := EYE_R + 0.045 + 0.068 * i
		var back := 0.14 - 0.36 * sqrt(maxf(0.0, 1.0 - (r / 0.56) ** 2)) + 0.012
		_fold(s, Transform3D(turn * Basis(Vector3.BACK, -0.30 * side), at + turn * Vector3(0, 0.0, back)), Vector2(r * 1.05, r * 0.97), 0.05 + 0.16 * i, PI - 0.05 - 0.16 * i, 0.045 - 0.006 * i, SCALES[[3, 2, 0][i]].lerp(DUSK, [0.0, 0.18, 0.08][i]), 12)
	for i in 3:
		var r := EYE_R + 0.030 + 0.062 * i
		var back := 0.14 - 0.36 * sqrt(maxf(0.0, 1.0 - (r / 0.56) ** 2)) + 0.012
		_fold(s, Transform3D(turn * Basis(Vector3.BACK, -0.16 * side), at + turn * Vector3(0, -0.005, back)), Vector2(r * 1.04, r), PI + 0.16 + 0.20 * i, TAU - 0.16 - 0.20 * i, 0.038 - 0.006 * i, SCALES[[1, 2, 3][i]].lerp(DUSK, [0.0, 0.16, 0.05][i]), 11)


## A spot on the jaw. It's the underside of the same shape, but narrower and shorter, so the lip
## and the beak lie over it.
static func _under_lip(z: float, a: float, lip := 0.0) -> Vector3:
	var front := smoothstep(CORNER, -1.9, z)
	var p := on(z, a, lip - lerpf(0.012, 0.028, smoothstep(0.0, 0.4, CORNER - z)) - 0.022 * front)
	p.z = p.z if z > CORNER else CORNER + (z - CORNER) * (1.0 - 0.075 * front)
	return p


## Everything that goes down when it opens its mouth.
static func jaw(s: Soft) -> void:
	var points: Array = []
	var norms: Array = []
	var cols: Array = []
	var edge := PackedVector3Array()
	var left := PackedVector3Array()
	for z in _steps(CORNER + 0.24, -2.149, 32, false):
		# In front its rim doesn't come down with the beak: a round spoon that fits inside.
		var a := minf(cut(maxf(minf(z, CORNER), TIP)), round_at(z, -0.13)) if z < -1.2 else cut(minf(z, CORNER))
		var line := PackedVector3Array()
		var ways := PackedVector3Array()
		var tones := PackedColorArray()
		for j in 45:
			var w := lerpf(a, TAU - a, j / 44.0)
			line.append(_under_lip(z, w) - HINGE)
			ways.append(out_of(z, w))
			tones.append(_skin_at(on(z, w), z, wrapf(w, -PI, PI)))
		points.append(line)
		norms.append(ways)
		cols.append(tones)
		edge.append(_under_lip(z, a, -0.004))
		left.append(_under_lip(z, -a, -0.004))
	_weave(s, points, norms, cols)
	edge.reverse()
	# Far enough back that no gap opens towards the throat.
	for i in range(0, 13):
		edge.append(on(CORNER + 0.46, lerpf(cut(CORNER), TAU - cut(CORNER), i / 12.0), -0.14))
	edge.append_array(left)
	_inside(s, edge, Vector3(0, -0.40, -0.95), -0.05, Vector3(0, 1, -0.1), HINGE)
	s.ball(Vector3(0, -0.23, -1.15) - HINGE, Vector3(0.38, 0.10, 0.60), Color("e79a94"), Basis(Vector3.RIGHT, 0.03), 11)       # its tongue
	# Grey whiskers of moss under the chin. They run together to a point, or from the front
	# they'd look like teeth.
	for i in 17:
		var u := fposmod(i * 0.618, 1.0) * 2.0 - 1.0
		var x := u * 0.20
		var back := lerpf(-1.56, -1.16, fposmod(i * 0.382 + 0.2, 1.0))
		var long := (0.66 - 0.30 * absf(u)) * (0.86 + 0.14 * sin(i * 2.7))
		var foot := Vector3(x, on(back, PI).y + 0.07 + x * x * 0.5, back)
		var strand: Array = []
		var radii: Array = []
		for j in 6:
			var t := j / 5.0
			strand.append(foot + Vector3(-x * 0.80 * t + 0.022 * sin(t * 4.0 + i * 2.1), -long * t, -0.06 * t + 0.035 * sin(t * 3.4 + i * 1.3)) - HINGE)
			radii.append(lerpf(0.050, 0.012, t))
		_tube(s, strand, radii, func(n: int) -> Color: return GREY[i % 3].lerp(CrumpetModel.MOSS[2], 0.55 * maxf(0.0, 1.0 - n / 3.0)))


## Dark and round, as turtles have them, with the sky in it.
static func eye(s: Soft) -> void:
	s.ball(Vector3.ZERO, Vector3.ONE * EYE_R, Color("2a211f"), Basis.IDENTITY, 13)
	s.ball(Vector3(0, -0.060, -0.042), Vector3(0.240, 0.218, 0.286), Color("5a3a26"), Basis.IDENTITY, 11)
	s.ball(Vector3(0, -0.020, -0.058), Vector3(0.218, 0.214, 0.273), Color("241c1b"), Basis.IDENTITY, 11)
	s.ball(Vector3(-0.075, 0.075, -0.294), Vector3(0.066, 0.070, 0.022), MeshKit.glow(Color("fffdf6"), 0.30), Basis.IDENTITY, 7)
	s.ball(Vector3(0.080, -0.095, -0.290), Vector3(0.030, 0.030, 0.016), MeshKit.glow(Color("fff3da"), 0.25), Basis.IDENTITY, 6)


## Half a ball over the eye. Turned forward it comes down over it. The lower one is the same,
## upside down, and pushed up by a smile.
static func lid(s: Soft, low := false) -> void:
	var rows: Array = []
	var cols: Array = []
	for i in 9:
		var t := i / 8.0 * PI * 0.5
		var line := PackedVector3Array()
		var paint := PackedColorArray()
		for j in 22:
			var a := TAU * j / 22.0
			line.append(Vector3(cos(a) * sin(t), cos(t), sin(a) * sin(t)) * (EYE_R + (0.018 if low else 0.030)))
			var c := SCALES[1].lerp(DUSK, 0.10) if low else SCALES[0].lerp(DUSK, 0.18)
			paint.append(c.lerp(DUSK, 0.45 * smoothstep(1.0, 1.5, t)))
		rows.append(line)
		cols.append(paint)
	CrumpetModel.surface(s, rows, cols, Vector3.ZERO)
	s.ring(Vector3.ZERO, Vector2.ONE * (EYE_R + (0.010 if low else 0.020)), 0.014 if low else 0.019, DUSK if low else LINE)


## A little snow hat for the winter.
static func snow_hat(s: Soft) -> void:
	var from := JOINT - AT
	var white := Color("f3f6fb")
	s.ball(Vector3(0, 1.60, 0.12) - from, Vector3(0.78, 0.22, 0.86), white, Basis.IDENTITY, 11)
	s.ball(Vector3(0.10, 1.78, 0.18) - from, Vector3(0.50, 0.20, 0.52), white, Basis.IDENTITY, 10)
	s.ball(Vector3(0.04, 1.95, 0.16) - from, Vector3(0.24, 0.15, 0.24), white, Basis.IDENTITY, 8)
	for i in 7:
		var a := TAU * i / 7.0 + 0.4
		s.ball(on(0.12 + cos(a) * 0.74, sin(a) * 0.62, -0.02) - from, Vector3(0.24, 0.13, 0.24), white, Basis.IDENTITY, 7)
