class_name FishKit
extends MeshKit
## Builds fish with a round skin, fins you can see through and wet eyes. Every corner also
## says what it belongs to, and shaders/fish.gdshader paints it accordingly:
##   UV2.x  what it is: 0 plain paint, 1 skin, 2 an upright fin, 3 an eye, 4 a fin at the side
##   UV2.y  how many scales along a skin (0 none), or rays in a fin, or the colour of an iris
##   UV     skin: along the body 0 to 1, and up from the belly -1 to the back 1
##          fin: across it 0 to 1, and from the root 0 to the edge 1
##          eye: forward and up on the ball, -1 to 1
## Anything made with the plain MeshKit calls stays plain. The colours alone are a whole fish
## too, eyes and all, for a plate in a kitchen or a fish in a barrel, which are painted simply.

enum Is { PLAIN, SKIN, FIN, EYE, SIDE_FIN }

## For fish too far off to see a face: a quarter of the triangles, the same shape.
var rough := false
var _uv := PackedVector2Array()
var _is := PackedVector2Array()


## Corners made with the plain calls since last time count as plain paint.
func _pad(to: int) -> void:
	while _uv.size() < to:
		_uv.append(Vector2.ZERO)
		_is.append(Vector2.ZERO)


func _tell(uv: Array, what: Vector2) -> void:
	_pad(verts.size() - uv.size())
	for at: Vector2 in uv:
		_uv.append(at)
		_is.append(what)


## One smooth triangle, turned so it looks the way its corners' normals do.
func _face(p: Array, n: Array, c: Array, uv: Array, what: Vector2) -> void:
	var a: Vector3 = p[0]
	var cross: Vector3 = ((p[2] as Vector3) - a).cross((p[1] as Vector3) - a)
	if cross.length_squared() < 1e-13:
		return
	var order := [0, 1, 2] if cross.dot(n[0] + n[1] + n[2]) >= 0.0 else [0, 2, 1]
	for i: int in order:
		verts.append(p[i])
		norms.append(n[i])
		cols.append(c[i])
		if parts:
			_moves.append_array([away.x, away.y, away.z, part])
	_tell(order.map(func(i: int) -> Vector2: return uv[i]), what)


# ------------------------------------------------------------------ skin

## A body from rings [z, half height, half width, y], nose first. `paint` gets how far along
## it is (0 nose, 1 tail) and how high up (-1 belly, 1 back) and gives a colour; colours run
## into each other, so markings have soft edges. `form` below 1 makes it boxier, above 1 thinner
## at the edges.
func skin(rings: Array, sides: int, paint: Callable, scales := 26.0, form := Vector2.ONE) -> void:
	if rough:
		sides = maxi(8, sides / 2)
		rings = _thinned(rings)
	var first: float = rings[0][0]
	var last: float = rings[-1][0]
	var rows: Array = []
	for i in rings.size():
		var r: Array = rings[i]
		var before: Array = rings[maxi(i - 1, 0)]
		var after: Array = rings[mini(i + 1, rings.size() - 1)]
		var dz := maxf(after[0] - before[0], 0.0001)
		var row: Array = []
		for s in sides + 1:
			var a := TAU * s / sides - PI / 2
			var c := cos(a)
			var u := sin(a)
			if form != Vector2.ONE:
				c = signf(c) * pow(absf(c), form.x)
				u = signf(u) * pow(absf(u), form.y)
			var p := Vector3(c * r[2], u * r[1] + r[3], r[0])
			# Out from the oval, and back or forward where the body gets thinner or fatter.
			var out := Vector3(c / maxf(r[2], 0.004), u / maxf(r[1], 0.004), 0.0).normalized()
			var grows: float = ((after[2] - before[2]) * out.x * c + ((after[1] - before[1]) * u + after[3] - before[3]) * out.y) / dz
			var n := (out - Vector3(0, 0, grows)).normalized()
			if i == 0 and absf(r[1]) < 0.05:
				n = Vector3(out.x, out.y, -1.5).normalized()
			var t := (float(r[0]) - first) / (last - first)
			var up := asin(clampf(sin(a), -1.0, 1.0)) / (PI / 2)
			row.append([p, n, paint.call(t, sin(a)), Vector2(t, up)])
		rows.append(row)
	var what := Vector2(Is.SKIN, scales)
	for i in rows.size() - 1:
		for s in sides:
			_quad(rows[i][s], rows[i][s + 1], rows[i + 1][s + 1], rows[i + 1][s], what)
	for end: int in [0, rows.size() - 1]:
		var way := Vector3(0, 0, -1.0 if end == 0 else 1.0)
		var r: Array = rings[end]
		var mid := [Vector3(0, r[3], float(r[0]) + way.z * minf(r[1], r[2]) * 0.35), way, paint.call(float(end > 0), 0.0), Vector2(float(end > 0), 0.0)]
		for s in sides:
			_three(mid, rows[end][s], rows[end][s + 1], what)


