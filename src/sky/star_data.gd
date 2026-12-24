class_name StarData
extends RefCounted
## Star pictures of our own, and how the sky turns. The sky is a ball round the pole, which
## stands in the north a third of the way up. It turns a little during the night, and once
## all the way round in a year, so each season has other pictures.

const POLE := 35.0                    # degrees over the northern horizon
const YEAR := 28.0                    # days until the same stars are back
const NIGHT_TURN := 38.0              # degrees from dusk to dawn
const FIELD := 620                    # plain stars round about
const FAR := 780.0                    # metres off, behind the clouds
const REACH := 9.5                    # degrees from the middle of a picture to its edge

## `at` is how far round the year it stands in the south (0 on the first night of spring), and
## degrees over the sky's middle. `stars` are x, y in degrees and how bright. A smooth line runs
## through every stroke: numbers are stars, the rest are places between them.
const PICTURES := [
	{"id": "duck", "name": "The Duck", "line": "It swims backwards", "at": Vector2(0.020, -14),
		"stars": [Vector3(-3.4, 5.4, 0.50), Vector3(-8.4, 2.2, 0.70), Vector3(-5.6, 3.2, 0.90), Vector3(-0.6, 3.4, 0.40), Vector3(3.0, 1.4, 0.50), Vector3(8.8, 4.0, 0.80), Vector3(6.6, -2.8, 0.60), Vector3(0.0, -5.0, 0.50), Vector3(-5.0, -2.2, 0.60), Vector3(-0.4, -0.6, 0.40), Vector3(4.6, -1.4, 0.40), Vector3(-4.0, 0.6, 0.35)],
		"strokes": [[Vector2(-5.9, 4.0), 0, 3, Vector2(0.6, 1.8), 4, 5, Vector2(8.6, 0.2), 6, 7, 8, Vector2(-5.4, -0.6), 11], [Vector2(-5.9, 4.0), Vector2(-7.4, 3.0), 1, Vector2(-7.2, 1.4), 11], [Vector2(-5.9, 4.0), Vector2(-6.3, 2.6), Vector2(-5.6, 1.2), 11], [9, Vector2(1.4, -2.6), 10, Vector2(3.6, 0.0), 9]]},
	{"id": "umbrella", "name": "The Umbrella", "line": "Still open", "at": Vector2(0.115, 6),
		"stars": [Vector3(0.0, 7.4, 0.70), Vector3(-8.0, 0.6, 0.90), Vector3(8.0, 0.6, 0.90), Vector3(-2.8, 0.9, 0.45), Vector3(2.8, 0.9, 0.45), Vector3(-5.8, 5.0, 0.40), Vector3(5.8, 5.0, 0.40), Vector3(0.0, -5.0, 0.60), Vector3(3.2, -5.2, 0.80)],
		"strokes": [[1, 5, 0, 6, 2], [1, Vector2(-5.4, 1.9), 3], [3, Vector2(0.0, 2.0), 4], [4, Vector2(5.4, 1.9), 2], [0, Vector2(-2.4, 4.2), 3], [0, Vector2(2.4, 4.2), 4], [Vector2(0.0, 1.9), Vector2(0.0, -1.5), 7, Vector2(1.4, -7.0), 8], [0, Vector2(0.0, 8.8)]]},
	{"id": "snail", "name": "The Snail", "line": "It crosses the sky once a year", "at": Vector2(0.210, -20),
		"stars": [Vector3(-8.4, -4.2, 0.60), Vector3(5.0, -4.4, 0.50), Vector3(8.2, -1.8, 0.70), Vector3(9.6, 2.6, 0.70), Vector3(6.8, 2.8, 0.60), Vector3(4.2, -1.0, 0.40), Vector3(-6.0, -0.4, 0.50), Vector3(-4.4, 3.8, 0.50), Vector3(-0.4, 5.2, 1.00), Vector3(3.2, 3.2, 0.50), Vector3(3.4, -0.2, 0.40), Vector3(-1.4, -0.8, 0.40), Vector3(-1.2, 2.2, 0.70)],
		"strokes": [[0, Vector2(-2.0, -4.7), 1, Vector2(7.6, -3.8), 2], [2, Vector2(9.0, 0.4), 3], [2, Vector2(7.4, 0.4), 4], [2, Vector2(6.4, -0.6), 5], [0, Vector2(-5.0, -3.0), Vector2(0.0, -2.6), 5], [Vector2(0.0, -2.6), Vector2(-4.0, -2.2), 6, 7, 8, 9, 10, Vector2(1.0, -1.4), 11, Vector2(-2.6, 0.8), 12, Vector2(0.6, 2.0), Vector2(0.4, 0.8)]]},
	{"id": "boot", "name": "The Boot", "line": "There's only one", "at": Vector2(0.310, -2),
		"stars": [Vector3(-3.4, 7.2, 0.80), Vector3(2.0, 7.2, 0.70), Vector3(1.9, 1.2, 0.50), Vector3(5.8, -1.0, 1.00), Vector3(6.6, -4.2, 0.60), Vector3(-3.6, -5.0, 0.90), Vector3(-3.6, 0.2, 0.40), Vector3(-3.5, 4.4, 0.35), Vector3(2.0, 4.4, 0.35)],
		"strokes": [[0, Vector2(-0.7, 7.6), 1], [0, 7, 6, 5], [1, 8, 2, Vector2(3.0, -0.1), 3, Vector2(6.9, -2.4), 4], [5, Vector2(1.5, -5.3), 4], [7, Vector2(-0.7, 4.8), 8]]},
	{"id": "whale", "name": "The Whale", "line": "The bright one is on its back", "at": Vector2(0.415, -22),
		"stars": [Vector3(-8.4, 0.0, 0.80), Vector3(-6.0, 3.8, 0.50), Vector3(-1.0, 4.6, 1.00), Vector3(4.0, 1.6, 0.50), Vector3(8.2, 1.8, 0.50), Vector3(10.2, 5.2, 0.75), Vector3(6.2, 5.0, 0.50), Vector3(4.4, -1.6, 0.40), Vector3(-1.0, -3.6, 0.60), Vector3(-6.6, -3.0, 0.50), Vector3(-5.8, 0.9, 0.70), Vector3(-4.0, 6.4, 0.35), Vector3(-6.0, 8.8, 0.35), Vector3(-2.0, 8.8, 0.35)],
		"strokes": [[3, 2, 1, 0, 9, 8, 7, 4], [3, Vector2(5.0, 2.9), 6], [6, Vector2(7.4, 4.2), 5], [5, Vector2(9.8, 3.2), 4], [11, Vector2(-4.3, 7.8), 12], [11, Vector2(-3.7, 7.8), 13]]},
	{"id": "key", "name": "The Key", "line": "Nobody has found the door", "at": Vector2(0.500, 2),
		"stars": [Vector3(-6.2, 4.0, 0.90), Vector3(-9.2, 1.0, 0.50), Vector3(-6.2, -2.0, 0.50), Vector3(-3.2, 1.0, 0.60), Vector3(1.2, 1.0, 0.40), Vector3(4.8, 1.0, 0.50), Vector3(8.6, 1.0, 1.00), Vector3(4.8, -2.6, 0.70), Vector3(8.6, -2.2, 0.70)],
		"strokes": [[3, Vector2(-4.1, 3.1), 0, Vector2(-8.3, 3.1), 1, Vector2(-8.3, -1.1), 2, Vector2(-4.1, -1.1), 3], [3, 4, 5, 6], [5, 7], [6, 8]]},
	{"id": "acorn", "name": "The Acorn", "line": "It has its hat on", "at": Vector2(0.590, -16),
		"stars": [Vector3(0.0, -6.8, 0.90), Vector3(-3.7, -3.0, 0.50), Vector3(3.7, -3.0, 0.55), Vector3(-4.9, 1.2, 1.00), Vector3(4.9, 1.1, 0.80), Vector3(0.1, 0.5, 0.35), Vector3(-3.4, 4.2, 0.50), Vector3(3.4, 4.2, 0.45), Vector3(0.2, 5.6, 0.60), Vector3(1.5, 8.2, 0.70)],
		"strokes": [[3, 1, 0, 2, 4], [3, 5, 4], [3, 6, 8, 7, 4], [8, Vector2(0.4, 7.0), 9]]},
	{"id": "mitten", "name": "The Mitten", "line": "For a left paw", "at": Vector2(0.685, 4),
		"stars": [Vector3(-3.2, -7.0, 0.60), Vector3(3.4, -7.0, 0.70), Vector3(-3.4, -4.4, 0.40), Vector3(3.6, -4.4, 0.40), Vector3(-4.8, 0.6, 0.50), Vector3(-3.4, 5.6, 0.60), Vector3(0.0, 7.6, 1.00), Vector3(3.2, 4.6, 0.60), Vector3(3.6, 1.2, 0.50), Vector3(7.6, 3.6, 0.80), Vector3(7.2, -0.4, 0.50)],
		"strokes": [[2, 4, 5, 6, 7, 8], [8, Vector2(5.0, 2.4), Vector2(6.2, 3.8), 9, Vector2(8.4, 2.0), 10, Vector2(5.4, -2.2), 3], [2, Vector2(0.1, -4.0), 3], [0, Vector2(0.1, -6.6), 1], [0, 2], [1, 3]]},
	{"id": "kettle", "name": "The Kettle", "line": "The steam comes out of the spout", "at": Vector2(0.780, -18),
		"stars": [Vector3(-3.6, -5.0, 0.60), Vector3(3.4, -5.0, 0.70), Vector3(4.9, -1.4, 0.50), Vector3(3.0, 2.2, 0.90), Vector3(-3.2, 2.2, 0.80), Vector3(-5.1, -1.4, 0.40), Vector3(-0.1, 3.6, 1.00), Vector3(8.4, 2.8, 0.75), Vector3(-4.4, 5.2, 0.50), Vector3(-0.1, 7.6, 0.50), Vector3(4.2, 5.2, 0.40), Vector3(8.4, 5.4, 0.35), Vector3(9.4, 7.8, 0.30)],
		"strokes": [[4, 5, 0, Vector2(-0.1, -5.6), 1, 2, 3], [4, 6, 3], [2, Vector2(6.8, -0.2), 7], [4, 8, 9, 10, 3], [11, Vector2(9.3, 6.2), Vector2(8.4, 7.0), 12]]},
	{"id": "teacup", "name": "The Teacup", "line": "With a saucer. The kettle is further round", "at": Vector2(0.885, -4),
		"stars": [Vector3(-5.4, 3.2, 1.00), Vector3(5.0, 3.2, 0.80), Vector3(-4.6, -1.4, 0.50), Vector3(4.2, -1.4, 0.60), Vector3(-0.2, -3.9, 0.40), Vector3(8.2, 1.8, 0.70), Vector3(-7.6, -4.6, 0.45), Vector3(7.2, -4.6, 0.50), Vector3(-1.4, 5.2, 0.30), Vector3(-0.4, 8.6, 0.35)],
		"strokes": [[0, 2, 4, 3, 1], [0, Vector2(-0.2, 2.5), 1], [0, Vector2(-0.2, 3.9), 1], [1, Vector2(7.0, 3.0), 5, Vector2(6.8, -0.4), 3], [6, Vector2(-4.0, -5.6), Vector2(-0.2, -5.9), Vector2(3.8, -5.6), 7], [8, Vector2(-2.0, 6.2), Vector2(-0.6, 7.2), 9]]},
	{"id": "turtle", "name": "The Turtle", "line": "Its tail is the smallest star", "at": Vector2(0.160, 62),
		"stars": [Vector3(-5.2, -0.8, 0.60), Vector3(-3.0, 3.0, 0.50), Vector3(0.6, 4.6, 1.00), Vector3(4.0, 2.6, 0.50), Vector3(5.2, -0.8, 0.60), Vector3(9.4, 2.0, 0.80), Vector3(8.4, -0.6, 0.45), Vector3(-3.6, -3.6, 0.50), Vector3(3.6, -3.6, 0.70), Vector3(-7.6, -1.8, 0.35), Vector3(0.2, 1.0, 0.40)],
		"strokes": [[0, 1, 2, 3, 4], [0, Vector2(0.0, -1.6), 4], [4, Vector2(6.4, 1.0), Vector2(7.6, 2.6), 5, Vector2(9.6, 0.4), 6, Vector2(6.6, -1.4), 4], [0, Vector2(-5.2, -2.8), 7, Vector2(-2.4, -3.0), Vector2(-2.4, -1.4)], [4, Vector2(4.9, -3.0), 8, Vector2(2.5, -3.0), Vector2(2.4, -1.4)], [0, 9], [1, 10, 3], [10, Vector2(0.1, -1.6)]]},
	{"id": "lantern", "name": "The Lantern", "line": "The star in the middle is the flame", "at": Vector2(0.660, 64),
		"stars": [Vector3(0.0, 9.0, 0.70), Vector3(-2.6, 4.8, 0.50), Vector3(2.6, 4.8, 0.50), Vector3(-4.4, 2.6, 0.60), Vector3(4.4, 2.6, 0.60), Vector3(-3.8, -4.2, 0.60), Vector3(3.8, -4.2, 0.60), Vector3(-4.6, -6.2, 0.40), Vector3(4.6, -6.2, 0.40), Vector3(0.0, 1.0, 1.00), Vector3(0.0, -2.6, 0.35)],
		"strokes": [[1, Vector2(-2.4, 7.4), 0, Vector2(2.4, 7.4), 2], [1, Vector2(0.0, 5.3), 2], [3, Vector2(-3.8, 4.2), 1], [4, Vector2(3.8, 4.2), 2], [3, Vector2(0.0, 3.0), 4], [3, Vector2(-5.2, -0.8), 5], [4, Vector2(5.2, -0.8), 6], [5, Vector2(0.0, -4.6), 6], [7, Vector2(0.0, -6.6), 8], [5, 7], [6, 8], [10, Vector2(-1.7, -1.4), Vector2(-0.9, 0.0), 9, Vector2(0.9, 0.0), Vector2(1.7, -1.4), 10]]},
]

