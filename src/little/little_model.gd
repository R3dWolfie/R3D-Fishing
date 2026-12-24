class_name LittleModel
extends RefCounted
## The skin, fins and eyes of one of them at any size. What's here only makes the shapes; the
## shaders paint them, bend them along the spine and let the fins sway.

const WHO := ["bold", "sleepy", "curious"]
## What tells them apart. `tail` is the colour of the tip, `lids` how far the eyes are open when
## nothing's going on, `droop` how far they hang and `cosy` how far a smile pushes them up, `flare` how they hold their fins.
const COATS := {
	"bold": {"coat": Color("f5923a"), "light": Color("ffb765"), "stripe": Color("8a3a1c"), "pale": Color("fff1d8"), "fin": Color("ef7427"), "rim": Color("ffd59a"), "tail": Color("ffb765"), "iris": Color("f2a81d"), "tail_white": 0.0, "lids": 1.0, "torn": 1.0, "whiskers": 1.0, "cosy": 0.0, "droop": -0.10, "flare": 0.90},
	"sleepy": {"coat": Color("fbb468"), "light": Color("ffd59d"), "stripe": Color("c0672f"), "pale": Color("fff7e8"), "fin": Color("f79c4e"), "rim": Color("fff0d2"), "tail": Color("fffaf0"), "iris": Color("d99a2b"), "tail_white": 1.0, "lids": 0.50, "torn": 0.0, "whiskers": 0.9, "cosy": 0.85, "droop": 0.05, "flare": 0.62},
	"curious": {"coat": Color("c8622a"), "light": Color("e58a48"), "stripe": Color("4a1f1a"), "pale": Color("fbdcb4"), "fin": Color("a8431f"), "rim": Color("f7b26a"), "tail": Color("e58a48"), "iris": Color("ffc63a"), "tail_white": 0.0, "lids": 1.12, "torn": 0.0, "whiskers": 1.35, "cosy": 0.0, "droop": 0.0, "flare": 1.0},
	"deep": {"coat": Color("e2782f"), "light": Color("f59a4e"), "stripe": Color("5e2519"), "pale": Color("fbe3c2"), "fin": Color("cf5a20"), "rim": Color("ffcf8c"), "tail": Color("f59a4e"), "iris": Color("f7b024"), "tail_white": 0.0, "lids": 0.95, "torn": 0.0, "whiskers": 1.1, "cosy": 0.0, "droop": 0.0, "flare": 0.80},
}
const MANE := [0.46, 0.70, 1.08, 1.55, 1.75]           # how long the fins round the neck are, in half heads
const RAYS := [5.0, 5.0, 6.0, 7.0, 7.0]
const CREST := [0.50, 0.46, 0.44, 0.42, 0.42]
const PADDLE := [0.74, 0.84, 1.00, 1.25, 1.30]
const WHISKER := [0.95, 1.15, 1.60, 2.10, 2.30]
enum { MANE_FRONT, MANE_BACK, TOP, TAIL, SIDE, WHISKER_ }


static func skin(shape: LittleShape) -> ArrayMesh:
	return _skin(shape).commit()


static func fins(shape: LittleShape, coat: Dictionary, hat := false) -> ArrayMesh:
	return _fins(shape, coat, hat).commit()


static func side_fin(shape: LittleShape, s: float) -> ArrayMesh:
	return _side_fin(shape, s).commit()


static func eyes(shape: LittleShape) -> ArrayMesh:
	return _eyes(shape).commit()


## All of one body, not yet meshes: skin, fins, eyes and the two at its sides. It takes a tenth
## of a second for a big one, so LittleBody has it done beside the game.
static func sew(shape: LittleShape, coat: Dictionary, hat: bool) -> Array[LittleKit]:
	return [_skin(shape), _fins(shape, coat, hat), _eyes(shape), _side_fin(shape, -1.0), _side_fin(shape, 1.0)]


