class_name IsleLand
## Terrain patches are applied only after the original map has placed its scenery.

const PALETTES := [
	Color(1.10, 0.94, 0.82), Color(1.28, 0.78, 0.62), Color(0.70, 0.99, 1.19),
	Color(0.97, 0.75, 1.41), Color(0.78, 0.99, 0.81),
]
const NONE := [-1, -1, -1, -1, -1]
const ASSET := "res://assets/map/isles"
var plans: Array = JSON.parse_string(FileAccess.get_file_as_string(ASSET + ".json"))
var _raw := FileAccess.get_file_as_bytes(ASSET + ".bin")
var sites: Array = NONE.duplicate()


func center(isle: int, site := -2) -> Vector2:
	var choice: int = sites[isle] if site == -2 else site
	if choice < 0:
		return Vector2.INF
	var row: Array = plans[isle].sites[choice]
	return Vector2(row[0], row[1])


func which(at: Vector2, shore := false) -> int:
	for i in sites.size():
		var reach: float = plans[i].shore + 4.0 if shore else plans[i].radius
		if at.distance_squared_to(center(i)) < reach * reach:
			return i
	return -1


func choose(rows: Array, ships: Array) -> Array:
	var occupied := PackedVector2Array()
	for row: Array in rows:
		if row.size() >= 5 and row[2] is Vector3i and row[4] is Vector3:
			var at: Vector3 = row[4] if row[4] != Vector3.ZERO else Pieces.center(row[2])
			occupied.append(Vector2(at.x, at.z))
	for data: Variant in ships:
		if data is Dictionary and data.get("at") is Vector3:
			occupied.append(Vector2(data.at.x, data.at.z))
	var options: Array = []
	for i in plans.size():
		var clear: Array[int] = []
		var reach: float = plans[i].radius + 12.0
		for j in plans[i].sites.size():
			var at := center(i, j)
			var works := true
			for other in occupied:
				if at.distance_squared_to(other) < reach * reach:
					works = false
					break
			if works:
				clear.append(j)
		clear.append(-1)
		options.append(clear)
	var result := {"count": -1, "sites": NONE.duplicate()}
	_fit(0, options, [], 0, result)
	return result.sites


func _fit(i: int, options: Array, chosen: Array, used: int, best: Dictionary) -> void:
	if used + options.size() - i <= int(best.count):
		return
	if i == options.size():
		best.count = used
		best.sites = chosen.duplicate()
		return
	for j: int in options[i]:
		var fits := true
		if j >= 0:
			var at := center(i, j)
			for k in chosen.size():
				if chosen[k] >= 0 and at.distance_to(center(k, chosen[k])) < float(plans[i].radius + plans[k].radius):
					fits = false
					break
		if fits:
			chosen.append(j)
			_fit(i + 1, options, chosen, used + int(j >= 0), best)
			chosen.pop_back()


func tidy(raw: Variant) -> Array:
	if raw is not Array or raw.size() != plans.size():
		return NONE.duplicate()
	var out := NONE.duplicate()
	for i in plans.size():
		if raw[i] is int and raw[i] >= 0 and raw[i] < plans[i].sites.size():
			out[i] = raw[i]
	return out


func put(grid: PackedFloat32Array) -> PackedFloat32Array:
	var result := grid.duplicate()
	for i in sites.size():
		if sites[i] < 0:
			continue
		var row: Array = plans[i].sites[sites[i]]
		var w := int(row[4])
		var middle := center(i)
		var reach := pow(float(plans[i].radius) - Terrain.CELL * sqrt(2.0), 2)
		for z in int(row[5]):
			var at := (int(row[3]) + z) * Terrain.N + int(row[2])
			for x in w:
				var before := int(row[6]) + (z * w + x) * 2
				var offset := Vector2(at % Terrain.N + x, at / Terrain.N) * Terrain.CELL - Vector2.ONE * Terrain.HALF
				if offset.distance_squared_to(middle) < reach:
					result[at + x] = _raw.decode_s16(before) * 0.01
	return result


func tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in sites.size():
		if sites[i] < 0:
			continue
		var row: Array = plans[i].sites[sites[i]]
		for z in range(maxi(0, (int(row[3]) - 1) / Terrain.TILE), (int(row[3]) + int(row[5]) - 1) / Terrain.TILE + 1):
			for x in range(maxi(0, (int(row[2]) - 1) / Terrain.TILE), (int(row[2]) + int(row[4]) - 1) / Terrain.TILE + 1):
				var tile := Vector2i(x, z)
				if not out.has(tile):
					out.append(tile)
	return out


func colours() -> PackedVector4Array:
	var marks := PackedVector4Array()
	for i in sites.size():
		var at := center(i)
		marks.append(Vector4(at.x if is_finite(at.x) else 5000.0, at.y if is_finite(at.y) else 5000.0, plans[i].shore, 0))
	return marks