## Loners anybody may name, besides the ones in the pictures: so many, spread over the sky.
const LONERS := 36

static var _stars: Array = []         # every star that can have a name: [direction, how bright]
static var _first: PackedInt32Array   # where each picture's stars begin in that list


# ------------------------------------------------------------------ how it turns

## The whole sky, from its own space (the pole is up) into the world.
static func turn(now := Clock.now) -> Basis:
	var day := now / Clock.DAY
	var part := fposmod(day, 1.0)
	var round_ := floorf(day) / YEAR * 360.0 + (part - 0.84) / (1.0 - Clock.NIGHT_AT) * NIGHT_TURN
	return Basis(Vector3.RIGHT, deg_to_rad(POLE - 90.0)) * Basis(Vector3.UP, -deg_to_rad(round_))


## A place on the ball: how far round, 0 to 1, and degrees up.
static func spot(round_: float, up: float) -> Vector3:
	var a := round_ * TAU
	var d := deg_to_rad(up)
	return Vector3(cos(d) * sin(a), sin(d), cos(d) * cos(a))


## The flat page a picture is drawn on, laid against the ball: x to the right for whoever looks up.
static func page(i: int) -> Basis:
	var at: Vector2 = PICTURES[i].at
	var middle := spot(at.x, at.y)
	var up := (Vector3.UP - middle * middle.y).normalized()
	if at.y > 45.0:
		up = -up                          # the ones by the pole stand upright over it, not under it
	return Basis(middle.cross(up), up, middle)


