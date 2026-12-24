class_name SeaSheet
## The mesh the sea is drawn on: small squares round the camera, and further out one box of twice
## as wide squares after the other, to far beyond where anybody can see. UV2.x says how wide the
## squares are at a point, so that the shader leaves out waves that are too short for them.


## `half` is how far the smallest squares reach from the middle, in whole pairs of `cell`. The
## outermost row ends at `far`.
static func make(half: float, cell: float, far: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var wide := PackedVector2Array()
	var index := PackedInt32Array()
	var many := roundi(half / cell) * 2
	var inner := 0
	while true:
		var start := verts.size()
		var reach := many * cell * 0.5
		var last := reach * 1.12 >= far
		for j in many + 1:
			for i in many + 1:
				var at := Vector3(i * cell - reach, 0, j * cell - reach)
				if last:
					at.x = signf(at.x) * (far if absf(at.x) >= reach else absf(at.x))
					at.z = signf(at.z) * (far if absf(at.z) >= reach else absf(at.z))
				verts.append(at)
				norms.append(Vector3.UP)
				wide.append(Vector2(cell, 0))
		for j in many:
			for i in many:
				if inner > 0 and i >= inner and i < many - inner and j >= inner and j < many - inner:
					continue
				var a := Vector2i(i, j)
				var b := Vector2i(i + 1, j)
				var c := Vector2i(i, j + 1)
				var d := Vector2i(i + 1, j + 1)
				# Along its rim every second point slides onto the one before it: the next box has none there.
				var spots := [a, b, c, d]
				if not last and (i == 0 or j == 0 or i == many - 1 or j == many - 1):
					for k in 4:
						var p: Vector2i = spots[k]
						if (p.x == 0 or p.x == many) and p.y % 2 == 1:
							p.y -= 1
						if (p.y == 0 or p.y == many) and p.x % 2 == 1:
							p.x -= 1
						spots[k] = p
				var of := PackedInt32Array()
				for p: Vector2i in spots:
					of.append(start + p.y * (many + 1) + p.x)
				# The long side of the triangles changes, so there's no pattern in one direction.
				var tris := [of[0], of[1], of[2], of[1], of[3], of[2]] if (i + j) % 2 == 0 else [of[0], of[1], of[3], of[0], of[3], of[2]]
				for k in 2:
					if tris[k * 3] != tris[k * 3 + 1] and tris[k * 3 + 1] != tris[k * 3 + 2] and tris[k * 3] != tris[k * 3 + 2]:
						index.append_array([tris[k * 3], tris[k * 3 + 1], tris[k * 3 + 2]])
		if last:
			break
		inner = many / 4
		cell *= 2.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV2] = wide
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
