class_name MeshKit
extends RefCounted
## Builds flat-shaded meshes in code. Vertex colour carries the paint;
## alpha below 1 means the face glows (1 - alpha is how much).

const HAIR := 0.004

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()

## For bodies that come apart: switch `parts` on first, then say before each part where
## it goes and give it a number between 0 and 1. The fish shader does the rest.
var parts := false
var away := Vector3.ZERO
var part := 0.0
var _moves := PackedFloat32Array()
var _boxes := 0


static func glow(c: Color, amount := 1.0) -> Color:
	return Color(c.r, c.g, c.b, 1.0 - amount)


func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	verts.append_array([a, b, c])
	norms.append_array([n, n, n])
	cols.append_array([col, col, col])
	if parts:
		for i in 3:
			_moves.append_array([away.x, away.y, away.z, part])


## A triangle whose corners each go somewhere else: a, b, c when closed and a2, b2, c2 open.
func tri_to(a: Vector3, b: Vector3, c: Vector3, a2: Vector3, b2: Vector3, c2: Vector3, col: Color) -> void:
	var before := verts.size()
	tri(a, b, c, col)
	if not parts or verts.size() == before:
		return
	for i in 3:
		var d: Vector3 = [a2 - a, b2 - b, c2 - c][i]
		for j in 3:
			_moves[(before + i) * 4 + j] = d[j]


## Same, but flipped if needed so it faces away from `inside`.
func tri_out(a: Vector3, b: Vector3, c: Vector3, col: Color, inside: Vector3) -> void:
	if (c - a).cross(b - a).dot((a + b + c) / 3.0 - inside) < 0.0:
		tri(a, c, b, col)
	else:
		tri(a, b, c, col)


func quad_out(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, inside: Vector3) -> void:
	tri_out(a, b, c, col, inside)
	tri_out(a, c, d, col, inside)


func fin(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	tri(a, b, c, col)
	tri(a, c, b, col)


func cloth(a: Vector3, tip: Vector3, b: Vector3, flutter: Vector3, phase: float, col: Color) -> void:
	part = phase
	tri_to(a, tip, b, a, tip + flutter, b, col)
	tri_to(a, b, tip, a, b, tip + flutter, col)
	part = 0.0


## Two boxes or rods that end in the same plane would flicker, as neither lies in front. So
## each one in a mesh gets its own hair's breadth: too little to see, enough to sort them.
func _hair() -> float:
	_boxes += 1
	return HAIR * fposmod(_boxes * 0.6180339, 1.0)


func box(center: Vector3, size: Vector3, col: Color, turn := Basis.IDENTITY) -> void:
	size += Vector3.ONE * _hair()
	var h := size * 0.5
	var p: Array[Vector3] = []
	for i in 8:
		p.append(center + turn * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	for f: Array in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		quad_out(p[f[0]], p[f[1]], p[f[2]], p[f[3]], col, center)


func rod(from: Vector3, to: Vector3, r0: float, r1: float, sides: int, col: Color, capped := true) -> void:
	var axis := (to - from).normalized()
	var hair := _hair() * (0.5 if capped else 0.0)          # an open end has no face to flicker
	from -= axis * hair
	to += axis * hair
	var side := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var up := axis.cross(side)
	var mid := (from + to) * 0.5
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var da := side * cos(a) + up * sin(a)
		var db := side * cos(b) + up * sin(b)
		quad_out(from + da * r0, from + db * r0, to + db * r1, to + da * r1, col, mid)
		if capped:
			tri_out(from, from + da * r0, from + db * r0, col, mid)
			tri_out(to, to + da * r1, to + db * r1, col, mid)


func blob(center: Vector3, radii: Vector3, col: Color, rings := 5, sides := 7, wobble := 0.0, rng: RandomNumberGenerator = null, under := Color(0, 0, 0, 0)) -> void:
	var grid: Array = []
	for r in rings + 1:
		var row: Array[Vector3] = []
		var t := PI * r / rings
		for s in sides:
			var a := TAU * (s + 0.5 * (r % 2)) / sides
			var d := Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a))
			var k := 1.0
			if rng != null and r > 0 and r < rings:
				k += rng.randf_range(-wobble, wobble)
			row.append(center + d * radii * k)
		grid.append(row)
	for r in rings:
		for s in sides:
			var n := (s + 1) % sides
			var c := col
			if under.a > 0.0:
				c = col.lerp(under, smoothstep(0.35, 0.75, (r + 0.5) / rings))
				c.a = col.a
			# Every other row leans the other way. Cut across the short side, or it gets jagged teeth.
			if r % 2:
				quad_out(grid[r][s], grid[r][n], grid[r + 1][n], grid[r + 1][s], c, center)
			else:
				quad_out(grid[r][n], grid[r + 1][n], grid[r + 1][s], grid[r][s], c, center)