static func on_page(page_: Basis, p: Vector2) -> Vector3:
	return (page_.z + page_.x * deg_to_rad(p.x) + page_.y * deg_to_rad(p.y)).normalized()


static func index_of(id: String) -> int:
	for i in PICTURES.size():
		if PICTURES[i].id == id:
			return i
	return -1


# ------------------------------------------------------------------ the stars

## Those with a number, which can have a name: the pictures' own, then the loners.
static func named() -> Array:
	if _stars.is_empty():
		for i in PICTURES.size():
			_first.append(_stars.size())
			var sheet := page(i)
			for s: Vector3 in PICTURES[i].stars:
				_stars.append([on_page(sheet, Vector2(s.x, s.y)), s.z])
		var rng := RandomNumberGenerator.new()
		rng.seed = 419
		while _stars.size() < _first[-1] + PICTURES[-1].stars.size() + LONERS:
			var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
			if d.y > -0.62 and nearest_picture(d).y > REACH + 5.0 and _alone(d, 7.0):
				_stars.append([d, rng.randf_range(0.55, 0.95)])
	return _stars


static func _alone(d: Vector3, degrees: float) -> bool:
	for s: Array in _stars:
		if d.dot(s[0]) > cos(deg_to_rad(degrees)):
			return false
	return true


