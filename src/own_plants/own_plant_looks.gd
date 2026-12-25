class_name OwnPlantLooks
## How the plants look that people grew themselves. One body for every shape, dressed as the crop
## it comes from: a square melon keeps its stripes and its stalk, a carrot like a star its leaves.
## In the bed they're drawn with shaders/own_plants.gdshader, which moves what has a quirk.

const PALE := Color("b9d27e")
const DARK := Color("3a2a30")
const STRAW := Color("eccb84")
const COLUMNS := 24
const ROWS := 14
const AROUND := 2.399963

static var _meshes := {}
static var _paint: ShaderMaterial


static func material() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shaders/own_plants.gdshader")
	return _paint


## What everything here is put together in: triangles, and what each hangs from and does.
class Heap:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var moves := PackedFloat32Array()
	var hold := Vector3.ZERO
	var part := 0.0
	var shine := 0.0                     # how much of the paint glows

	func soft(s: Soft) -> void:
		_add(s.verts, s.norms, s.cols)

	func kit(k: MeshKit) -> void:
		_add(k.verts, k.norms, k.cols)

	func _add(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray) -> void:
		verts.append_array(v)
		norms.append_array(n)
		cols.append_array(c)
		_mark()

	func _mark() -> void:
		var four := PackedFloat32Array([hold.x, hold.y, hold.z, part])
		var more := PackedFloat32Array()
		for i in verts.size() - moves.size() / 4:
			more.append_array(four)
		moves.append_array(more)

	func commit() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_CUSTOM0] = moves
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		return mesh


# ------------------------------------------------------------------ the shapes

const PILLOWS := [OwnPlants.Shape.STAR, OwnPlants.Shape.HEART]

## Half as wide, high and deep as this, for a size of 1.
const BUILD := {"potato": Vector3(1.12, 0.84, 0.90), "tomato": Vector3(1.0, 0.86, 1.0), "pumpkin": Vector3(1.06, 0.80, 1.06), "carrot": Vector3(0.58, 1.42, 0.58), "pea": Vector3.ONE,
	"sweetcorn": Vector3(0.60, 1.25, 0.60), "radish": Vector3(0.96, 0.96, 0.96), "kale": Vector3(0.95, 0.90, 0.95), "melon": Vector3(1.0, 0.93, 1.0)}
const LONG_ONES := ["carrot", "sweetcorn"]


static func _outline(shape: int, t: float) -> Vector2:
	if shape == OwnPlants.Shape.HEART:
		return Vector2(1.02 * pow(sin(t), 3.0), (13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) / 15.5 + 0.08)
	var c := (cos(5.0 * t) + 1.0) * 0.5
	return Vector2(sin(t), cos(t)) * (0.60 + 0.56 * pow(c, 1.35))


## A point of the body: `d` points at it from the middle, or for a star or a heart x is how far
## round its edge and y how far from the front.
static func _point(base: String, shape: int, d: Vector3) -> Vector3:
	var build: Vector3 = BUILD[base]
	var slim: bool = base in LONG_ONES
	match shape:
		OwnPlants.Shape.STAR, OwnPlants.Shape.HEART:
			var o := _outline(shape, d.x) * pow(maxf(0.0, sin(d.y)), 0.82)
			return Vector3(o.x, o.y * (1.12 if slim else 1.0), cos(d.y) * 0.50)
		OwnPlants.Shape.SQUARE:
			var n := 7.0
			d /= pow(pow(absf(d.x), n) + pow(absf(d.y), n) + pow(absf(d.z), n), 1.0 / n)
			build = Vector3(0.62, 1.12, 0.62) if slim else Vector3(0.86, 0.84, 0.86)
		OwnPlants.Shape.ROUND:
			build = Vector3.ONE * 0.94
		OwnPlants.Shape.LONG:
			build = Vector3(0.60, 1.45, 0.60)
	var p := d * build
	var high := p.y / build.y
	var flat := Vector2(p.x, p.z)
	match base:
		"carrot" when shape in [OwnPlants.Shape.USUAL, OwnPlants.Shape.TINY, OwnPlants.Shape.CHAIR]:
			# Broad shoulders, then thinner all the way down, with a ring here and there.
			var fat := sqrt(maxf(0.0, 1.0 - pow((high - 0.56) / 0.44, 2.0))) if high > 0.56 else lerpf(1.0, 0.18, pow((0.56 - high) / 1.56, 0.95)) * smoothstep(-1.02, -0.90, high)
			flat = Vector2(d.x, d.z).normalized() * build.x * fat
			p.y -= 0.07 * build.y * smoothstep(0.42, 0.0, flat.length() / build.x) * float(high > 0.8)
		"carrot":
			var taper := (0.46 if shape == OwnPlants.Shape.ROUND else 0.66) * smoothstep(0.55, -1.0, high)
			flat *= 1.0 - taper + 0.03 * sin(high * 17.0)
			p.y -= 0.14 * build.y * smoothstep(0.75, 1.0, high)
		"pumpkin":
			flat *= 1.0 + 0.085 * cos(atan2(d.z, d.x) * 8.0) * sqrt(maxf(0.0, 1.0 - high * high))
			p.y -= 0.24 * build.y * smoothstep(0.62, 0.0, flat.length() / build.x) * float(high > 0.0)
		"tomato":
			flat *= 1.0 + 0.03 * cos(atan2(d.z, d.x) * 5.0) * smoothstep(-0.3, 0.9, high)
			p.y -= 0.10 * build.y * smoothstep(0.55, 0.0, flat.length() / build.x) * float(high > 0.0)
		"sweetcorn":
			flat *= 1.0 - 0.28 * smoothstep(0.2, 1.0, high)
		"potato":
			var bump := 1.0 + 0.05 * sin(d.x * 4.1 + 0.6) * cos(d.z * 3.7 + d.y * 2.0) + 0.035 * sin(d.y * 6.3 + d.x * 2.0)
			flat *= bump
			p.y *= bump
	return Vector3(flat.x, p.y, flat.y)


## Little ones need fewer triangles, there are more of them.
static func _small(g: Dictionary) -> bool:
	return g.shape == OwnPlants.Shape.TINY or g.has("small")