## Every other one of them, and always the last.
static func _thinned(from: Array) -> Array:
	if from.size() < 5:
		return from
	var out := []
	for i in range(0, from.size() - 1, 2):
		out.append(from[i])
	out.append(from[-1])
	return out


## One side of a body, `s` 1 for its right half: for a fish that comes in two.
func half_skin(rings: Array, sides: int, s: float, paint: Callable, scales := 20.0) -> void:
	if rough:
		sides = sides / 2
		rings = _thinned(rings)
	var first: float = rings[0][0]
	var last: float = rings[-1][0]
	var rows: Array = []
	for i in rings.size():
		var r: Array = rings[i]
		var before: Array = rings[maxi(i - 1, 0)]
		var after: Array = rings[mini(i + 1, rings.size() - 1)]
		var row: Array = []
		for j in sides + 1:
			var a := -PI / 2 + PI * j / sides
			var out := Vector3(cos(a) * s / maxf(r[2], 0.004), sin(a) / maxf(r[1], 0.004), 0.0).normalized()
			var grows: float = ((after[2] - before[2]) * absf(out.x) * cos(a) + (after[1] - before[1]) * absf(out.y) * absf(sin(a))) / maxf(after[0] - before[0], 0.0001)
			var t := (float(r[0]) - first) / (last - first)
			row.append([Vector3(cos(a) * r[2] * s, sin(a) * r[1] + r[3], r[0]), (out - Vector3(0, 0, grows)).normalized(), paint.call(t, sin(a)), Vector2(t, a / (PI / 2))])
		rows.append(row)
	for i in rows.size() - 1:
		for j in sides:
			_quad(rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j], Vector2(Is.SKIN, scales))


func _quad(a: Array, b: Array, c: Array, d: Array, what: Vector2) -> void:
	_three(a, b, c, what)
	_three(a, c, d, what)


func _three(a: Array, b: Array, c: Array, what: Vector2) -> void:
	_face([a[0], b[0], c[0]], [a[1], b[1], c[1]], [a[2], b[2], c[2]], [a[3], b[3], c[3]], what)


## A round lump of skin: cheeks, lips, lumps, lids. Smooth, with its own colour below.
func lump(at: Vector3, radii: Vector3, top: Color, belly := Color(0, 0, 0, 0), turn := Basis.IDENTITY, fine := 8, scales := 0.0) -> void:
	if rough:
		fine = 4
	var rows: Array = []
	var sides := fine * 2 - 2
	for i in fine + 1:
		var t := PI * i / fine
		var row: Array = []
		for s in sides + 1:
			var a := TAU * s / sides
			var d := Vector3(sin(t) * cos(a), sin(t) * sin(a), -cos(t))
			var c := top if belly.a <= 0.0 else belly.lerp(top, smoothstep(-0.55, 0.35, d.y))
			if belly.a > 0.0:
				c.a = lerpf(belly.a, top.a, smoothstep(-0.55, 0.35, d.y))
			row.append([at + turn * (d * radii), (turn * (d / radii)).normalized(), c, Vector2(0.5 - 0.5 * cos(t), asin(clampf(d.y, -1.0, 1.0)) / (PI / 2))])
		rows.append(row)
	for i in fine:
		for s in sides:
			_quad(rows[i][s], rows[i][s + 1], rows[i + 1][s + 1], rows[i + 1][s], Vector2(Is.SKIN, scales))


