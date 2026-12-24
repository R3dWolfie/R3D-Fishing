class_name LittleKit
extends RefCounted
## Smooth skins out of rows of points, for soft animals that bend. Every point can also know
## how it sways (CUSTOM0.xyz, when: w) and where it goes when a fin is folded (CUSTOM1.xyz).

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var uvs := PackedVector2Array()
var uvs2 := PackedVector2Array()
var sways := PackedFloat32Array()
var folds := PackedFloat32Array()
var index := PackedInt32Array()


## Rows of points become a skin. With `closed` the last column joins the first. `about` gets
## row and column and gives back [uv, uv2]. Outside is away from the middle of each row, or
## towards `front` for something flat.
func grid(rows: Array[PackedVector3Array], closed: bool, about: Callable, front := Vector3.ZERO) -> void:
	var wide := rows[0].size()
	var high := rows.size()
	var start := verts.size()
	var made := PackedVector3Array()
	var out := 0.0
	for i in high:
		var up := rows[maxi(i - 1, 0)]
		var down := rows[mini(i + 1, high - 1)]
		var row := rows[i]
		var middle := Vector3.ZERO
		for p in row:
			middle += p / wide
		for j in wide:
			var l := posmod(j - 1, wide) if closed else maxi(j - 1, 0)
			var r := (j + 1) % wide if closed else mini(j + 1, wide - 1)
			var n := (down[j] - up[j]).cross(row[r] - row[l])
			out += n.dot(front if front != Vector3.ZERO else row[j] - middle)
			made.append(n)
			var both: Array = about.call(i, j)
			verts.append(row[j])
			uvs.append(both[0])
			uvs2.append(both[1])
			sways.append_array([0.0, 0.0, 0.0, 0.0])
			folds.append_array([0.0, 0.0, 0.0, 0.0])
	var turn := signf(out)
	for i in made.size():
		var n := made[i] * turn
		if n.length_squared() < 1e-16:
			# The tip of something round: whatever its neighbours say.
			var row := i / wide
			n = Vector3.ZERO
			var near := mini(row + 1, high - 1) if row == 0 else maxi(row - 1, 0)
			for j in wide:
				n += made[near * wide + j] * turn
		norms.append(n.normalized())
	for i in high - 1:
		for j in (wide if closed else wide - 1):
			var a := start + i * wide + j
			var b := start + i * wide + (j + 1) % wide
			if turn > 0.0:
				index.append_array([a, b, a + wide, b, b + wide, a + wide])
			else:
				index.append_array([a, a + wide, b, b, a + wide, b + wide])


## A round tube through these points, thinner to its end. uv.y says how far along.
func tube(points: PackedVector3Array, r: float, sides: int, kind: float) -> void:
	var rows: Array[PackedVector3Array] = []
	var last := points.size() - 1
	var side := Vector3.ZERO
	for i in points.size():
		var way := (points[mini(i + 1, last)] - points[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT)
		side = (side - way * side.dot(way)).normalized()
		var up := side.cross(way)
		var thick := r * pow(1.0 - float(i) / last * 0.94, 0.8)
		var row := PackedVector3Array()
		for j in sides:
			var a := TAU * j / sides
			row.append(points[i] + (side * cos(a) + up * sin(a)) * thick)
		rows.append(row)
	grid(rows, true, func(i: int, j: int) -> Array: return [Vector2(float(j) / sides, float(i) / last), Vector2(kind, 0.0)])


## Everything from `from` on sways round `root`, the further away the more.
func sway(from: int, root: Vector3, way: Vector3, reach: float, phase: float) -> void:
	for i in range(from, verts.size()):
		var far := clampf(verts[i].distance_to(root) / reach, 0.0, 1.2)
		set_sway(i, way * far * far, phase + far * 1.6)


func set_sway(i: int, by: Vector3, phase: float) -> void:
	sways[i * 4] = by.x
	sways[i * 4 + 1] = by.y
	sways[i * 4 + 2] = by.z
	sways[i * 4 + 3] = phase


func set_fold(i: int, by: Vector3) -> void:
	folds[i * 4] = by.x
	folds[i * 4 + 1] = by.y
	folds[i * 4 + 2] = by.z


static func curve(list: PackedVector3Array, steps: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in list.size() - 1:
		for k in steps:
			out.append(list[i].cubic_interpolate(list[i + 1], list[maxi(i - 1, 0)], list[mini(i + 2, list.size() - 1)], float(k) / steps))
	out.append(list[-1])
	return out


func commit() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uvs2
	arrays[Mesh.ARRAY_CUSTOM0] = sways
	arrays[Mesh.ARRAY_CUSTOM1] = folds
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	return mesh