## Its surface as rows of points, from the top down, or from the front to the back.
static func _rows(g: Dictionary) -> Array:
	var out: Array = []
	var twist := 0.085 if g.pattern == OwnPlants.Pattern.SWIRLED else 0.0
	if g.shape == OwnPlants.Shape.SPIRAL:
		return _curl(g.base, _small(g))
	var pillow: bool = g.shape in PILLOWS
	var small := _small(g)
	var columns := 30 if pillow else (16 if small else COLUMNS)
	var many := (11 if g.shape == OwnPlants.Shape.SQUARE else 8) if small else ROWS
	for i in many + 1:
		var row: Array[Vector3] = []
		var tilt := PI * i / many
		if g.shape == OwnPlants.Shape.SQUARE:
			tilt = PI * (0.5 + 0.5 * signf(i - many * 0.5) * pow(absf(i - many * 0.5) / (many * 0.5), 0.82))      # more of them at the edges
		for j in columns:
			var a := TAU * j / columns + twist * i
			row.append(_point(g.base, g.shape, Vector3(a, tilt, 0) if pillow else Vector3(cos(a) * sin(tilt), cos(tilt), sin(a) * sin(tilt))))
		out.append(row)
	return out


## A corkscrew: a fat tube going round and down. Each row is one ring of it.
static func _curl(base: String, small := false) -> Array:
	var out: Array = []
	var slim: bool = base in LONG_ONES
	var steps := 26 if small else 46
	var sides := 7 if small else 12
	for i in steps + 1:
		var u := float(i) / steps
		var ends := pow(maxf(0.0, sin(PI * clampf(u, 0.0, 1.0))), 0.42)
		var fat := (0.30 if not slim else 0.27) * ends * (1.0 - (0.45 if base == "carrot" else 0.0) * u)
		var at := _curl_at(u, slim)
		var along := (_curl_at(u + 0.01, slim) - _curl_at(u - 0.01, slim)).normalized()
		var side := along.cross(Vector3.UP).normalized()
		var up := side.cross(along)
		var row: Array[Vector3] = []
		for j in sides:
			var a := TAU * j / sides
			row.append(at + (side * cos(a) + up * sin(a)) * fat)
		out.append(row)
	return out


static func _curl_at(u: float, slim: bool) -> Vector3:
	var a := u * TAU * 2.3 + 0.6
	var wide := lerpf(0.40, 0.50, sin(PI * clampf(u, 0.0, 1.0))) * (0.8 if slim else 1.0)
	return Vector3(cos(a) * wide, lerpf(0.78, -0.78, u) * (1.3 if slim else 1.0), sin(a) * wide)


## A point on its front, for a face: x and y from -1 to 1 across it, and which way that looks.
static func _front(g: Dictionary, x: float, y: float) -> Vector3:
	if g.shape in PILLOWS:
		var t := atan2(x, y)
		var far := Vector2(x, y).length() / maxf(0.1, _outline(g.shape, t).length())
		return _point(g.base, g.shape, Vector3(t, asin(clampf(pow(far, 1.0 / 0.82), 0.0, 1.0)), 0))
	if g.shape == OwnPlants.Shape.SPIRAL:
		var slim: bool = g.base in LONG_ONES
		var u := (0.25 + 1.0 - 0.6 / TAU) / 2.3
		var at := _curl_at(u, slim)
		return at + Vector3(x * 0.62, y * 0.42, 0.27 * sqrt(maxf(0.0, 1.0 - pow(y * 1.2, 2.0))) - 0.25 * x * x)
	return _point(g.base, g.shape, Vector3(x, y, sqrt(maxf(0.02, 1.0 - x * x - y * y))).normalized())


# ------------------------------------------------------------------ one fruit

## The body of one with its paint, sitting at `at`. Returns [top, bottom] of it, on the plant.
static func _body(h: Heap, g: Dictionary, at: Vector3, size: float, turn := Basis.IDENTITY, ripe := 1.0) -> Array:
	var rows := _rows(g)
	var main: Color = OwnPlants.COLORS[g.color][1] if g.color > 0 else OwnPlants.USUAL[g.base][1]
	var other: Color = OwnPlants.COLORS[g.color2][1] if g.color2 > 0 else main.darkened(0.18)
	main = _unripe(main, ripe)
	other = _unripe(other, ripe)
	var to := Transform3D(turn * Basis.from_scale(Vector3.ONE * size), at)
	var low := INF
	var high := -INF
	var tip := at
	var foot := at
	var moved: Array = []
	for row: Array in rows:
		var line: Array[Vector3] = []
		for p: Vector3 in row:
			var q := to * p
			line.append(q)
			if q.y > high:
				high = q.y
				tip = q
			if q.y < low:
				low = q.y
				foot = q
		moved.append(line)
	if g.shape != OwnPlants.Shape.SPIRAL:
		tip = to * (_point(g.base, g.shape, Vector3(0, PI * 0.5, 0)) if g.shape in PILLOWS else _point(g.base, g.shape, Vector3.UP))
	var glow := 1.0 - h.shine * ripe
	var many: int = moved[0].size()
	var soft := Soft.new()
	var tube: bool = g.shape == OwnPlants.Shape.SPIRAL
	if tube:
		_tube(soft, moved, func(i: int, j: int) -> Color: return _shade(g, main, other, i, j, moved.size() - 1, many, glow))
	else:
		soft.sheet(moved, func(i: int, j: int) -> Color: return _shade(g, main, other, i, j, moved.size() - 1, many, glow), at, true, false)
	if ripe > 0.95:
		_marks(soft, g, moved, main, other, glow, size)
	h.soft(soft)
	return [tip, foot]


## A bud is pale green, a young one its own colour but milky.
static func _unripe(c: Color, ripe: float) -> Color:
	return c if ripe > 0.95 else (PALE.lerp(c, 0.08) if ripe < 0.3 else c.lerp(Color("f4f6df"), 0.48))


## Soft.sheet looks from one middle outwards, a tube has one in every ring.
static func _tube(s: Soft, rows: Array, paint: Callable) -> void:
	var middles: Array[Vector3] = []
	for row: Array in rows:
		var sum := Vector3.ZERO
		for p: Vector3 in row:
			sum += p
		middles.append(sum / row.size())
	for i in rows.size() - 1:
		var many: int = rows[i].size()
		for j in many:
			var k := (j + 1) % many
			var c: Color = paint.call(i, j)
			for tri: Array in [[[i, j], [i, k], [i + 1, k]], [[i, j], [i + 1, k], [i + 1, j]]]:
				var p: Array[Vector3] = []
				var n: Array[Vector3] = []
				for corner: Array in tri:
					var q: Vector3 = rows[corner[0]][corner[1]]
					var out := q - middles[corner[0]]
					if out.length_squared() < 1e-9:
						out = middles[corner[0]] - middles[clampi(corner[0] + (1 if corner[0] == 0 else -1), 0, rows.size() - 1)]
					p.append(q)
					n.append(out.normalized())
				var face := (p[2] - p[0]).cross(p[1] - p[0])
				if face.length_squared() < 1e-14:
					continue
				if face.dot(n[0] + n[1] + n[2]) < 0.0:
					p = [p[0], p[2], p[1]]
					n = [n[0], n[2], n[1]]
				s.verts.append_array(p)
				s.norms.append_array(n)
				s.cols.append_array([c, c, c])


