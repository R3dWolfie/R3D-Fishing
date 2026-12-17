class_name Terrain
extends StaticBody3D
## The sea floor and the islands, from the baked map. The graphics card shapes
## one shared tile from a height texture; physics gets the same heights.

const HALF := 500.0
const CELL := 2.5
const N := 401
const TILE := 25                  # cells along one tile

var mat: ShaderMaterial
var _grid := PackedFloat32Array()
var _original: PackedFloat32Array
var _height_texture: ImageTexture
var _tiles: Dictionary = {}
var _cut := PackedByteArray()     # 255 at ground points a cave has opened


func _init() -> void:
	var raw := FileAccess.get_file_as_bytes("res://assets/map/heights.bin")
	assert(raw.size() == N * N * 2, "heights.bin is missing or the wrong size; run tools/make_map.py")
	_grid.resize(N * N)
	for i in N * N:
		_grid[i] = raw.decode_s16(i * 2) * 0.01
	_original = _grid.duplicate()
	_cut.resize(N * N)
	var caves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/map/caves.json"))
	for i: float in caves.cut:
		_cut[int(i)] = 255


## Exact ground height, on the same triangles you see and stand on.
func height(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / CELL, 0.0, N - 1.001)
	var fz := clampf((z + HALF) / CELL, 0.0, N - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var b := _grid[j * N + i + 1]
	var c := _grid[(j + 1) * N + i]
	if u + v < 1.0:
		var a := _grid[j * N + i]
		return a + (b - a) * u + (c - a) * v
	var d := _grid[(j + 1) * N + i + 1]
	return d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)


## Is the ground open here, where a cave comes out?
func is_cut(x: float, z: float) -> bool:
	var i := clampi(int((x + HALF) / CELL), 0, N - 2)
	var j := clampi(int((z + HALF) / CELL), 0, N - 2)
	return _cut[j * N + i] or _cut[j * N + i + 1] or _cut[(j + 1) * N + i] or _cut[(j + 1) * N + i + 1]


func slope(x: float, z: float) -> float:
	return Vector2(height(x + 1.5, z) - height(x - 1.5, z), height(x, z + 1.5) - height(x, z - 1.5)).length() / 3.0


## Turns something lying flat so it lies on the slope. `reach` is half its size.
func lean(x: float, z: float, reach: float) -> Basis:
	var up := Vector3(height(x - reach, z) - height(x + reach, z), reach * 2.0, height(x, z - reach) - height(x, z + reach)).normalized()
	return Basis(Quaternion(Vector3.UP, up))


func _ready() -> void:
	collision_layer = World.ROCK
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/terrain.gdshader")
	_height_texture = ImageTexture.create_from_image(_height_image())
	mat.set_shader_parameter("heights", _height_texture)
	mat.set_shader_parameter("isle_marks", IsleLand.new().colours())
	mat.set_shader_parameter("isle_palettes", PackedVector3Array(IsleLand.PALETTES.map(func(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b))))
	mat.set_shader_parameter("cut", ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_R8, _cut)))
	var tint := FileAccess.get_file_as_bytes("res://assets/map/tint.bin")
	mat.set_shader_parameter("tint", ImageTexture.create_from_image(Image.create_from_data(101, 101, false, Image.FORMAT_RGB8, tint)))
	var tile := _tile_mesh()
	var size := TILE * CELL
	for tj in (N - 1) / TILE:
		for ti in (N - 1) / TILE:
			var mi := MeshInstance3D.new()
			mi.mesh = tile
			mi.material_override = mat
			mi.position = Vector3(-HALF + ti * size, 0, -HALF + tj * size)
			add_child(mi)
			var col := CollisionShape3D.new()
			col.scale = Vector3.ONE * CELL
			col.position = mi.position + Vector3(size, 0, size) * 0.5
			add_child(col)
			var key := Vector2i(ti, tj)
			_tiles[key] = [mi, col]
			_update_tile(key)


func _height_image() -> Image:
	return Image.create_from_data(N, N, false, Image.FORMAT_RF, _grid.to_byte_array())


func apply_isles(land: IsleLand, before: Array[Vector2i]) -> void:
	var changed := land.tiles()
	for key: Vector2i in before:
		if not changed.has(key):
			changed.append(key)
	if changed.is_empty():
		return
	_grid = land.put(_original)
	_height_texture.update(_height_image())
	mat.set_shader_parameter("isle_marks", land.colours())
	for key: Vector2i in changed:
		_update_tile(key)


func _update_tile(key: Vector2i) -> void:
	var low := INF
	var high := -INF
	var part := PackedFloat32Array()
	for j in TILE + 1:
		for i in TILE + 1:
			var index := (key.y * TILE + j) * N + key.x * TILE + i
			var h := _grid[index]
			low = minf(low, h)
			high = maxf(high, h)
			part.append(NAN if _cut[index] else h / CELL)
	var pair: Array = _tiles[key]
	pair[0].custom_aabb = AABB(Vector3(0, low - 0.5, 0), Vector3(TILE * CELL, high - low + 1.0, TILE * CELL))
	var shape := HeightMapShape3D.new()
	shape.map_width = TILE + 1
	shape.map_depth = TILE + 1
	shape.map_data = part
	pair[1].shape = shape


func _tile_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var index := PackedInt32Array()
	for j in TILE + 1:
		for i in TILE + 1:
			verts.append(Vector3(i * CELL, 0, j * CELL))
	var w := TILE + 1
	for j in TILE:
		for i in TILE:
			var a := j * w + i
			index.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])      # split the way Jolt splits it
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
