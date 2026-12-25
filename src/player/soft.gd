class_name Soft
extends RefCounted
## Round, smoothly shaded shapes for characters and their clothes. MeshKit makes the
## world and its hard edges, this makes things you want to hug.
##
## Shapes are worked out once and then only moved, stretched and painted, which the
## engine does by itself, so a whole character takes a few milliseconds.

const OVAL := 0
const HEART := 1
const STAR := 2
const LENS := 3       # pointed at both ends, for stripes
const BLOTCH := 4

static var _shapes := {}
static var _outlines := {}

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var loose := PackedVector2Array()       # what of it hangs, see CritterLife.Hangs. Empty for most


func commit() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	if not loose.is_empty():
		_rest_hangs(CritterLife.Hangs.NOT, 0.0)
		arrays[Mesh.ARRAY_TEX_UV] = loose
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Everything added since there were `from` points hangs and swings, in the way `kind` says.
func hang(from: int, kind: int, much := 1.0) -> void:
	var here := verts.size()
	if from >= here:
		return
	if loose.size() < from:
		var stays := PackedVector2Array()
		stays.resize(from - loose.size())
		stays.fill(Vector2.ZERO)
		loose.append_array(stays)
	_rest_hangs(kind, much)


func _rest_hangs(kind: int, much: float) -> void:
	var more := PackedVector2Array()
	more.resize(maxi(0, verts.size() - loose.size()))
	more.fill(Vector2(kind, much))
	loose.append_array(more)


# ------------------------------------------------------------------ the shapes

## Turns a profile of [height, radius] into triangles and normals around the Y axis.
static func _turned(key: String, profile: PackedVector2Array, sides: int) -> Array:
	if _shapes.has(key):
		return _shapes[key]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var rows := profile.size()
	var point := func(i: int, j: int) -> Vector3:
		var a := TAU * j / sides
		return Vector3(cos(a) * profile[i].y, profile[i].x, sin(a) * profile[i].y)
	var normal := func(i: int, j: int) -> Vector3:
		var along := profile[mini(i + 1, rows - 1)] - profile[maxi(i - 1, 0)]
		var a := TAU * j / sides
		if profile[i].y < 0.0001:
			return Vector3(0, -1.0 if i == 0 else 1.0, 0)
		return Vector3(cos(a) * along.x, -along.y, sin(a) * along.x).normalized()
	for i in rows - 1:
		for j in sides:
			var a: Array = [[i, j], [i, j + 1], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i + 1, j]]
			for t: int in [0, 3]:
				if profile[a[t][0]].y + profile[a[t + 1][0]].y + profile[a[t + 2][0]].y < 0.0001 or (t == 0 and profile[i].y < 0.0001) or (t == 3 and profile[i + 1].y < 0.0001):
					continue
				for c in 3:
					v.append(point.call(a[t + c][0], a[t + c][1]))
					n.append(normal.call(a[t + c][0], a[t + c][1]))
	_shapes[key] = [v, n]
	return _shapes[key]


static func _ball(rings: int) -> Array:
	var key := "ball%d" % rings
	if not _shapes.has(key):
		var p := PackedVector2Array()
		for i in rings + 1:
			p.append(Vector2(-cos(PI * i / rings), sin(PI * i / rings) if i > 0 and i < rings else 0.0))
		_turned(key, p, rings * 2 - 2)
	return _shapes[key]


## Round at the foot, 1 high. `blunt` 0 ends in a point, 1 like a spoon.
static func _drop(blunt: bool) -> Array:
	var key := "drop%s" % blunt
	if not _shapes.has(key):
		var p := PackedVector2Array()
		for i in 12:
			var t := i / 11.0
			var y := 0.5 - 0.5 * cos(PI * t) if blunt else 1.0 - pow(1.0 - t, 1.3)
			var r := pow(sin(PI * pow(y, 0.8)), 0.62) if blunt else pow(sin(PI * pow(y, 0.52)), 0.85)
			p.append(Vector2(y, r if i > 0 and i < 11 else 0.0))
		_turned(key, p, 12)
	return _shapes[key]


func add(shape: Array, at: Transform3D, c: Color) -> void:
	var v: PackedVector3Array = at * (shape[0] as PackedVector3Array)
	var n: PackedVector3Array = Transform3D(at.basis.inverse().transposed(), Vector3.ZERO) * (shape[1] as PackedVector3Array)
	if at.basis.determinant() < 0.0:
		v.reverse()
		n.reverse()
	verts.append_array(v)
	norms.append_array(n)
	var paint := PackedColorArray()
	paint.resize(v.size())
	paint.fill(c)
	cols.append_array(paint)


## `fine` is how many rings it has.
func ball(at: Vector3, radii: Vector3, c: Color, turn := Basis.IDENTITY, fine := 8) -> void:
	add(_ball(fine), Transform3D(turn * Basis.from_scale(radii), at), c)


## From `foot` to `tip`, `wide` across and `deep` front to back. `front` is where flat ones look.
func drop(foot: Vector3, tip: Vector3, wide: float, deep: float, c: Color, blunt := false, front := Vector3.FORWARD) -> void:
	add(_drop(blunt), _along(foot, tip, wide, deep, front), c)