## x is which picture is closest to a direction, y how many degrees off.
static func nearest_picture(d: Vector3) -> Vector2:
	var best := Vector2(-1, 999)
	for i in PICTURES.size():
		var at: Vector2 = PICTURES[i].at
		var off := rad_to_deg(acos(clampf(d.dot(spot(at.x, at.y)), -1.0, 1.0)))
		if off < best.y:
			best = Vector2(i, off)
	return best


static func first(picture: int) -> int:
	named()
	return _first[picture]


## All of them in one mesh: a small square each, that the shader turns to us and makes round.
static func field() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var tones: Array[Color] = [Color("dfeaff"), Color("dfeaff"), Color("fff3dc"), Color("ffe2c8"), Color("cfe0ff")]
	var add := func(d: Vector3, bright: float, c: Color) -> void:
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			verts.append(d * FAR)
			uvs.append(q)
			cols.append(Color(c.r, c.g, c.b, bright))
	for s: Array in named():
		add.call(s[0], 0.42 + 0.58 * float(s[1]), Color("fff4dc"))
	var n := 0
	while n < FIELD:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var near := nearest_picture(d)
		var bright := pow(rng.randf(), 2.2) * 0.42
		n += 1
		# Few and small between the lines of a picture, so its own stars stand out.
		if near.y < REACH and (rng.randf() < 0.55 or not _alone(d, 1.1)):
			continue
		add.call(d, bright * (0.5 if near.y < REACH else 1.0), tones[rng.randi() % tones.size()])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# ------------------------------------------------------------------ the lines

