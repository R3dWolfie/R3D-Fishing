class_name Terrain
extends StaticBody3D
## Island, shallow shelf and the trench off the end of the pier.
## Built from fixed noise, so every player has exactly the same sea floor.

const HALF := 180.0
const CELL := 2.5
const N := 145             # grid points per side
const SHORE := 34.0
const TRENCH := Vector2(0, -105)
const TRENCH_SIZE := Vector2(95, 42)
const FLOOR_DEPTH := 60.0

var _grid := PackedFloat32Array()


func _init() -> void:
	var broad := FastNoiseLite.new()
	broad.seed = 11
	broad.frequency = 0.018
	var fine := FastNoiseLite.new()
	fine.seed = 23
	fine.frequency = 0.06
	_grid.resize(N * N)
	for j in N:
		for i in N:
			var x := -HALF + i * CELL
			var z := -HALF + j * CELL
			_grid[j * N + i] = _shape(x, z, broad.get_noise_2d(x, z), fine.get_noise_2d(x, z))


func _shape(x: float, z: float, broad: float, fine: float) -> float:
	var r := Vector2(x, z).length() + broad * 9.0
	var d := r - SHORE
	var land := 0.0
	if d < 0.0:
		land = minf(-d * 0.22, 2.2) + smoothstep(-14.0, -34.0, d) * 3.0 + fine * 0.35
	else:
		land = -(minf(d, 50.0) * 0.24 + maxf(d - 50.0, 0.0) * 0.13) + fine * minf(d * 0.12, 1.6)
	# Keep the ground by the pier low and flat so it meets the planks.
	var lane := smoothstep(-14.0, -22.0, z) * (1.0 - smoothstep(3.0, 8.0, absf(x)))
	if z > -40.0:
		land = lerpf(land, minf(land, 0.7), lane)
	var e := ((Vector2(x, z) - TRENCH) / TRENCH_SIZE).length() + broad * 0.12 + fine * 0.05
	var m := 1.0 - smoothstep(0.55, 1.08, e)
	# Two rough ledges on the way down.
	m += sin(m * TAU * 2.0) * 0.045
	return lerpf(land, -FLOOR_DEPTH + broad * 5.0 + fine * 2.5, m)


## Ground height, matching the mesh closely enough for fish and hooks.
func height(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / CELL, 0.0, N - 1.001)
	var fz := clampf((z + HALF) / CELL, 0.0, N - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var a := _grid[j * N + i]
	var b := _grid[j * N + i + 1]
	var c := _grid[(j + 1) * N + i]
	var d := _grid[(j + 1) * N + i + 1]
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), v)


func slope(x: float, z: float) -> float:
	return Vector2(height(x + 1.5, z) - height(x - 1.5, z), height(x, z + 1.5) - height(x, z - 1.5)).length() / 3.0


func _paint(mid: Vector3, normal: Vector3, k: float) -> Color:
	var c: Color
	if mid.y > 1.5 and normal.y > 0.8:
		c = Color("7fb34f").lerp(Color("94c45c"), k)
	elif mid.y > -2.0:
		c = Color("ecd6a0").lerp(Color("f4e2b4"), k)
	else:
		var deep := smoothstep(8.0, 45.0, -mid.y)
		c = Color("d3c594").lerp(Color("5b6a86"), deep).lerp(Color("6d7f86"), k * 0.3)
	if normal.y < 0.72:
		c = Color("8a7f78").lerp(Color("4d5470"), smoothstep(4.0, 40.0, -mid.y)).lerp(Color("6d6670"), k * 0.4)
	return c


func _ready() -> void:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for j in N - 1:
		for i in N - 1:
			var p: Array[Vector3] = []
			for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				p.append(Vector3(-HALF + (i + o.x) * CELL, _grid[(j + o.y) * N + i + o.x], -HALF + (j + o.y) * CELL))
			# Alternate the diagonal so slopes don't all lean one way.
			var halves := [[0, 1, 2], [0, 2, 3]] if (i + j) % 2 == 0 else [[0, 1, 3], [1, 2, 3]]
			for t: Array in halves:
				var a := p[t[0]]
				var b := p[t[1]]
				var c := p[t[2]]
				var n := (c - a).cross(b - a).normalized()
				kit.tri(a, b, c, _paint((a + b + c) / 3.0, n, rng.randf()))
	var mesh := kit.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/terrain.gdshader")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(kit.verts)
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)