static func _skin(shape: LittleShape) -> LittleKit:
	var kit := LittleKit.new()
	var rows: Array[PackedVector3Array] = []
	var far: Array[float] = []
	var steps := int(lerpf(26.0, 54.0, clampf(shape.grown / 3.0, 0.0, 1.0)))
	for i in 20:
		far.append(PI * 0.5 * i / 20.0)
	for i in steps + 1:
		far.append(PI * 0.5 + shape.back / shape.h * i / steps)
	far.append(far[-1] + 0.001)
	var sides := 40
	for i in far.size():
		var row := PackedVector3Array()
		for j in sides:
			var p := shape.at(far[i], TAU * j / sides)
			if i == far.size() - 1:
				p = Vector3(0, 0, shape.back + shape.h * 0.05)
			row.append(p)
		rows.append(row)
	kit.grid(rows, true, func(i: int, j: int) -> Array:
		return [Vector2.from_angle(TAU * j / sides) * far[i], Vector2(far[i], maxf(rows[i][j].z, 0.0) / shape.back)])
	return kit


## Everything thin. `torn` leaves a bite out of the fin on top.
static func _fins(shape: LittleShape, coat: Dictionary, hat := false) -> LittleKit:
	var kit := LittleKit.new()
	_mane(kit, shape, MANE_FRONT, 1.0, 0.30)
	if shape.grown > 0.6:
		_mane(kit, shape, MANE_BACK, lerpf(0.9, 1.42, clampf((shape.grown - 0.6) / 1.4, 0.0, 1.0)), 0.62)
	_top(kit, shape, coat.torn, hat)
	_tail(kit, shape)
	# Two little ones further back, to stand on.
	for s: float in [-1.0, 1.0]:
		var root := shape.at(PI * 0.5 + shape.back / shape.h * lerpf(0.60, 0.44, clampf(shape.grown / 2.0, 0.0, 1.0)), -PI * 0.5 + 0.72 * s)
		var size: float = shape.of(PADDLE) * 0.62 * shape.h
		paddle(kit, Transform3D(Basis(Vector3.UP, -0.6 * s) * Basis(Vector3.BACK, -0.55 * s) * Basis.from_scale(Vector3(s, 1, 1)), root * Vector3(0.86, 0.86, 1.0)), size, size * 0.42)
	_whiskers(kit, shape, coat.whiskers)
	return kit


## The fin at one side of the neck, on its own node so that it can row, wave and be stood on.
static func _side_fin(shape: LittleShape, s: float) -> LittleKit:
	var kit := LittleKit.new()
	var size: float = shape.of(PADDLE) * shape.h
	paddle(kit, Transform3D(Basis.from_scale(Vector3(s, 1, 1)), Vector3.ZERO), size, size * 0.46)
	return kit


static func side_root(shape: LittleShape, s: float) -> Vector3:
	return shape.skin(Vector2(1.96 * s, -1.24)) * Vector3(0.90, 0.90, 1.0)


## Where a hat sits: on the crown, a little in front of the middle.
static func hat_at(shape: LittleShape) -> Vector3:
	return shape.skin(Vector2(0.0, 1.38)) - Vector3(0, 0.05, 0) * shape.h


## Between round and pointed: small ones have scallops, big ones the tips of their rays.
static func _edge(u: float, spiky: float) -> float:
	var soft := 0.86 + 0.14 * sqrt(absf(sin(PI * u)))
	var sharp := 0.84 + 0.16 * pow(absf(cos(PI * u)), 1.6)
	return lerpf(soft, sharp, spiky)