## Every stroke of a picture as points on its page.
static func strokes(i: int, steps := 9) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for stroke: Array in PICTURES[i].strokes:
		var points := PackedVector2Array()
		for p: Variant in stroke:
			var s: Vector3 = PICTURES[i].stars[p] if p is int else Vector3.ZERO
			points.append(Vector2(s.x, s.y) if p is int else p)
		out.append(_smooth(points, steps))
	return out


## A line that runs softly through all the points and never makes a loop between two.
static func _smooth(points: PackedVector2Array, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var closed := points[0] == points[-1]
	for i in points.size() - 1:
		var b := points[i]
		var c := points[i + 1]
		var a := points[i - 1] if i > 0 else (points[-2] if closed else b * 2.0 - c)
		var d := points[i + 2] if i + 2 < points.size() else (points[1] if closed else c * 2.0 - b)
		var t1 := sqrt(maxf(a.distance_to(b), 0.0001))
		var t2 := t1 + sqrt(maxf(b.distance_to(c), 0.0001))
		var t3 := t2 + sqrt(maxf(c.distance_to(d), 0.0001))
		for k in steps:
			var t := lerpf(t1, t2, float(k) / steps)
			var p := a.lerp(b, t / t1)
			var q := b.lerp(c, (t - t1) / (t2 - t1))
			var r := c.lerp(d, (t - t2) / (t3 - t2))
			out.append(p.lerp(q, t / t2).lerp(q.lerp(r, (t - t1) / (t3 - t1)), (t - t1) / (t2 - t1)))
	out.append(points[-1])
	return out


## A picture's lines as a mesh. Each point knows the way on, so the shader can give the line its
## width, and how far along the whole drawing it is, so it can be drawn while you watch.
static func lines(i: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var ways := PackedVector3Array()
	var uvs := PackedVector2Array()
	var sheet := page(i)
	var all := strokes(i)
	var long := 0.0
	for line in all:
		for k in line.size() - 1:
			long += line[k].distance_to(line[k + 1])
	var done := 0.0
	for line in all:
		for k in line.size() - 1:
			var step := line[k].distance_to(line[k + 1])
			var a := on_page(sheet, line[k])
			var b := on_page(sheet, line[k + 1])
			var way := (b - a).normalized()
			var before := (a - on_page(sheet, line[k - 1])).normalized() if k > 0 else way
			var after := (on_page(sheet, line[k + 2]) - b).normalized() if k + 2 < line.size() else way
			for q: Array in [[a, before + way, -1.0, 0.0], [b, way + after, 1.0, 1.0], [b, way + after, -1.0, 1.0], [a, before + way, -1.0, 0.0], [a, before + way, 1.0, 0.0], [b, way + after, 1.0, 1.0]]:
				verts.append((q[0] as Vector3) * FAR)
				ways.append((q[1] as Vector3).normalized())
				uvs.append(Vector2(q[2], (done + step * float(q[3])) / long))
			done += step
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = ways
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## One straight line across a page of the sky, for a star that falls.
static func streak(sheet: Basis, way: Vector2) -> ArrayMesh:
	var verts := PackedVector3Array()
	var ways := PackedVector3Array()
	var uvs := PackedVector2Array()
	for k in 12:
		var a := on_page(sheet, way * (k / 12.0))
		var b := on_page(sheet, way * ((k + 1) / 12.0))
		for q: Array in [[a, -1.0, k / 12.0], [b, 1.0, (k + 1) / 12.0], [b, -1.0, (k + 1) / 12.0], [a, -1.0, k / 12.0], [a, 1.0, k / 12.0], [b, 1.0, (k + 1) / 12.0]]:
			verts.append((q[0] as Vector3) * FAR)
			ways.append((b - a).normalized())
			uvs.append(Vector2(q[1], q[2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = ways
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
