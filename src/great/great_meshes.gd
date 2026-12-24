class_name GreatMeshes
extends RefCounted
## The shapes of the great one, in units of half a head. The head is baked (tools/make_great.py),
## everything else is plain rows of points that shaders/great.gdshaderinc puts in their place.
## Made once, on a thread, and only when it's needed.

const HEAD := "res://assets/map/great.bin"
const PLEATS := 6                  # folds of the mane between two rays
const RAYS := [8, 7]               # in the two layers of the mane

static var _done := {}
static var _one := Mutex.new()     # several of them are built at the same time


## How thick the body is, a share of the way back.
static func radius(share: float, row: Array) -> float:
	var f := pow(clampf(share, 0.0, 1.0), 0.9) * (row.size() - 1)
	var i := mini(int(f), row.size() - 2)
	return lerpf(row[i], row[i + 1], f - i)


## {part number: mesh}. `long` is the length of the body, `coarse` for slow computers and for the small ones.
static func all(long: float, thick: Array, coarse: bool) -> Dictionary:
	var key := "%.1f %s %s" % [long, thick, coarse]
	_one.lock()
	if not _done.has(key):
		_done[key] = {
			0: _head(coarse), 1: _body(long, thick, 130 if coarse else 280, 24 if coarse else 44), 2: _crest(long, thick, 130 if coarse else 280),
			3: _mane(18 if coarse else 36, 6 if coarse else 12), 4: _whiskers(), 5: _eyes(), 6: _gleams(),
		}
	var parts: Dictionary = _done[key]
	_one.unlock()
	return parts


static func made(long: float, thick: Array, coarse: bool) -> bool:
	if not _one.try_lock():
		return false
	var there := _done.has("%.1f %s %s" % [long, thick, coarse])
	_one.unlock()
	return there


static func triangles(of: Dictionary) -> int:
	var n := 0
	for mesh: ArrayMesh in of.values():
		n += mesh.surface_get_array_index_len(0) / 3
	return n