## A smooth tube through points: whiskers, stalks, lips, brows. Radii one per point.
func tube(points: Array, radii: Array, col: Color, sides := 7, tip := Color(0, 0, 0, 0)) -> void:
	if rough:
		sides = 4
	var rows: Array = []
	var n := points.size()
	var side := Vector3.ZERO
	for i in n:
		var way: Vector3 = ((points[mini(i + 1, n - 1)] as Vector3) - (points[maxi(i - 1, 0)] as Vector3)).normalized()
		if side == Vector3.ZERO:
			side = way.cross(Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.UP).normalized()
		side = (side - way * side.dot(way)).normalized()
		var up := way.cross(side)
		var c := col if tip.a <= 0.0 else col.lerp(tip, float(i) / (n - 1))
		if tip.a > 0.0:
			c.a = lerpf(col.a, tip.a, float(i) / (n - 1))
		var row: Array = []
		for s in sides + 1:
			var a := TAU * s / sides
			var out := side * cos(a) + up * sin(a)
			row.append([(points[i] as Vector3) + out * float(radii[i]), out, c, Vector2(0.5, 0.2)])
		rows.append(row)
	for i in n - 1:
		for s in sides:
			_quad(rows[i][s], rows[i][s + 1], rows[i + 1][s + 1], rows[i + 1][s], Vector2(Is.SKIN, 0))
	for end: int in [0, n - 1]:
		var way: Vector3 = ((points[0] as Vector3) - (points[1] as Vector3)).normalized() if end == 0 else ((points[n - 1] as Vector3) - (points[n - 2] as Vector3)).normalized()
		var mid := [(points[end] as Vector3) + way * float(radii[end]) * 0.7, way, rows[end][0][2], Vector2(0.5, 0.2)]
		for s in sides:
			_three(mid, rows[end][s], rows[end][s + 1], Vector2(Is.SKIN, 0))


# ------------------------------------------------------------------ eyes

## A pair of round wet eyes. The shader paints pupil, iris and shine on the ball, and turns
## the pupil to what the fish looks at. `slit` for a cat's pupil.
func eyes(at: Vector3, out: Vector3, r: float, iris: Color, shine := 0.35, slit := false) -> void:
	for s: float in [-1.0, 1.0]:
		one_eye(Vector3(at.x * s, at.y, at.z), Vector3(out.x * s, out.y, out.z), r, iris, shine, slit)


func one_eye(at: Vector3, out: Vector3, r: float, iris: Color, shine := 0.35, slit := false) -> void:
	var o := out.normalized()
	var ahead := (Vector3.FORWARD - o * o.dot(Vector3.FORWARD))
	if ahead.length_squared() < 0.02:
		ahead = Vector3(1, 0, 0)            # looks straight ahead: then sideways is forward
	ahead = ahead.normalized()
	var up := ahead.cross(o).normalized()
	if up.y < 0.0:
		up = -up
	var said := _iris(iris, shine, slit)
	var rows: Array = []
	var sides := 8 if rough else 14
	var steps := 4 if rough else 7
	for i in steps + 1:
		var t := 1.98 * i / steps           # a little more than half a ball; the rest is in the head
		var row: Array = []
		for s in sides + 1:
			var a := TAU * s / sides
			var d := o * cos(t) + (ahead * cos(a) + up * sin(a)) * sin(t)
			# Pupil, a dab of light, iris and rim, for whoever doesn't know the shader.
			var c := Color("17121f") if t < 0.8 else (MeshKit.glow(iris, shine) if t < 1.35 else Color("f0eadb"))
			if t > 0.5 and t < 1.0 and a > 0.9 and a < 2.0:
				c = MeshKit.glow(Color.WHITE, 0.4)
			row.append([at + d * r * Vector3(1, 1, 1), d, c, Vector2(cos(a), sin(a)) * (t / 1.5708)])
		rows.append(row)
	for i in rows.size() - 1:
		for s in sides:
			_quad(rows[i][s], rows[i][s + 1], rows[i + 1][s + 1], rows[i + 1][s], Vector2(Is.EYE, said))


## The colour of an iris, how much it glows and whether it's a slit, in one number.
static func _iris(c: Color, shine: float, slit: bool) -> float:
	return roundf(c.r * 31.0) + roundf(c.g * 31.0) * 32.0 + roundf(c.b * 31.0) * 1024.0 + roundf(shine * 15.0) * 32768.0 + (524288.0 if slit else 0.0)