static func _shade(g: Dictionary, main: Color, other: Color, i: int, j: int, rows: int, columns: int, glow: float) -> Color:
	var c := main
	var pillow: bool = g.shape in PILLOWS
	var tube: bool = g.shape == OwnPlants.Shape.SPIRAL
	match int(g.pattern):
		OwnPlants.Pattern.STRIPED, OwnPlants.Pattern.SWIRLED:
			c = other if (i / 4 if tube else j * 12 / columns) % 2 == 1 else main
		OwnPlants.Pattern.DIPPED:
			var under := cos(TAU * (j + 0.5) / columns) < 0.0 if pillow else i >= int(rows * 0.54)
			c = other if under else main
		_:
			match g.base:
				"melon":
					c = main.darkened(0.30) if (i / 3 if tube else j * 16 / columns) % 2 == 1 else main
				"pumpkin":
					c = main.darkened(0.10) if (i / 3 if tube else j * 16 / columns) % 2 == 1 else main
				"carrot":
					c = main.darkened(0.12) if tube and i % 7 == 3 else main
				"sweetcorn":
					c = main.lightened(0.16) if (i + j) % 2 == 0 else main
				"radish":
					c = main.lerp(Color("fff4f0"), 0.75) if not pillow and not tube and i >= rows - 3 else main
	return Color(c.r, c.g, c.b, glow)


## Spots and stars lie on the skin, each its own little round thing.
static func _marks(s: Soft, g: Dictionary, rows: Array, main: Color, other: Color, glow: float, size: float) -> void:
	var spotted: bool = g.pattern in [OwnPlants.Pattern.SPOTTED, OwnPlants.Pattern.STARRY]
	if g.base == "carrot" and not g.shape in PILLOWS and g.shape != OwnPlants.Shape.SPIRAL and not spotted:
		_creases(s, rows, Color(main.darkened(0.24), glow), size)
	if not spotted and g.base != "potato":
		return
	var c := Color(other.r, other.g, other.b, glow) if spotted else Color(main.darkened(0.22), glow)
	var many: int = rows[0].size()
	var tube: bool = g.shape == OwnPlants.Shape.SPIRAL
	var small := _small(g)
	var count := (15 if tube else (8 if small else 17)) if spotted else (2 if small else 6)
	for n in count:
		var i := int(lerpf(2.0, rows.size() - 3.0, (n + 0.5) / count))
		var j := int(n * 0.381966 * many) % many
		var p: Vector3 = rows[i][j]
		var right: Vector3 = rows[i][(j + 1) % many] - rows[i][posmod(j - 1, many)]
		var down: Vector3 = rows[i + 1][j] - rows[i - 1][j]
		var out := down.cross(right).normalized()
		var middle := Vector3.ZERO
		for q: Vector3 in (rows[i] if tube else rows[0] + rows[-1] + rows[rows.size() / 2]):
			middle += q / float(many if tube else many * 3)
		if out.dot(p - middle) < 0.0:
			out = -out
		if out.length_squared() < 0.5:
			continue
		var side := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
		var turn := Basis(side, out, side.cross(out))
		var r := size * (0.13 if tube else 0.17) * (0.8 + 0.4 * fposmod(n * 0.618, 1.0)) * (1.0 if spotted else 0.38)
		if g.pattern == OwnPlants.Pattern.STARRY:
			_star(s, p, r * 1.35, c, turn)
		else:
			s.ball(p, Vector3(r, r * 0.22, r), c, turn, 4 if small else 5)


## The short lines round a carrot, none of them all the way.
static func _creases(s: Soft, rows: Array, c: Color, size: float) -> void:
	var many: int = rows[0].size()
	for n in 9:
		var i := clampi(int(rows.size() * (0.26 + 0.068 * n)), 1, rows.size() - 2)
		var j := int(n * 0.381966 * many) % many
		var p: Vector3 = rows[i][j]
		var right: Vector3 = (rows[i][(j + 1) % many] - rows[i][posmod(j - 1, many)]).normalized()
		var down: Vector3 = (rows[i + 1][j] - rows[i - 1][j]).normalized()
		var out := down.cross(right).normalized()
		s.ball(p, Vector3(0.13 - 0.007 * n, 0.018, 0.012) * size, c, Basis(right, -down, out).orthonormalized(), 5)


## A flat little star lying on the skin, y away from it.
static func _star(s: Soft, at: Vector3, r: float, c: Color, turn: Basis) -> void:
	var tip := at + turn.y * r * 0.16
	for i in 10:
		var a := TAU * i / 10.0
		var b := TAU * (i + 1) / 10.0
		var p := at + turn * Vector3(cos(a), 0.0, sin(a)) * r * (1.0 if i % 2 == 0 else 0.46)
		var q := at + turn * Vector3(cos(b), 0.0, sin(b)) * r * (0.46 if i % 2 == 0 else 1.0)
		s.verts.append_array([tip, p, q] if (q - tip).cross(p - tip).dot(turn.y) > 0.0 else [tip, q, p])
		s.norms.append_array([turn.y, turn.y, turn.y])
		s.cols.append_array([c, c, c])