## A drop in two colours: the end of it, from `split` up, has the other one.
func drop_two(foot: Vector3, tip: Vector3, wide: float, deep: float, c: Color, end: Color, split: float, blunt := false, front := Vector3.FORWARD) -> void:
	var shape := _drop(blunt)
	var start := cols.size()
	add(shape, _along(foot, tip, wide, deep, front), c)
	var v: PackedVector3Array = shape[0]
	for i in range(0, v.size(), 3):
		if maxf(v[i].y, maxf(v[i + 1].y, v[i + 2].y)) > split:
			for j in 3:
				cols[start + i + j] = end


static func _along(foot: Vector3, tip: Vector3, wide: float, deep: float, front: Vector3) -> Transform3D:
	var y := tip - foot
	var z := (front - y * front.dot(y) / y.length_squared())
	if z.length_squared() < 0.0001:
		z = y.cross(Vector3.RIGHT)
	z = z.normalized()
	return Transform3D(Basis(y.cross(z).normalized() * wide, y, z * deep), foot)


## A tube with round ends.
func limb(a: Vector3, b: Vector3, r0: float, r1: float, c: Color, ends := true, sides := 12) -> void:
	var ratio := snappedf(r1 / r0, 0.05)
	var shape := _turned("limb%.2f,%d" % [ratio, sides], PackedVector2Array([Vector2(0, 1), Vector2(0.5, (1 + ratio) / 2.0), Vector2(1, ratio)]), sides)
	add(shape, _along(a, b, r0, r0, Vector3.FORWARD), c)
	if ends:
		ball(a, Vector3.ONE * r0, c, Basis.IDENTITY, 6)
		ball(b, Vector3.ONE * r1, c, Basis.IDENTITY, 6)


## Limbs one after another. `paint` gets the number of the piece.
func chain(points: Array, radii: Array, paint: Callable) -> void:
	for i in points.size() - 1:
		limb(points[i], points[i + 1], radii[i], radii[i + 1], paint.call(i), false, 10)
		ball(points[i + 1], Vector3.ONE * radii[i + 1], paint.call(i), Basis.IDENTITY, 6)
	ball(points[0], Vector3.ONE * radii[0], paint.call(0), Basis.IDENTITY, 6)


## A ring lying flat, like a collar or a hem. `turn` tips it.
func ring(at: Vector3, r: Vector2, thick: float, c: Color, turn := Basis.IDENTITY, high := 1.0) -> void:
	var ratio := snappedf(thick / r.x, 0.02)
	var key := "ring%.2f" % ratio
	if not _shapes.has(key):
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		for i in 20:
			for j in 6:
				for q: Array in [[0, 0], [1, 1], [0, 1], [0, 0], [1, 0], [1, 1]]:
					var a: float = TAU * (i + q[0]) / 20.0
					var b: float = TAU * (j + q[1]) / 6.0
					var d := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
					v.append(Vector3(cos(a), 0, sin(a)) + d * ratio)
					n.append(d)
		_shapes[key] = [v, n]
	add(_shapes[key], Transform3D(turn * Basis.from_scale(Vector3(r.x, r.x * high, r.y)), at), c)


func box(at: Vector3, size: Vector3, c: Color, turn := Basis.IDENTITY) -> void:
	if not _shapes.has("box"):
		var kit := MeshKit.new()
		kit.box(Vector3.ZERO, Vector3.ONE, Color.WHITE)
		_shapes["box"] = [kit.verts, kit.norms]
	add(_shapes["box"], Transform3D(turn * Basis.from_scale(size), at), c)


# ------------------------------------------------------------------ cloth and paint

## Rows of points become a surface. `paint` gets row and column. With `closed` the last
## column joins the first, with `both` you see it from inside too. Outside is away from `inside`.
func sheet(rows: Array, paint: Callable, inside: Vector3, closed := true, both := true, flat := false) -> void:
	var wide: int = rows[0].size()
	var normals: Array = []
	for i in rows.size():
		var line: Array[Vector3] = []
		for j in wide:
			var l: Vector3 = rows[i][posmod(j - 1, wide) if closed else maxi(j - 1, 0)]
			var r: Vector3 = rows[i][(j + 1) % wide if closed else mini(j + 1, wide - 1)]
			var u: Vector3 = rows[maxi(i - 1, 0)][j]
			var d: Vector3 = rows[mini(i + 1, rows.size() - 1)][j]
			var n := (r - l).cross(d - u)
			if n.length_squared() < 1e-12:
				n = rows[i][j] - inside
			if n.dot(rows[i][j] - inside) < 0.0:
				n = -n
			line.append(n.normalized())
		normals.append(line)
	for i in rows.size() - 1:
		for j in (wide if closed else wide - 1):
			var k := (j + 1) % wide
			var c: Color = paint.call(i, j)
			for t: Array in [[[i, j], [i, k], [i + 1, k]], [[i, j], [i + 1, k], [i + 1, j]]]:
				var p: Vector3 = rows[t[0][0]][t[0][1]]
				var q: Vector3 = rows[t[1][0]][t[1][1]]
				var r: Vector3 = rows[t[2][0]][t[2][1]]
				var face := (r - p).cross(q - p)
				if face.length_squared() < 1e-14:
					continue
				var np: Vector3 = normals[t[0][0]][t[0][1]]
				var nq: Vector3 = normals[t[1][0]][t[1][1]]
				var nr: Vector3 = normals[t[2][0]][t[2][1]]
				if face.dot(np + nq + nr) < 0.0:
					var swap := q
					q = r
					r = swap
					swap = nq
					nq = nr
					nr = swap
					face = -face
				if flat:
					np = face.normalized()
					nq = np
					nr = np
				verts.append_array([p, q, r])
				norms.append_array([np, nq, nr])
				cols.append_array([c, c, c])
				if both:
					verts.append_array([p, r, q])
					norms.append_array([-np, -nr, -nq])
					var dim := c.darkened(0.15)
					cols.append_array([dim, dim, dim])