static func _mesh(verts: PackedVector3Array, norms: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, index: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	if not uv.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _head(coarse: bool) -> ArrayMesh:
	var packed := FileAccess.get_file_as_bytes(HEAD)
	var raw := packed.decompress_dynamic(4000000, FileAccess.COMPRESSION_GZIP)
	var points := raw.decode_s32(0) * 12
	var fine := raw.decode_s32(4) * 4
	var from := 12 + points * 2
	var index := raw.slice(from + fine) if coarse else raw.slice(from, from + fine)
	return _mesh(raw.slice(12, 12 + points).to_vector3_array(), raw.slice(12 + points, from).to_vector3_array(), PackedVector2Array(), PackedVector2Array(), index.to_int32_array())


## Two triangles for each field of `rows` by `wide` points.
static func _fields(index: PackedInt32Array, start: int, rows: int, wide: int) -> void:
	for i in rows - 1:
		for j in wide - 1:
			var a := start + i * wide + j
			index.append_array([a, a + 1, a + wide, a + 1, a + wide + 1, a + wide])


static func _body(long: float, thick: Array, rings: int, around: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	var l := 0.0
	var step := long / (rings - 1)
	for i in rings:
		var share := float(i) / (rings - 1)
		var r := radius(share, thick)
		if i > 0:
			l += step / ((r + radius(share - 1.0 / (rings - 1), thick)) / 12.0)          # scales get smaller with the body
		for j in around + 1:
			var a := TAU * j / around
			var out := Vector3(sin(a), cos(a), 0)
			verts.append(out * r + Vector3(0, 0, share * long))
			norms.append(out)
			uv.append(Vector2(l, 1.0 - absf(1.0 - a / PI)))
			uv2.append(Vector2(share, 1.0 if a < PI else -1.0))
	_fields(index, 0, rings, around + 1)
	return _mesh(verts, norms, uv, uv2, index)


## The fin along the back, and the wide one it ends in.
static func _crest(long: float, thick: Array, rings: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	var l := 0.0
	var step := long / (rings - 1)
	for i in rings:
		var share := float(i) / (rings - 1)
		var r := radius(share, thick)
		if i > 0:
			l += step / ((r + radius(share - 1.0 / (rings - 1), thick)) / 12.0)
		var k := r / 6.0
		var peak := absf(fposmod(l / 2.2, 1.0) - 0.5) * 2.0
		var high := k * (3.6 + 1.1 * sin(l * 0.16 + 1.0)) * (0.78 + 0.22 * pow(peak, 1.5)) * smoothstep(0.0, 14.0, l)
		for j in 6:
			var v := j / 5.0
			verts.append(Vector3(k * 0.45 * sin(l * 0.42) * pow(v, 1.3), r * 0.93 + (high + r * 0.07) * v, share * long + high * 0.35 * pow(v, 1.5)))
			norms.append(Vector3.RIGHT)
			uv.append(Vector2(l / 2.2, v))
			uv2.append(Vector2(2.0, 0.0))
	_fields(index, 0, rings, 6)
	var start := verts.size()
	var end := radius(1.0, thick) * 1.0
	for i in 61:
		var u := -1.0 + i / 30.0
		var peak := absf(cos(PI * (u + 1.0) * 4.0))
		var a := u * 1.15
		var reach := end * 10.5 * (0.62 + 0.38 * pow(absf(u), 1.2)) * (0.88 + 0.12 * peak)
		for j in 10:
			var v := j / 9.0
			verts.append(Vector3(end * 0.6 * sin(u * 5.0) * v, sin(a) * reach * v, long - end + cos(a) * reach * v))
			norms.append(Vector3.RIGHT)
			uv.append(Vector2((u + 1.0) * 4.0, v))
			uv2.append(Vector2(1.0, 0.0))
	_fields(index, start, 61, 10)
	return _mesh(verts, norms, uv, uv2, index)


## Only where on the mane each point is: which ray, how far out, which layer.
static func _mane(across: int, out: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	for layer in 2:
		for side: float in [1.0, -1.0]:
			for i in int(RAYS[layer]) - 1:
				var start := verts.size()
				for a in across + 1:
					var u := minf(float(a) / across, 0.9999)
					for b in out:
						var v := float(b) / (out - 1)
						verts.append(Vector3(i + u, v, layer))
						norms.append(Vector3.BACK)
						uv.append(Vector2((i + u) * PLEATS, v))
						uv2.append(Vector2(layer, side))
				_fields(index, start, across + 1, out)
	return _mesh(verts, norms, uv, uv2, index)


## Three long ones on each side, thin from the start and thinner to the end. They hang down
## close to the chin: longer ones would run across the eyes, or right into somebody's face.
static func _whiskers() -> ArrayMesh:
	const LINES := [
		[Vector3(1.22, -0.45, 4.3), Vector3(3.1, -0.7, 5.6), Vector3(4.9, -3.2, 4.2), Vector3(5.6, -7.4, 1.2), 0.0100],
		[Vector3(1.15, -0.62, 4.0), Vector3(2.6, -1.6, 5.0), Vector3(3.9, -4.8, 3.6), Vector3(4.3, -8.6, 1.4), 0.0088],
		[Vector3(0.55, -1.45, 3.6), Vector3(1.2, -3.0, 4.4), Vector3(2.1, -5.8, 3.4), Vector3(2.4, -9.4, 1.8), 0.0078],
	]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	for n in LINES.size():
		for s: float in [1.0, -1.0]:
			var line: Array = LINES[n]
			var points := PackedVector3Array()
			for i in 45:
				var t := i / 44.0
				var p := Vector3(line[0]).bezier_interpolate(line[1], line[2], line[3], t)
				p *= Vector3(s, 1.0 - 0.12 * float(s < 0.0), 1.0 + 0.15 * float(s < 0.0))
				p.z *= -1.38 if p.z > 0.0 else -1.12
				points.append(p)
			var start := verts.size()
			for i in 45:
				var t := i / 44.0
				var way := (points[mini(i + 1, 44)] - points[maxi(i - 1, 0)]).normalized()
				var side := way.cross(Vector3.UP).normalized()
				var up := side.cross(way)
				# A little cushion where it grows, a small bead at the tip.
				var r := float(line[4]) * pow(1.0 - t, 0.7) + 0.0022 + 0.020 * exp(-pow(t * 42.0, 2.0)) + 0.016 * exp(-pow((t - 0.98) * 70.0, 2.0))
				for j in 7:
					var a := TAU * j / 6.0
					var out := side * cos(a) + up * sin(a)
					verts.append(points[i] + out * r)
					norms.append(out)
					uv.append(Vector2(t, j / 6.0))
					uv2.append(Vector2(n * 2.1 + s, r))
			_fields(index, start, 45, 7)
	return _mesh(verts, norms, uv, uv2, index)


## A flat square for each eye.
static func _gleams() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	for k in 12:
		var start := verts.size()
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			verts.append(Vector3(c.x, c.y, 0))
			norms.append(Vector3.BACK)
			uv.append(c * 0.5 + Vector2(0.5, 0.5))
			uv2.append(Vector2(k, 0))
		_fields(index, start, 2, 2)
	return _mesh(verts, norms, uv, uv2, index)


## Twelve balls with two lids each. The shader knows where they sit and how far each is shut.
static func _eyes() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	for k in 12:
		var start := verts.size()
		for i in 13:
			var th := PI * i / 12.0
			for j in 21:
				var a := TAU * j / 20.0
				var d := Vector3(sin(th) * cos(a), cos(th), sin(th) * sin(a))
				verts.append(d)
				norms.append(d)
				uv.append(Vector2.ZERO)
				uv2.append(Vector2(k, 0.0))
		_fields(index, start, 13, 21)
		for lid in 2:
			start = verts.size()
			for i in 8:
				for j in 21:
					verts.append(Vector3(i / 7.0, TAU * j / 20.0, 0.0))
					norms.append(Vector3.UP)
					uv.append(Vector2(i / 7.0, TAU * j / 20.0))
					uv2.append(Vector2(k, lid + 1.0))
			_fields(index, start, 8, 21)
	return _mesh(verts, norms, uv, uv2, index)