## What the crop has on top: its leaves, its stalk, its silk. `up` points away from the fruit.
static func _crown(k: MeshKit, s: Soft, g: Dictionary, at: Vector3, size: float, foot: Vector3) -> void:
	var green := GardenLooks.GREEN
	var base: String = g.base
	if g.shape == OwnPlants.Shape.STAR:
		at.y -= size * 0.20              # a little down its point, which is thin up there
	if g.shape == OwnPlants.Shape.TINY:
		var high := base in ["carrot", "radish"]
		for i in 4:
			GardenLooks._leaf(k, at + Vector3.UP * size * (0.32 if high else 0.02), i * TAU / 4.0 + 0.3, size * 0.66, size * 0.22, green if high else GardenLooks.DEEP)
		k.rod(at - Vector3.UP * size * 0.05, at + Vector3.UP * size * 0.36, size * 0.08, size * 0.06, 5, green)
		return
	match base:
		"tomato":
			if g.shape in PILLOWS or g.shape == OwnPlants.Shape.SPIRAL:
				for i in 5:
					GardenLooks._leaf(k, at + Vector3.UP * size * 0.02, i * TAU / 5.0, size * 0.62, size * 0.16, GardenLooks.DEEP)
			else:
				# Its little star lies on the skin, down into the dimple and over the edge of it.
				for i in 5:
					var a := i * TAU / 5.0 + 0.3
					var before := at
					for j in 4:
						var u := (j + 1) / 4.0
						var skin := _point("tomato", g.shape, Vector3(cos(a) * u * 0.92, 1.0 - 0.28 * u * u, sin(a) * u * 0.92).normalized()) - _point("tomato", g.shape, Vector3.UP)
						var next := at + (skin + Vector3.UP * 0.045) * size
						var wide: float = size * [0.13, 0.17, 0.13, 0.02][j]
						var was: float = size * [0.05, 0.13, 0.17, 0.13][j]
						var side := Vector3(-sin(a), 0, cos(a))
						k.fin(before - side * was, next - side * wide, next + side * wide, GardenLooks.DEEP.lightened(0.05 * (j % 2)))
						k.fin(before - side * was, next + side * wide, before + side * was, GardenLooks.DEEP.lightened(0.05 * (j % 2)))
						before = next
			s.limb(at, at + Vector3(0.05, 0.34, 0.02) * size, size * 0.075, size * 0.06, green.darkened(0.1), true, 6)
		"pumpkin", "melon":
			var bend := at + Vector3(0.07, 0.24, 0.02) * size
			var stalk := Color("8b9a52")
			s.limb(at - Vector3.UP * size * 0.06, bend, size * (0.17 if base == "pumpkin" else 0.09), size * (0.11 if base == "pumpkin" else 0.07), stalk)
			s.limb(bend, bend + Vector3(0.17, 0.12, -0.05) * size, size * (0.11 if base == "pumpkin" else 0.07), size * 0.06, stalk.lightened(0.08))
			var points: Array = []
			var thin: Array = []
			for i in 9:
				var a := i * 0.85
				points.append(bend + Vector3(-0.10 - i * 0.055, 0.03 + 0.07 * sin(a), 0.07 * cos(a)) * size)
				thin.append(size * 0.022)
			s.chain(points, thin, func(_i: int) -> Color: return green)
			GardenLooks._leaf(k, at + Vector3(0.02, 0.05, 0.02) * size, 2.4, size * 0.62, size * 0.24, green)
		"carrot":
			for i in 6:
				var a := i * AROUND
				var tip := at + Vector3(cos(a) * 0.36, 0.72 + 0.10 * (i % 3), sin(a) * 0.36) * size
				s.limb(at, tip, size * 0.045, size * 0.020, green, false, 5)
				for j in 4:
					var spot := at.lerp(tip, 0.45 + j * 0.18)
					for side: float in [-1.0, 1.0]:
						s.ball(spot + Vector3(cos(a + side * 1.4), 0.25, sin(a + side * 1.4)) * size * 0.10, Vector3(0.105, 0.05, 0.065) * size, green.lightened(0.05 * (j % 3)), Basis(Vector3.UP, -a - side * 1.4), 4)
		"potato":
			for i in 2:
				GardenLooks._leaf(k, at, 0.5 + i * PI, size * 0.42, size * 0.15, green.lightened(0.08 * i))
			s.limb(at - Vector3.UP * size * 0.03, at + Vector3(0, 0.12, 0) * size, size * 0.045, size * 0.035, green)
		"sweetcorn":
			var fat: float = 0.80 if g.shape in [0, OwnPlants.Shape.LONG, OwnPlants.Shape.TINY, OwnPlants.Shape.CHAIR] else (1.12 if g.shape in [OwnPlants.Shape.ROUND, OwnPlants.Shape.SQUARE] else 0.62)
			for i in 4 if not g.has("lying") else 0:
				var a := i * TAU / 4.0 + 0.5
				var out := Vector3(cos(a), 0, sin(a))
				s.drop(foot - Vector3.UP * size * 0.10, foot + (out * fat + Vector3.UP * (1.22 + 0.16 * (i % 2))) * size, size * 0.44, size * 0.13, FieldCropLooks.HUSK.lightened(0.05 * i), true, out)
			for i in 7:
				var a := i * AROUND
				s.limb(at - Vector3.UP * size * 0.05, at + Vector3(cos(a) * 0.15, 0.20 + 0.05 * (i % 2), sin(a) * 0.15) * size, size * 0.03, size * 0.018, FieldCropLooks.SILK, false, 5)
		"radish":
			for i in 5:
				var a := i * AROUND
				var tip := at + Vector3(cos(a) * 0.40, 0.50 + 0.08 * (i % 2), sin(a) * 0.40) * size
				s.limb(at, tip, size * 0.05, size * 0.035, FieldCropLooks.RADISH.lerp(green, 0.6), false, 6)
				s.ball(tip + Vector3(cos(a) * 0.14, 0.05, sin(a) * 0.14) * size, Vector3(0.30, 0.07, 0.19) * size, FieldCropLooks.RADISH_LEAF.lightened(0.05 * (i % 3)), Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.35), 6)
			s.drop(foot + Vector3.UP * size * 0.10, foot - Vector3.UP * size * 0.34, size * 0.10, size * 0.10, Color("fbeef0"))


static func _hat(s: Soft, at: Vector3, size: float) -> void:
	var tip := Basis(Vector3.BACK, -0.20) * Basis(Vector3.RIGHT, 0.10)
	s.ball(at, Vector3(0.80, 0.055, 0.80) * size, STRAW, tip, 9)
	s.ring(at, Vector2.ONE * size * 0.78, size * 0.05, STRAW.darkened(0.10), tip, 0.8)
	s.ball(at + tip * Vector3(0, 0.16, 0) * size, Vector3(0.45, 0.36, 0.45) * size, STRAW.lightened(0.10), tip, 10)
	s.ring(at + tip * Vector3(0, 0.11, 0) * size, Vector2.ONE * size * 0.445, size * 0.075, Color("dc6a58"), tip, 0.9)


## Two eyes and a mouth: asleep and pleased, or a little surprised.
static func _face(s: Soft, g: Dictionary, to: Transform3D, size: float, purring: bool) -> void:
	var lift := 0.0 if g.shape in PILLOWS or g.shape == OwnPlants.Shape.SPIRAL or g.base == "pea" else (0.30 if g.base == "carrot" else 0.20)      # people look down at it
	var on := func(x: float, y: float) -> Transform3D:
		var level := to.basis.orthonormalized().transposed() * Vector3(x, y + lift, 0)      # upright, also on one that lies on its side
		x = level.x
		y = level.y
		var p := _front(g, x, y)
		var out := (_front(g, x + 0.05, y) - _front(g, x - 0.05, y)).cross(_front(g, x, y + 0.05) - _front(g, x, y - 0.05)).normalized()
		if out.z < 0.0:
			out = -out
		var away := (to.basis * out).normalized()
		var right := Vector3.UP.cross(away).normalized()
		return Transform3D(Basis(right, away.cross(right), away), to * (p + out * 0.012))
	for side: float in [-1.0, 1.0]:
		var eye: Transform3D = on.call(side * 0.30, 0.14)
		eye.basis = eye.basis.orthonormalized()
		if purring:
			s.arc(eye, Vector2(0.105, 0.085) * size, 0.15, PI - 0.15, size * 0.030, DARK)
		else:
			s.ball(eye.origin, Vector3(0.085, 0.105, 0.05) * size, DARK, eye.basis, 7)
			s.ball(eye * (Vector3(0.028, 0.040, 0.043) * size), Vector3.ONE * 0.027 * size, Color.WHITE, eye.basis, 4)
		var cheek: Transform3D = on.call(side * 0.46, -0.06)
		s.ball(cheek.origin, Vector3(0.095, 0.060, 0.022) * size, Color("f58d8d"), cheek.basis.orthonormalized(), 6)
	var mouth: Transform3D = on.call(0.0, -0.05)
	mouth.basis = mouth.basis.orthonormalized()
	if purring:
		for side: float in [-1.0, 1.0]:
			s.arc(mouth.translated_local(Vector3(side * 0.055, 0, 0) * size), Vector2(0.055, 0.050) * size, PI, TAU, size * 0.022, DARK, 5)
	else:
		s.ball(mouth.origin, Vector3(0.050, 0.062, 0.030) * size, Color("8a3a42"), mouth.basis, 6)