static func _mane(kit: LittleKit, shape: LittleShape, layer: int, more: float, back_: float) -> void:
	var rays := int(roundf(shape.of(RAYS)))
	var spiky := smoothstep(0.8, 3.0, shape.grown)
	var upright := lerpf(1.0, 0.72, clampf(shape.grown / 3.0, 0.0, 1.0))      # big ones open it like a fan
	var from_top := lerpf(1.36, PI * 0.5, clampf(shape.grown, 0.0, 1.0))           # the tuft of the small ones needs the room
	var fine := 8
	var deep := 9
	var h := shape.h
	for s: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		var folded: Array[PackedVector3Array] = []
		var wide := rays * fine + 1
		for i in deep:
			var v := float(i) / (deep - 1)
			var row := PackedVector3Array()
			var low := PackedVector3Array()
			for j in wide:
				var u := float(j) / fine
				var a := lerpf(from_top, -1.30, u / rays)
				# Longest at the sides and up, short under the chin.
				var size: float = shape.of(MANE) * more * h * (0.80 + 0.20 * sin(PI * clampf(u / rays * 1.25, 0.0, 1.0))) * lerpf(1.0, 0.80, smoothstep(0.55, 1.0, u / rays))
				size *= _edge(u + (0.5 if layer else 0.0), spiky)
				# Its ends are round, under the chin and beside the tuft.
				var end := clampf((u / rays - 0.76) / 0.24, 0.0, 1.0)
				var start := clampf(1.0 - u / rays / 0.14, 0.0, 1.0) * clampf(1.0 - shape.grown, 0.0, 1.0)
				size *= sqrt(1.0 - end * end * 0.97) * sqrt(1.0 - start * start * 0.75)
				var root := shape.at(PI * 0.5 + back_, a) * Vector3(0.94, 0.94, 1.0)
				var out := Vector3(cos(a), sin(a), 0.0)
				# A web hangs a little between its rays.
				var sag := 0.07 * sin(PI * u) * sin(PI * u) * v
				var open := out * (v - 0.10 * v * v) + Vector3(0, 0, (0.34 * v + 0.40 * v * v) * upright + sag)
				var shut := out * (0.22 * v + 0.05 * v * v) + Vector3(0, 0, 0.98 * v + sag)
				row.append((root + open * size) * Vector3(s, 1, 1))
				low.append((root + shut * size) * Vector3(s, 1, 1))
			rows.append(row)
			folded.append(low)
		var first := kit.verts.size()
		kit.grid(rows, false, func(i: int, j: int) -> Array: return [Vector2(float(j) / fine, float(i) / (deep - 1)), Vector2(layer, s)], Vector3.FORWARD)
		for i in deep:
			for j in wide:
				var v := float(i) / (deep - 1)
				kit.set_fold(first + i * wide + j, folded[i][j] - rows[i][j])
				kit.set_sway(first + i * wide + j, Vector3(0, 0, 0.10 * v * v * shape.of(MANE) * more * h), float(j) / fine * 0.9 + v * 1.4 + layer)


## From the forehead to the tail: a tuft on small ones, a long low comb on big ones.
static func _top(kit: LittleKit, shape: LittleShape, torn: float, hat := false) -> void:
	var h := shape.h
	var from := 0.62
	var to := PI * 0.5 + shape.back / h * 0.93
	var spiky := smoothstep(0.8, 3.0, shape.grown)
	var gap := lerpf(0.36, 0.46, clampf(shape.grown / 2.0, 0.0, 1.0))
	var rays := maxi(int((to - from) / gap), 5)
	var fine := 8
	var deep := 6
	var rows: Array[PackedVector3Array] = []
	var wide := rays * fine + 1
	var tuft := lerpf(1.0, 0.55, clampf(shape.grown / 3.0, 0.0, 1.0))
	var high := func(far: float, u: float) -> float:
		var t := (far - from) / (to - from)
		var rise := smoothstep(0.0, 0.16, t)
		var ends := smoothstep(1.0, 0.80, t)
		var head := exp(-pow((far - 1.45) / 0.62, 2.0))
		var size: float = shape.of(CREST) * (lerpf(0.46, 0.62, clampf(shape.grown / 3.0, 0.0, 1.0)) + tuft * 0.95 * head) * rise * ends
		if hat:
			size *= smoothstep(1.75, 2.30, far)
		if torn > 0.0:
			# Something took a bite once, two teeth wide.
			var at := (far - 1.72) / 0.21
			size *= 1.0 - 0.70 * torn * maxf(clampf(1.25 - absf(at), 0.0, 1.0), clampf(1.0 - absf(at - 1.15) * 1.3, 0.0, 1.0) * 0.72)
			return size * _edge(u, spiky * 0.5)
		return size * _edge(u, spiky)
	for i in deep:
		var v := float(i) / (deep - 1)
		var row := PackedVector3Array()
		for j in wide:
			var u := float(j) / fine
			var far := lerpf(from, to, u / rays)
			var size: float = high.call(far, u)
			var root := shape.at(far, PI * 0.5)
			var out := Vector3(0, sin(minf(far, PI * 0.5)), -cos(minf(far, PI * 0.5)) * 0.4)
			row.append(root + (out * (v - 0.06) + Vector3(0.0, 0, 0.62 * v * v)) * size * h)
		rows.append(row)
	var first := kit.verts.size()
	kit.grid(rows, false, func(i: int, j: int) -> Array: return [Vector2(float(j) / fine, float(i) / (deep - 1)), Vector2(TOP, 0.0)], Vector3.RIGHT)
	for i in deep:
		for j in wide:
			var v := float(i) / (deep - 1)
			var at := first + i * wide + j
			kit.set_sway(at, Vector3(0.10 * v * v * h, 0, 0), float(j) / fine * 0.8)
			kit.set_fold(at, Vector3(0, -0.55, 0.35) * (rows[i][j] - rows[0][j]).length() * v)