# ------------------------------------------------------------------ fins

## A fin as a sheet: `rows` goes from the root to the edge, each a line of points across it.
## `root` and `edge` are its colours. Seen from both sides.
func sheet_fin(rows: Array, root: Color, edge: Color, rays := 9.0, side := false) -> void:
	var what := Vector2(Is.SIDE_FIN if side else Is.FIN, rays)
	if rough:
		rows = _thinned(rows).map(func(line: Array) -> Array: return _thinned(line))
	var high := rows.size()
	var wide: int = rows[0].size()
	var grid: Array = []
	for i in high:
		var line: Array = []
		for j in wide:
			var l: Vector3 = rows[i][maxi(j - 1, 0)]
			var r: Vector3 = rows[i][mini(j + 1, wide - 1)]
			var u: Vector3 = rows[maxi(i - 1, 0)][j]
			var d: Vector3 = rows[mini(i + 1, high - 1)][j]
			var n := (r - l).cross(d - u)
			n = Vector3.UP if n.length_squared() < 1e-14 else n.normalized()
			var out := float(i) / (high - 1)
			var c := root.lerp(edge, smoothstep(0.15, 1.0, out))
			c.a = lerpf(root.a, edge.a, out)
			line.append([rows[i][j], n, c, Vector2(float(j) / (wide - 1), out)])
		grid.append(line)
	for i in high - 1:
		for j in wide - 1:
			var four := [grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]]
			_quad(four[0], four[1], four[2], four[3], what)
			var back := four.map(func(v: Array) -> Array: return [v[0], -(v[1] as Vector3), v[2], v[3]])
			_quad(back[0], back[1], back[2], back[3], what)


## A smooth line through points, `t` of the way along it.
static func curve(points: Array, t: float) -> Vector3:
	var n := points.size()
	if n == 1:
		return points[0]
	var at := clampf(t, 0.0, 1.0) * (n - 1)
	var i := mini(int(at), n - 2)
	return (points[i] as Vector3).cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, n - 1)], at - i)


## A fin between a line on the body and a line at its edge, both smooth curves through a few
## points and both running the same way. `bow` bulges the middle of it out.
func web(foot: Array, rim: Array, root: Color, edge: Color, rays := 9.0, side := false, bow := Vector3.ZERO, across := 12, high := 5) -> void:
	var rows: Array = []
	for i in high:
		var out := float(i) / (high - 1)
		var line: Array[Vector3] = []
		for j in across:
			var t := float(j) / (across - 1)
			line.append(curve(foot, t).lerp(curve(rim, t), out) + bow * sin(PI * out) * sin(PI * lerpf(0.15, 0.85, t)))
		rows.append(line)
	sheet_fin(rows, root, edge, rays, side)


## The same on both sides.
func webs(foot: Array, rim: Array, root: Color, edge: Color, rays := 7.0, bow := Vector3.ZERO, across := 9, high := 5) -> void:
	var m := Vector3(-1, 1, 1)
	web(foot, rim, root, edge, rays, true, bow, across, high)
	web(foot.map(func(p: Vector3) -> Vector3: return p * m), rim.map(func(p: Vector3) -> Vector3: return p * m), root, edge, rays, true, bow * m, across, high)


## Corners made with the plain calls since `from` get the shine of skin, without scales.
func gloss(from: int) -> void:
	_pad(verts.size())
	for i in range(from, verts.size()):
		if _is[i].x < 0.5:
			_uv[i] = Vector2(0.5, 0.0)
			_is[i] = Vector2(Is.SKIN, 0.0)


## Fins since `from` are thick and leathery, not to be seen through: a turtle's flippers.
func leather(from: int) -> void:
	_pad(verts.size())
	for i in range(from, verts.size()):
		if _is[i].x == Is.FIN or _is[i].x == Is.SIDE_FIN:
			_is[i] = Vector2(Is.SKIN, 0.0)