## One whole fruit: body, crown, face, hat, curls of smell. `at` is its middle.
static func _fruit(h: Heap, g: Dictionary, at: Vector3, size: float, turn: Basis, own: float, hold_low := false, crown := true) -> Array:
	var quirk: int = g.quirk
	h.shine = 0.46 if quirk == OwnPlants.Quirk.GLOWS else 0.0
	h.part = (quirk if quirk in [2, 3, 4, 5] else 1) + own
	var before := h.verts.size()
	var ends: Array = [at, at]
	if g.base == "kale":
		ends = _leafy(h, g, at, size, turn)
	else:
		ends = _body(h, g, at, size, turn)
	var s := Soft.new()
	var k := MeshKit.new()
	if quirk == OwnPlants.Quirk.HAT:
		_hat(s, ends[0] + turn.y * size * (0.02 if g.shape != OwnPlants.Shape.HEART else 0.12), size * (0.62 if g.base in LONG_ONES else 0.86))
	elif crown:
		_crown(k, s, g, ends[0], size, Vector3(at.x, ends[1].y, at.z))
	if quirk in [OwnPlants.Quirk.PURRS, OwnPlants.Quirk.SQUEAKS]:
		_face(s, g, Transform3D(turn * Basis.from_scale(Vector3.ONE * size * (1.09 if g.base == "kale" else 1.0)), at), size, quirk == OwnPlants.Quirk.PURRS)
	h.soft(s)
	h.kit(k)
	# Everything of it hangs from one point, or stands on it.
	var hold: Vector3 = ends[1] if hold_low or quirk in [OwnPlants.Quirk.BOUNCES, OwnPlants.Quirk.PURRS] else ends[0]
	for i in range(before, h.verts.size()):
		h.moves[i * 4] = hold.x
		h.moves[i * 4 + 1] = hold.y
		h.moves[i * 4 + 2] = hold.z
	return ends


## Kale and whatever comes from it is made of frills, in the shape of the thing.
static func _leafy(h: Heap, g: Dictionary, at: Vector3, size: float, turn: Basis, ripe := 1.0) -> Array:
	var plain := g.duplicate()
	plain.pattern = OwnPlants.Pattern.PLAIN
	var fine: bool = g.shape in PILLOWS or g.shape == OwnPlants.Shape.SPIRAL
	var ends := _body(h, plain, at, size * (0.94 if fine else 0.84), turn, ripe)
	var main: Color = _unripe(OwnPlants.COLORS[g.color][1] if g.color > 0 else OwnPlants.USUAL.kale[1], ripe)
	var other: Color = _unripe(OwnPlants.COLORS[g.color2][1], ripe) if g.color2 > 0 else main.lightened(0.10)
	var rows := _rows(plain)
	var to := Transform3D(turn * Basis.from_scale(Vector3.ONE * size * (0.95 if fine else 0.90)), at)
	var s := Soft.new()
	var many: int = rows[0].size()
	var tube: bool = g.shape == OwnPlants.Shape.SPIRAL
	var small := _small(g)
	var count := 64 if fine else (15 if small else 34)
	for n in count:
		var i := clampi(int(lerpf(1.0, rows.size() - 2.0, (n + 0.5) / count)), 1, rows.size() - 2)
		var j := int(n * 0.381966 * many) % many
		var p: Vector3 = rows[i][j]
		var middle := Vector3.ZERO
		if tube:
			for q: Vector3 in rows[i]:
				middle += q / many
		var out := (p - middle).normalized()
		var side := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
		var lit := main
		match int(g.pattern):
			OwnPlants.Pattern.STRIPED, OwnPlants.Pattern.SWIRLED: lit = other if (j * 8 / many) % 2 == 1 else main
			OwnPlants.Pattern.DIPPED: lit = other if p.y < 0.0 else main
			OwnPlants.Pattern.SPOTTED, OwnPlants.Pattern.STARRY: lit = other if n % 4 == 0 else main
			_: lit = main.lightened(0.07 * (n % 3))
		var big := 0.17 if fine else (0.42 if small else 0.31)
		s.ball(to * (p + out * 0.02), Vector3(big, big * 0.52, big * 0.86) * size * (0.85 + 0.25 * fposmod(n * 0.618, 1.0)), Color(lit.r, lit.g, lit.b, 1.0 - h.shine * ripe), turn * Basis(side, out, side.cross(out)) * Basis(Vector3.RIGHT, 0.45), 4 if small or fine else 5)
	h.soft(s)
	return [ends[0] + turn.y * size * 0.14, ends[1]]