static func _tail(kit: LittleKit, shape: LittleShape) -> void:
	var rays := 6 if shape.grown < 1.5 else 8
	var spiky := smoothstep(0.8, 3.0, shape.grown)
	var fine := 8
	var deep := 9
	var wide := rays * fine + 1
	var rows: Array[PackedVector3Array] = []
	var root := Vector3(0, 0, shape.back - shape.fan * 0.10)
	for i in deep:
		var v := float(i) / (deep - 1)
		var row := PackedVector3Array()
		for j in wide:
			var u := float(j) / fine
			var side := u / rays * 2.0 - 1.0
			var a := side * 1.12
			# Two round lobes with a dip between them.
			var size := shape.fan * (0.70 + 0.42 * sin(PI * minf(absf(side) * 1.02, 1.0)) - 0.06 * absf(side)) * _edge(u, spiky)
			row.append(root + Vector3(0.0, sin(a) * 0.94, cos(a)) * size * v)
		rows.append(row)
	var first := kit.verts.size()
	kit.grid(rows, false, func(i: int, j: int) -> Array: return [Vector2(float(j) / fine, float(i) / (deep - 1)), Vector2(TAIL, 0.0)], Vector3.RIGHT)
	for i in deep:
		for j in wide:
			var v := float(i) / (deep - 1)
			var side := float(j) / fine / rays * 2.0 - 1.0
			kit.set_sway(first + i * wide + j, Vector3(0.24 * v * v * shape.fan, 0, 0), v * 1.5 + absf(side) * 1.1)


## A stubby fin along X: puffy where it grows out, thin and scalloped at the end.
static func paddle(kit: LittleKit, at: Transform3D, long: float, wide: float) -> void:
	var rows: Array[PackedVector3Array] = []
	var steps := 12
	var sides := 24
	var along: Array[float] = []
	for i in steps:
		along.append(sin(PI * 0.5 * i / (steps - 1)))            # closer together where it's round
	for i in steps:
		var v := along[i]
		var row := PackedVector3Array()
		var broad := wide * (0.36 + 0.72 * sin(PI * v * 0.55)) * (1.0 if v < 0.5 else sqrt(maxf(1.0 - pow((v - 0.5) / 0.5, 2.0), 0.0)))
		var thick := long * 0.13 * (1.0 - v) + long * 0.012
		for j in sides:
			var a := TAU * j / sides
			var x := long * v * (1.0 - 0.06 * absf(sin(cos(a) * PI * 1.5)) * v * v)
			row.append(at * Vector3(x, sin(a) * thick, cos(a) * broad + long * 0.26 * v * v))
		rows.append(row)
	var first := kit.verts.size()
	kit.grid(rows, true, func(i: int, j: int) -> Array: return [Vector2(cos(TAU * j / sides) * 1.5 + 1.5, along[i]), Vector2(SIDE, 0.0)])
	for i in range(first, kit.verts.size()):
		var v := along[(i - first) / sides]
		kit.set_sway(i, at.basis * Vector3(0, 0.12 * long * v * v, 0), v * 1.2)