## A body made of rings along Z. Each ring is [z, half_height, half_width, y_offset].
func loft(rings: Array, sides: int, top: Color, belly: Color, stripe := Color(0, 0, 0, 0), stripe_every := 0) -> void:
	var loops: Array = []
	for r: Array in rings:
		var loop: Array[Vector3] = []
		for s in sides:
			var a := TAU * (s + 0.5) / sides
			loop.append(Vector3(cos(a) * r[2], sin(a) * r[1] + r[3], r[0]))
		loops.append(loop)
	for i in rings.size() - 1:
		var inside := Vector3(0, (rings[i][3] + rings[i + 1][3]) * 0.5, (rings[i][0] + rings[i + 1][0]) * 0.5)
		for s in sides:
			var n := (s + 1) % sides
			var h := sin(TAU * (s + 1.0) / sides)
			var c := top if h > -0.2 else belly
			if stripe_every > 0 and i % stripe_every == 0 and h > -0.2:
				c = stripe
			quad_out(loops[i][s], loops[i][n], loops[i + 1][n], loops[i + 1][s], c, inside)
	for end: int in [0, rings.size() - 1]:
		var mid := Vector3(0, rings[end][3], rings[end][0])
		var other := Vector3(0, 0, rings[rings.size() / 2][0])
		for s in sides:
			tri_out(mid, loops[end][s], loops[end][(s + 1) % sides], top, other)


## A round ring, lying flat unless turned. Joined corner to corner, so it has no gaps like a ring of rods.
func hoop(at: Vector3, r: float, thick: float, col: Color, turn := Basis.IDENTITY, steps := 24, sides := 8) -> void:
	for i in steps:
		var a := Vector3(cos(TAU * i / steps), 0, sin(TAU * i / steps))
		var b := Vector3(cos(TAU * (i + 1) / steps), 0, sin(TAU * (i + 1) / steps))
		for j in sides:
			var u := Vector2.from_angle(TAU * j / sides) * thick
			var v := Vector2.from_angle(TAU * (j + 1) / sides) * thick
			quad_out(at + turn * (a * (r + u.x) + Vector3.UP * u.y), at + turn * (b * (r + u.x) + Vector3.UP * u.y),
				at + turn * (b * (r + v.x) + Vector3.UP * v.y), at + turn * (a * (r + v.x) + Vector3.UP * v.y), col, at + turn * ((a + b) * 0.5 * r))


## Turns faces that nearly lie in line into one round surface, for things you want to lean on.
## Edges sharper than `most` stay edges. The shape itself stays as it is.
func soften(most := 0.92) -> void:
	var meet := {}
	for i in verts.size():
		var at := Vector3i((verts[i] * 2000.0).round())
		if meet.has(at):
			meet[at].append(i)
		else:
			meet[at] = PackedInt32Array([i])
	var limit := cos(most)
	var round_ := norms.duplicate()
	for at: Vector3i in meet:
		var here: PackedInt32Array = meet[at]
		for i in here:
			var own := norms[i]
			var sum := Vector3.ZERO
			for j in here:
				if own.dot(norms[j]) > limit:
					sum += norms[j]
			round_[i] = sum.normalized()
	norms = round_


func commit() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	if parts:
		arrays[Mesh.ARRAY_CUSTOM0] = _moves
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if parts else 0)
	return mesh