## An open pod with three of whatever they are.
static func _pod(h: Heap, g: Dictionary, at: Vector3, size: float, turn: Basis, own: float, ripe := 1.0) -> Array:
	var quirk: int = g.quirk if ripe > 0.95 else 0
	var before := h.verts.size()
	h.shine = 0.46 if quirk == OwnPlants.Quirk.GLOWS else 0.0
	h.part = (quirk if quirk in [2, 3, 4, 5] else 1) + own
	var s := Soft.new()
	var shell := PALE.lerp(Color("86b84f"), ripe)
	var rows: Array = []
	var long_ := 6 if _small(g) else 12
	var round_ := 6 if _small(g) else 10
	for i in long_ + 1:
		var u := float(i) / long_
		var line: Array[Vector3] = []
		var wide := pow(maxf(0.0, sin(PI * u)), 0.55) * 0.62
		for j in round_ + 1:
			var a := lerpf(-1.95, 1.95, float(j) / round_)
			line.append(at + turn * (Vector3(sin(a) * wide * 0.86, (0.5 - u) * 3.5, 0.22 - cos(a) * wide * 0.86 - 0.32 * sin(PI * u))) * size)
		rows.append(line)
	s.sheet(rows, func(i: int, j: int) -> Color: return shell.lightened(0.10) if j in [0, round_ - 1] else shell.darkened(0.03 * (i % 2)), at + turn * Vector3(0, 0, 0.6) * size, false, true)
	var tip := at + turn * Vector3(0, 1.75, -0.02) * size
	s.limb(tip - turn.y * size * 0.06, tip + turn.y * size * 0.34, size * 0.10, size * 0.07, GardenLooks.DEEP, false, 6)
	s.ball(tip, Vector3(0.24, 0.13, 0.20) * size, GardenLooks.GREEN, turn, 4)
	if quirk == OwnPlants.Quirk.HAT:
		_hat(s, tip + turn.y * size * 0.02, size * 0.70)
	h.soft(s)
	for i in 3:
		var pea := g.duplicate()
		pea["small"] = true
		var middle := at + turn * Vector3(0, (1 - i) * 0.98, -0.03) * size
		var r := size * (0.56 if i == 1 else 0.49)
		_body(h, pea, middle, r, turn, ripe)
		if i == 1 and quirk in [OwnPlants.Quirk.PURRS, OwnPlants.Quirk.SQUEAKS]:
			var face := Soft.new()
			_face(face, pea, Transform3D(turn * Basis.from_scale(Vector3.ONE * r), middle), r, quirk == OwnPlants.Quirk.PURRS)
			h.soft(face)
	var foot := at - turn.y * size * 1.75
	var hold := foot if quirk in [OwnPlants.Quirk.BOUNCES, OwnPlants.Quirk.PURRS] else tip
	for i in range(before, h.verts.size()):
		h.moves[i * 4] = hold.x
		h.moves[i * 4 + 1] = hold.y
		h.moves[i * 4 + 2] = hold.z
	return [tip, foot]


# ------------------------------------------------------------------ things in the air round it

## Three little curls that climb from what smells, or notes from what hums.
static func _air(h: Heap, g: Dictionary, at: Vector3, size: float) -> void:
	if not g.quirk in [OwnPlants.Quirk.SMELLS, OwnPlants.Quirk.HUMS]:
		return
	var smell: bool = g.quirk == OwnPlants.Quirk.SMELLS
	h.shine = 0.0
	for i in 3:
		var a := i * TAU / 3.0 + 0.5
		var spot := at + Vector3(cos(a) * 0.95, 0.10 + 0.12 * i, sin(a) * 0.95) * size
		var s := Soft.new()
		if smell:
			var points: Array = []
			var thin: Array = []
			for j in 8:
				var u := j / 7.0
				points.append(spot + Vector3(0.13 * sin(u * 7.0), u * 0.62, 0.03 * cos(u * 5.0)) * size)
				thin.append(size * 0.055 * (0.35 + 0.65 * sin(PI * clampf(u, 0.06, 0.94))))
			s.chain(points, thin, func(_i: int) -> Color: return Color("cdb7e6") if i % 2 == 0 else Color("c9dc8e"))
		else:
			var ink := Color("4d5a94") if i % 2 == 0 else Color("b0567e")
			s.ball(spot, Vector3(0.13, 0.095, 0.08) * size, ink, Basis(Vector3.BACK, 0.4), 6)
			s.limb(spot + Vector3(0.105, 0.02, 0) * size, spot + Vector3(0.105, 0.44, 0) * size, size * 0.028, size * 0.028, ink, true, 6)
			s.drop(spot + Vector3(0.105, 0.44, 0) * size, spot + Vector3(0.27, 0.24, 0) * size, size * 0.075, size * 0.035, ink)
		h.hold = spot
		h.part = OwnPlants.Quirk.SMELLS + i / 3.0
		h.soft(s)


# ------------------------------------------------------------------ the whole plant

## [middle, size, turn] of each fruit in the bed. `low` ones lie or stand on the earth.
static func _spots(g: Dictionary) -> Array:
	var tiny: bool = g.shape == OwnPlants.Shape.TINY
	if g.shape == OwnPlants.Shape.CHAIR:
		return [[Vector3.ZERO, {"potato": 0.235, "carrot": 0.33, "sweetcorn": 0.32, "pea": 0.22}.get(g.base, 0.262), Basis.IDENTITY]]
	var out: Array = []
	var sizes: Array = {"tomato": [0.125, 0.105], "melon": [0.185], "pumpkin": [0.175], "potato": [0.125, 0.10], "carrot": [0.17, 0.135], "sweetcorn": [0.145], "radish": [0.125, 0.105], "kale": [0.20], "pea": [0.106, 0.094]}[g.base]
	if tiny:
		for i in 6:
			var a := i * AROUND + 0.4
			var far := 0.045 + 0.022 * i
			out.append([Vector3(cos(a) * far, 0.05 * (i % 3), sin(a) * far), sizes[0] * 0.40, Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.2 - 0.1 * (i % 4))])
		return out
	if g.shape in PILLOWS and g.base != "pea":
		return [[Vector3(0, 0.02, 0.02), sizes[0] * (1.0 if sizes.size() == 1 else 1.36), Basis(Vector3.BACK, 0.05)]]      # one that can be seen well
	# Two beside each other, just not touching.
	var wide := 0.0
	for row: Array in _rows(g):
		for p: Vector3 in row:
			wide = maxf(wide, absf(p.x))
	if g.base == "pea":
		wide = 0.62
	for i in sizes.size():
		var side := -1.0 if i == 0 else 1.0
		var apart: float = 0.0 if sizes.size() == 1 else (sizes[0] + sizes[1]) * 0.5 * wide * 1.10
		out.append([Vector3(side * apart, 0.09 * i, 0.028 * side), sizes[i], Basis(Vector3.UP, side * 0.16) * Basis(Vector3.BACK, 0.0 if sizes.size() == 1 else side * (-0.10 if g.base != "carrot" else -0.24))])
	return out


## The plant in the bed at a stage from 0 to 4. As a sprout it looks like its crop, so nobody
## knows what it's going to be.
static func plant(id: String, step: int) -> ArrayMesh:
	var key := "%s/%d" % [id, step]
	if not _meshes.has(key):
		_tidy()
		_meshes[key] = _build(OwnPlants.genes(id), step)
	return _meshes[key]


static func _tidy() -> void:
	if _meshes.size() > 420:
		_meshes.clear()