static func _whiskers(kit: LittleKit, shape: LittleShape, more: float) -> void:
	var h := shape.h
	var size: float = shape.of(WHISKER) * more * h
	var corner := lerpf(0.42, 0.62, clampf(shape.grown / 3.0, 0.0, 1.0))
	var list := [[Vector2(corner, -0.15), Vector3(0.62, 0.20, -0.30), Vector3(1.0, -0.06, 0.18)], [Vector2(corner * 0.86, -0.36), Vector3(0.52, -0.10, -0.26), Vector3(0.80, -0.46, 0.14)]]
	if shape.grown > 1.4:
		list.append([Vector2(0.20, -0.62), Vector3(0.12, -0.36, -0.22), Vector3(0.30, -0.78, 0.16)])
	for s: float in [-1.0, 1.0]:
		for i in list.size():
			var root := shape.skin((list[i][0] as Vector2) * Vector2(s, 1))
			var flip := Vector3(s, 1, 1)
			var middle: Vector3 = root + (list[i][1] as Vector3) * flip * size * 0.62
			var tip: Vector3 = root + (list[i][2] as Vector3) * flip * size
			var first := kit.verts.size()
			var bow := (middle + tip) * 0.5 + (middle - root).lerp(Vector3(0.0, -size, 0.0), 0.35) * 0.22
			kit.tube(LittleKit.curve(PackedVector3Array([root - shape.out((list[i][0] as Vector2) * Vector2(s, 1)) * h * 0.03, middle, bow, tip]), 7), h * lerpf(0.026, 0.020, clampf(shape.grown / 3.0, 0.0, 1.0)), 7, WHISKER_)
			kit.sway(first, root, Vector3(0.04 * s, 0.14, 0.05) * size, size, i * 1.9 + s)


## All eyes in one mesh. uv is the place on the ball seen from where it looks, uv2 how much it
## faces that way and which eye it is. The sway holds how big it is, so lids can lie on top.
static func _eyes(shape: LittleShape) -> LittleKit:
	var kit := LittleKit.new()
	var n := 0
	for s: float in [-1.0, 1.0]:
		var list := shape.eyes()
		for i in 5:
			n += 1
			if i >= list.size():
				continue
			var f: Vector2 = list[i][0] * Vector2(s, 1.0)
			var r: float = list[i][1] * shape.h * lerpf(0.35, 1.0, list[i][2])
			var out := shape.out(f)
			var look := out.lerp(Vector3(0, 0.05, -1), lerpf(0.34, 0.12, clampf(shape.grown / 3.0, 0.0, 1.0))).normalized()
			var side := look.cross(Vector3.UP).normalized()
			var turn := Basis(side, side.cross(look), look)
			var middle := shape.skin(f) - out * r * lerpf(0.60, 0.48, clampf(shape.grown / 3.0, 0.0, 1.0))
			var rows: Array[PackedVector3Array] = []
			var balls: Array[PackedVector3Array] = []
			var fine := 16
			for a in fine + 1:
				var t := PI * a / fine
				var row := PackedVector3Array()
				var ball := PackedVector3Array()
				for b in fine * 2:
					var p := TAU * b / (fine * 2)
					var d := Vector3(sin(t) * cos(p), sin(t) * sin(p), cos(t))
					if a == 0 or a == fine:
						d = Vector3(0, 0, signf(d.z))
					ball.append(d)
					row.append(middle + turn * (d * Vector3(1.0, 1.08, 0.86)) * r)
				rows.append(row)
				balls.append(ball)
			var first := kit.verts.size()
			var id := n - 1
			kit.grid(rows, true, func(a: int, b: int) -> Array: return [Vector2(balls[a][b].x, balls[a][b].y), Vector2(balls[a][b].z, id)])
			for v in range(first, kit.verts.size()):
				kit.norms[v] = (turn * (balls[(v - first) / (fine * 2)][(v - first) % (fine * 2)] / Vector3(1.0, 1.08, 0.86))).normalized()
				kit.set_sway(v, Vector3(r, 0, 0), list[i][2])
	return kit