## A round fin fanned out from `foot`: `back` points to the middle of its edge, `across` along
## it. `notch` bites into the middle for a tail with two lobes, `foot_wide` is how broad the
## root is, `cup` bends it like a hand.
func fan(foot: Vector3, back: Vector3, across: Vector3, radius: float, spread: float, root: Color, edge: Color,
		notch := 0.0, rays := 9.0, foot_wide := 0.0, cup := 0.0, side := false, long := 1.0) -> void:
	var b := back.normalized()
	var c := across.normalized()
	var up := b.cross(c)
	var rows: Array = []
	var wide := 11
	for i in 5:
		var out := i / 4.0
		var line: Array[Vector3] = []
		for j in wide:
			var t := lerpf(-spread, spread, j / (wide - 1.0))
			var reach := radius * (1.0 - notch * exp(-t * t * 5.0)) * lerpf(long, 1.0, cos(t * PI / 2 / maxf(spread, 0.01)))
			var way := b * cos(t) + c * sin(t)
			line.append(foot + c * foot_wide * sin(t) / maxf(sin(spread), 0.2) + way * reach * out + up * cup * radius * out * out * (1.0 - 1.3 * absf(sin(t))))
		rows.append(line)
	sheet_fin(rows, root, edge, rays, side)


## A pair of fans, mirrored.
func fans(foot: Vector3, back: Vector3, across: Vector3, radius: float, spread: float, root: Color, edge: Color, rays := 7.0, foot_wide := 0.0, cup := 0.0, long := 1.0) -> void:
	var m := Vector3(-1, 1, 1)
	fan(foot, back, across, radius, spread, root, edge, 0.0, rays, foot_wide, cup, true, long)
	fan(foot * m, back * m, across * m, radius, spread, root, edge, 0.0, rays, foot_wide, -cup, true, long)


## A fin along the body from `from` to `to`: `foot` gives a point of the skin for z, `tall`
## how high it stands there, `lean` how far its edge trails behind.
func sail(from: float, to: float, foot: Callable, tall: Callable, up: Vector3, lean: float, root: Color, edge: Color, rays := 14.0, steps := 14) -> void:
	var rows: Array = []
	for i in 4:
		var out := i / 3.0
		var line: Array[Vector3] = []
		for j in steps + 1:
			var t := float(j) / steps
			var z := lerpf(from, to, t)
			var h: float = tall.call(t)
			line.append((foot.call(z) as Vector3) + up * h * out + Vector3(0, 0, lean * h * out * (0.4 + 0.6 * out)))
		rows.append(line)
	sheet_fin(rows, root, edge, rays)


## A long ribbon through points, `wide` across, for streamers and beards. `flat` is the way it's
## broad.
func streamer(points: Array, wide: Array, flat: Vector3, root: Color, edge: Color, rays := 3.0, side := false) -> void:
	var rows: Array = []
	for i in points.size():
		var line: Array[Vector3] = []
		for j in 4:
			line.append((points[i] as Vector3) + flat * float(wide[i]) * (j / 3.0 - 0.5))
		rows.append(line)
	sheet_fin(rows, root, edge, rays, side)


# ------------------------------------------------------------------ the old calls, made better

## A swept fin from the edge a-b on the body out to a tip, as FishMesh.blade asks for it.
func swept(a: Vector3, b: Vector3, tip: Vector3, bend: Vector3, col: Color, edge: Color, side := false) -> void:
	var ma := (a + tip) * 0.5 + bend
	var mb := (b + tip) * 0.5 + bend * 0.45
	var rows: Array = []
	for i in 6:
		var t := i / 5.0
		# The tip is round, not a needle.
		var p := a.lerp(ma, t).lerp(ma.lerp(tip, t), t)
		var q := b.lerp(mb, t).lerp(mb.lerp(tip, t), t)
		var line: Array[Vector3] = []
		for j in 6:
			line.append(p.lerp(q, j / 5.0))
		rows.append(line)
	sheet_fin(rows, col, edge, 5.0, side)


## Corners that are the same are kept once. On something round that leaves about a fifth of the
## work for the graphics card.
static func shared(mesh: ArrayMesh) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.create_from(mesh, 0)
	tool.index()
	return tool.commit()


func commit() -> ArrayMesh:
	_pad(verts.size())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _is
	if parts:
		arrays[Mesh.ARRAY_CUSTOM0] = _moves
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if parts else 0)
	mesh = shared(mesh)
	for what in _is:
		if what.x == Is.FIN or what.x == Is.SIDE_FIN:
			mesh.set_meta("fins", true)            # worth a second pass
			break
	return mesh