static func _build(g: Dictionary, step: int) -> ArrayMesh:
	var h := Heap.new()
	if step < 2:
		var k := MeshKit.new()
		if g.base == "melon":
			_leaves(k, "melon", 0.24 if step == 0 else 0.5, 0.0)
		else:
			GardenLooks._crop(k, g.base, step)
		h.kit(k)
		return h.commit()
	var ripe := step == 4
	var grown: float = [0.42, 0.74, 1.0][step - 2]
	var small := g.duplicate()
	if not ripe:
		small.quirk = 0
		small.pattern = 0
		small.color2 = 0
	var spots := _spots(g)
	var greens := MeshKit.new()
	var stems := Soft.new()
	var wide := 0.0
	var number := 0
	for spot: Array in spots:
		number += 1
		var size: float = spot[1] * grown
		var turn: Basis = spot[2]
		var at := _place(g, spot[0], size, turn, grown)
		var own := fposmod(number * 0.37, 0.9)
		if ripe and g.quirk == OwnPlants.Quirk.FLOATS:
			var lift := 0.50 + 0.11 * (number % 3)
			at = Vector3(at.x * 1.5, lift, at.z * 1.5)
			var foot := at - turn.y * size * (1.0 if not g.base in LONG_ONES and g.base != "pea" else 1.4)
			_string(h, foot)
		wide = maxf(wide, size)
		if g.base == "pea":
			_pod(h, small, at, size, turn, own, _tone(step))
			_stalk(stems, at + turn.y * size * 1.8, size)
		elif ripe:
			var top: Vector3 = _fruit(h, g, at, size, turn, own, _lies(g.base), g.shape != OwnPlants.Shape.TINY or g.base in ["carrot", "radish", "tomato"])[0]
			_hold(stems, g, at, size, top)
		else:
			h.hold = Vector3.ZERO
			h.part = 0.0
			h.shine = 0.0
			var ends: Array = _leafy(h, small, at, size, turn, _tone(step)) if g.base == "kale" else _body(h, small, at, size, turn, _tone(step))
			_crown(greens, stems, g, ends[0], size, Vector3(at.x, ends[1].y, at.z))
			_hold(stems, g, at, size, ends[0])
		if ripe and number == 1:
			_air(h, g, at, size * (1.0 if g.shape != OwnPlants.Shape.TINY else 2.2))
	h.hold = Vector3.ZERO
	h.part = 0.0
	h.shine = 0.0
	_leaves(greens, g.base, grown, wide)
	h.soft(stems)
	h.kit(greens)
	return h.commit()


static func _tone(step: int) -> float:
	return [0.12, 0.45, 1.0][step - 2]


static func _lies(base: String) -> bool:
	return base in ["melon", "pumpkin", "potato", "kale", "carrot", "radish"]


## Where the middle of a fruit goes: on the earth, half in it, or up on its stalk.
static func _place(g: Dictionary, spot: Vector3, size: float, turn: Basis, grown: float) -> Vector3:
	var low := INF
	for row: Array in _rows(g):
		for p: Vector3 in row:
			low = minf(low, (turn * p).y)
	var sit := -low * size
	var at := Vector3(spot.x, 0.0, spot.z)
	var tiny: bool = g.shape == OwnPlants.Shape.TINY
	match g.base:
		"carrot", "radish":
			# Half of a carrot is in the earth, a third of a radish.
			var high := INF
			for row: Array in _rows(g):
				for p: Vector3 in row:
					high = minf(high, -(turn * p).y)
			var deep := (sit - high * size) * (0.55 if g.base == "carrot" else 0.30) * (0.8 if g.shape in PILLOWS else 1.0)
			at.y = sit - deep
		"tomato":
			at.y = sit if g.shape == OwnPlants.Shape.CHAIR else (0.05 + spot.y if tiny else 0.13 + spot.y * 1.3) * grown + size
		"sweetcorn":
			at.y = sit + (0.0 if g.shape == OwnPlants.Shape.CHAIR else (0.07 + spot.y if tiny else 0.17) * grown)
		"pea":
			at.y = size * 1.9 + (0.0 if g.shape == OwnPlants.Shape.CHAIR else (0.03 + spot.y * 0.6) * grown)
		_:
			at.y = sit - 0.05 * size
	return at


## What holds up a fruit that isn't lying down.
static func _hold(s: Soft, g: Dictionary, at: Vector3, size: float, top: Vector3) -> void:
	if g.shape == OwnPlants.Shape.CHAIR or g.quirk == OwnPlants.Quirk.FLOATS:
		return
	var green := GardenLooks.GREEN
	match g.base:
		"tomato":
			_bow(s, Vector3(-at.x * 0.25, 0.0, -0.04), top + Vector3(0, size * 0.24, 0), size, 0.016, green)
		"sweetcorn":
			s.limb(Vector3(at.x * 0.6, 0, at.z * 0.6), at - Vector3.UP * size * 0.9, 0.024, 0.02, FieldCropLooks.STALK, true, 8)


static func _stalk(s: Soft, top: Vector3, size: float) -> void:
	_bow(s, Vector3(top.x * 0.2, 0.0, -0.05 - size * 0.4), top, size, 0.013, GardenLooks.DEEP.lightened(0.08))