static func outline(shape: int) -> PackedVector2Array:
	if not _outlines.has(shape):
		var o := PackedVector2Array()
		for i in 18:
			var a := TAU * i / 18.0
			var p := Vector2(cos(a), sin(a))
			match shape:
				HEART:
					p = Vector2(pow(sin(a), 3.0), (13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a)) / 16.0 + 0.1)
				STAR:
					var b := TAU * i / 20.0
					p = Vector2(sin(b), cos(b)) * (1.0 if i % 4 == 0 else (0.47 if i % 4 == 2 else 0.66))
				LENS:
					p = Vector2(cos(a), sin(a) * absf(sin(a)))
				BLOTCH:
					p *= 1.0 + 0.16 * sin(3.0 * a + 0.7) + 0.08 * sin(5.0 * a)
			o.append(p)
		if shape == STAR:
			for i in [18, 19]:
				var b: float = TAU * i / 20.0
				o.append(Vector2(sin(b), cos(b)) * (0.47 if i == 18 else 0.66))
		_outlines[shape] = o
	return _outlines[shape]


## Paints an outline on something round. `at` turns two numbers into a point of it.
func stamp(at: Callable, middle: Vector2, size: Vector2, c: Color, inside: Vector3, shape := OVAL, turn := 0.0) -> void:
	var o := outline(shape)
	var rows: Array = []
	for part: float in [0.0, 0.35, 0.7, 1.0]:
		var line: Array[Vector3] = []
		for p in o:
			var q := (p * size * part).rotated(turn)
			line.append(at.call(middle.x + q.x, middle.y + q.y))
		rows.append(line)
	sheet(rows, func(_i: int, _j: int) -> Color: return c, inside, true, false)


# ------------------------------------------------------------------ little things

func heart(at: Vector3, size: float, c: Color, turn := Basis.IDENTITY) -> void:
	for s: float in [-1.0, 1.0]:
		drop(at + turn * Vector3(size * 0.42 * s, size * 0.5, 0), at + turn * Vector3(size * -0.1 * s, -size * 0.85, 0), size * 0.52, size * 0.34, c, false, turn * Vector3.FORWARD)


func star(at: Vector3, size: float, c: Color, turn := Basis.IDENTITY) -> void:
	for i in 5:
		var a := TAU * i / 5.0
		drop(at - turn * Vector3(sin(a), cos(a), 0) * size * 0.2, at + turn * Vector3(sin(a), cos(a), 0) * size, size * 0.36, size * 0.24, c, false, turn * Vector3.FORWARD)


func bow(at: Vector3, size: float, c: Color, turn := Basis.IDENTITY) -> void:
	for s: float in [-1.0, 1.0]:
		drop(at + turn * Vector3(size * 1.12 * s, size * 0.16, 0), at, size * 0.5, size * 0.26, c, false, turn * Vector3.FORWARD)
		drop(at + turn * Vector3(size * 0.5 * s, -size * 0.95, size * 0.05), at, size * 0.2, size * 0.1, c.darkened(0.1), false, turn * Vector3.FORWARD)
	ball(at, Vector3(0.2, 0.22, 0.2) * size, c.darkened(0.14), turn, 6)


func flower(at: Vector3, size: float, petal: Color, middle: Color, turn := Basis.IDENTITY) -> void:
	for i in 5:
		var a := TAU * i / 5.0
		ball(at + turn * Vector3(sin(a), cos(a), 0) * size * 0.58, Vector3(0.45, 0.45, 0.2) * size, petal, turn, 5)
	ball(at + turn * Vector3(0, 0, -size * 0.14), Vector3(0.34, 0.34, 0.24) * size, middle, turn, 5)


## Part of a circle drawn as a line: eyebrows, mouths, closed eyes.
func arc(at: Transform3D, r: Vector2, from: float, to: float, thick: float, c: Color, steps := 6) -> void:
	var points: Array = []
	var radii: Array = []
	for i in steps + 1:
		var a := lerpf(from, to, float(i) / steps)
		points.append(at * Vector3(cos(a) * r.x, sin(a) * r.y, 0))
		radii.append(thick)
	for i in steps:
		limb(points[i], points[i + 1], thick, thick, c, true, 6)