## A stalk that goes up behind the fruit and bends over to it.
static func _bow(s: Soft, foot: Vector3, top: Vector3, size: float, thick: float, c: Color) -> void:
	var over := Vector3(lerpf(foot.x, top.x, 0.55), top.y + size * 0.62 + 0.02, top.z - size * 1.15)
	var at := func(u: float) -> Vector3: return foot.lerp(Vector3(foot.x, over.y * 0.8, over.z), u).lerp(over.lerp(top, u), u)
	var rows: Array = []
	for i in 11:
		var u := i / 10.0
		var along: Vector3 = (at.call(u + 0.02) - at.call(u - 0.02)).normalized()
		var side := along.cross(Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
		var row: Array[Vector3] = []
		for j in 7:
			var a := TAU * j / 7.0
			row.append(at.call(u) + (side * cos(a) + side.cross(along) * sin(a)) * lerpf(thick, thick * 0.55, u))
		rows.append(row)
	_tube(s, rows, func(_i: int, _j: int) -> Color: return c)


## A thin string from the earth. The higher up, the more it goes along with what it holds.
static func _string(h: Heap, top: Vector3) -> void:
	var foot := Vector3(top.x * 0.25, 0.0, top.z * 0.25)
	h.part = 9.0
	h.shine = 0.0
	var s := Soft.new()
	for i in 8:
		var a := foot.lerp(top, i / 8.0)
		var b := foot.lerp(top, (i + 1) / 8.0)
		s.limb(a, b, 0.006, 0.006, Color("f3e6c8"), false, 6)
	var from := h.verts.size()
	h.soft(s)
	for i in range(from, h.verts.size()):
		h.moves[i * 4] = clampf(h.verts[i].y / maxf(0.01, top.y), 0.0, 1.0)


## The leaves round its foot. They stay low, so what's new about it can be seen.
static func _leaves(k: MeshKit, base: String, grown: float, wide: float) -> void:
	var many: int = {"tomato": 6, "melon": 6, "pumpkin": 7, "potato": 6, "carrot": 0, "radish": 0, "sweetcorn": 5, "kale": 4, "pea": 6}[base]
	var length_: float = {"sweetcorn": 0.24, "melon": 0.19, "pumpkin": 0.21}.get(base, 0.17)
	var broad: float = {"sweetcorn": 0.032, "melon": 0.085, "pumpkin": 0.10, "potato": 0.062, "kale": 0.07}.get(base, 0.052)
	for i in many:
		var a := i * TAU / many + 0.45
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * minf(wide * 0.62, 0.12) + Vector3.UP * 0.012
		if base == "sweetcorn":
			FieldCropLooks._strap(k, Vector3.UP * (0.02 + 0.03 * (i % 3)), a, length_ * grown, broad, FieldCropLooks.CORN_LEAF.lightened(0.05 * (i % 3)))
			continue
		GardenLooks._stem(k, Vector3.ZERO, foot + Vector3.UP * 0.022, 0.010, GardenLooks.GREEN)
		GardenLooks._leaf(k, foot + Vector3.UP * 0.022, a, length_ * grown * (0.86 + 0.14 * (i % 2)), broad * grown, GardenLooks.GREEN.lightened(0.05 * (i % 3)) if base != "tomato" else GardenLooks.DEEP.lightened(0.10 * (i % 2)))


# ------------------------------------------------------------------ in the pack and in the paw

## Something flat with rounded corners.
static func _pillow(s: Soft, at: Vector3, half: Vector3, c: Color) -> void:
	var rows: Array = []
	for i in 11:
		var line: Array[Vector3] = []
		var tilt := PI * (0.5 + 0.5 * signf(i - 5.0) * pow(absf(i - 5.0) / 5.0, 0.7))
		for j in 24:
			var a := TAU * j / 24.0
			var d := Vector3(cos(a) * sin(tilt), cos(tilt), sin(a) * sin(tilt))
			d /= pow(pow(absf(d.x), 6.0) + pow(absf(d.y), 6.0) + pow(absf(d.z), 2.6), 1.0 / 5.0)
			line.append(at + Vector3(d.x, d.y, d.z) * half)
		rows.append(line)
	s.sheet(rows, func(_i: int, _j: int) -> Color: return c, at, true, false)


static func item(id: String) -> ArrayMesh:
	var g := OwnPlants.genes(OwnPlants.plant_of(id))
	var h := Heap.new()
	if id.begins_with(OwnPlants.SEED):
		# A flat paper packet, filled a little, its top folded over in the plant's colour.
		var bag := Soft.new()
		_pillow(bag, Vector3(0, -0.04, 0), Vector3(0.29, 0.38, 0.085), Color("f3e4c4"))
		_pillow(bag, Vector3(0, 0.31, 0.004), Vector3(0.305, 0.062, 0.062), OwnPlants.color(id).darkened(0.06))
		h.soft(bag)
		var front := g.duplicate()
		front.quirk = 0 if g.quirk not in [1, 5, 7, 8] else g.quirk
		if g.base == "pea":
			_pod(h, front, Vector3(0, -0.06, 0.13), 0.115, Basis(Vector3.BACK, 0.35), 0.0)
		else:
			_fruit(h, front, Vector3(0, -0.09, 0.13), 0.145 if g.base in LONG_ONES else 0.17, Basis.IDENTITY, 0.0)
		return h.commit()
	if g.shape == OwnPlants.Shape.TINY:
		for i in 5:
			var a := i * TAU / 5.0
			var at := Vector3(cos(a) * 0.26, 0.03 + 0.10 * (i % 2), sin(a) * 0.26) if i > 0 else Vector3(0, 0.0, 0.10)
			if g.base == "pea":
				_pod(h, g, at, 0.105, Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.3), 0.0)
			else:
				_fruit(h, g, at, 0.165, Basis(Vector3.UP, 0.2 * i - 0.4) * Basis(Vector3.BACK, 0.12 * (i % 3 - 1)), 0.0)
	elif g.base == "pea":
		_pod(h, g, Vector3.ZERO, 0.25, Basis(Vector3.BACK, 0.35), 0.0)
	else:
		_fruit(h, g, Vector3.ZERO, 0.34 if g.base in LONG_ONES else 0.42, Basis.IDENTITY, 0.0)
	_air(h, g, Vector3(0, 0.1, 0), 0.40)
	return h.commit()


## For the test that looks for shapes that are inside out.
static func shapes() -> Dictionary:
	var out := {"plant sign": OwnPlantDress.sign_mesh(), "islander's bed": OwnAbroad._patch_mesh()}
	for i in OwnPlants.BASES.size():
		for shape in OwnPlants.SHAPES.size():
			var id := OwnPlants.id_of({"base": OwnPlants.BASES[i], "shape": shape, "color": 5 if OwnPlants.USUAL[OwnPlants.BASES[i]][0] != 5 else 6, "color2": 3, "pattern": (i + shape) % OwnPlants.PATTERNS.size(), "quirk": (i * 2 + shape) % OwnPlants.QUIRKS.size()})
			out["own plant " + id] = plant(id, 4)
			out["own item " + id] = item(id)
	for base: String in OwnPlants.BASES:
		out["own seat " + base] = big(OwnPlants.id_of({"base": base, "shape": OwnPlants.Shape.CHAIR, "color": 0, "color2": 0, "pattern": 0, "quirk": 0}))
	return out


## One as big as a chair, standing on the ground by itself: its seat is at `seat_height`.
static func big(id: String) -> ArrayMesh:
	var key := id + "/big"
	if not _meshes.has(key):
		var h := Heap.new()
		var g := OwnPlants.genes(id)
		if g.base == "pea":
			_pod(h, g, Vector3(0, 0.20, 0), 0.27, Basis(Vector3.RIGHT, -PI * 0.5), 0.0)
		elif g.base in LONG_ONES:
			g = g.duplicate()
			g["lying"] = true
			_fruit(h, g, Vector3(0.03, 0.225, 0), 0.38, Basis(Vector3.UP, 0.06) * Basis(Vector3.BACK, PI * 0.5), 0.0, true)      # it lies there like a bench
		else:
			# Tipped back a little, so its stalk is where one leans and not where one sits.
			var tip := Basis(Vector3.RIGHT, -0.62)
			var size := OwnSeat.HIGH / (2.0 * float(BUILD[g.base].y)) * 1.04
			_fruit(h, g, _place(g, Vector3.ZERO, size, tip, 1.0) + Vector3.UP * 0.03, size, tip, 0.0, true)
		_meshes[key] = h.commit()
	return _meshes[key]
