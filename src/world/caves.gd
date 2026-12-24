class_name Caves
extends StaticBody3D
## The baked cave network: rock to bump into, where there's open space, and
## where air is trapped below the sea. Shapes come from tools/cave_plan.py.

const FAR := 5.0                 # "deep in rock" for places with no data
const ROCK_FAR := 220.0          # how far off the rock is still drawn

var terrain: Terrain
var halls: Array = []            # {name, at, r, floor, water, land}
var bells: Array = []            # {at, r, water}
var runs: Array = []             # tunnels, as lists of points
var fish_spots := PackedVector3Array()
var mat: ShaderMaterial
var _low := Vector3.ZERO
var _voxel := 1.25
var _n := 16
var _where := {}                 # Vector3i block -> offset into _field
var _field: PackedByteArray
var _floors := {}


func _ready() -> void:
	collision_layer = World.ROCK
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/map/caves.json"))
	_low = Vector3(data.low[0], data.low[1], data.low[2])
	_voxel = data.voxel
	_n = int(data.block)
	_field = FileAccess.get_file_as_bytes("res://assets/map/cave_field.bin")
	for i in data.field.size():
		var b: Array = data.field[i]
		_where[Vector3i(b[0], b[1], b[2])] = i * _n * _n * _n
	for h: Dictionary in data.halls:
		h.at = Vector3(h.at[0], h.at[1], h.at[2])
		h.r = Vector3(h.r[0], h.r[1], h.r[2])
		halls.append(h)
	for b: Dictionary in data.bells:
		b.at = Vector3(b.at[0], b.at[1], b.at[2])
		bells.append(b)
	for r: Array in data.runs:
		var points := PackedVector3Array()
		for p: Array in r:
			points.append(Vector3(p[0], p[1], p[2]))
		runs.append(points)
	for p: Array in data.fish:
		fish_spots.append(Vector3(p[0], p[1], p[2]))
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/cave.gdshader")
	for key: String in ["heights", "tint"]:
		mat.set_shader_parameter(key, terrain.mat.get_shader_parameter(key))
	_rock(data.rock)
	_pools()
	_dress(data.decor)
	_shut_far_mouths("distance")
	Settings.changed.connect(_shut_far_mouths)


## The ground closes the openings from where the rock behind them isn't drawn any more.
func _shut_far_mouths(key: String) -> void:
	if key == "distance" and terrain != null and terrain.mat != null:
		terrain.mat.set_shader_parameter("rock_far", ROCK_FAR * Settings.now.distance - 20.0)     # a block of it is 20 m wide


func _rock(blocks: Array) -> void:
	var raw := FileAccess.get_file_as_bytes("res://assets/map/cave_rock.bin")
	for b: Array in blocks:
		var at := int(b[0])
		var split := at + int(b[1]) * 12
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = raw.slice(at, split).to_vector3_array()
		arrays[Mesh.ARRAY_INDEX] = raw.slice(split, split + int(b[2]) * 4).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		Settings.draw_until(mi, ROCK_FAR)
		add_child(mi)
		var shape := mesh.create_trimesh_shape()
		shape.backface_collision = true
		var col := CollisionShape3D.new()
		col.shape = shape
		add_child(col)


func _pools() -> void:
	var water := ShaderMaterial.new()
	water.shader = preload("res://shaders/pool.gdshader")
	for room: Dictionary in halls + bells:
		if room.get("land", false):
			continue
		var size: Vector3 = room.r if room.r is Vector3 else Vector3.ONE * float(room.r)
		var disc := PlaneMesh.new()
		disc.size = Vector2(size.x + 2.0, size.z + 2.0) * 2.0
		var mi := MeshInstance3D.new()
		mi.mesh = disc
		mi.material_override = water
		mi.position = Vector3(room.at.x, room.water, room.at.z)
		Settings.draw_until(mi, 90.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _dress(list: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var spike := MeshKit.new()
	var stub := MeshKit.new()
	for i in 3:
		var a := i * 2.1
		var p := Vector3(cos(a), 0, sin(a)) * 0.28 * (i % 2 + 0.6)
		var tall := 1.5 - i * 0.4
		spike.rod(p + Vector3(0, 0.3, 0), p - Vector3(0, tall, 0), 0.24 - i * 0.04, 0.015, 5, Color("8d7b70").darkened(0.08 * i))
		stub.rod(p - Vector3(0, 0.3, 0), p + Vector3(0, tall * 0.85, 0), 0.28 - i * 0.04, 0.03, 5, Color("9a8778").darkened(0.08 * i))
	var shroom := MeshKit.new()
	for i in 4:
		var a := i * 1.8
		var p := Vector3(cos(a), 0, sin(a)) * (0.1 + 0.09 * i)
		var tall := 0.22 + 0.1 * (i % 3)
		shroom.rod(p - Vector3(0, 0.1, 0), p + Vector3(0, tall, 0), 0.03, 0.025, 4, Color("cfe0d8"))
		shroom.rod(p + Vector3(0, tall - 0.02, 0), p + Vector3(0, tall + 0.09, 0), 0.13, 0.03, 7, MeshKit.glow(Color("5fe0b0"), 0.55))
	var meshes := {"spike": spike.commit(), "stub": stub.commit(), "shroom": shroom.commit()}
	var paint := Scenery.material()
	var groups := {}
	var lit := 0
	for d: Array in list:
		var at := Vector3(d[1], d[2], d[3])
		var key := [d[0], Vector3i((at / 60.0).floor())]
		groups.get_or_add(key, []).append(Transform3D(Basis(Vector3.UP, d[4]).scaled(Vector3.ONE * float(d[5])), at))
		if d[0] == "shroom":
			lit += 1
			if lit % 3 == 0:
				_glow(at + Vector3(0, 0.7, 0), Color("5fe0b0"), 7.0, 0.8)
	for key: Array in groups:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[key[0]]
		mm.instance_count = groups[key].size()
		for i in groups[key].size():
			mm.set_instance_transform(i, groups[key][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = paint
		Settings.draw_until(node, 130.0)
		add_child(node)


func _glow(at: Vector3, color: Color, reach: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = reach
	light.light_energy = energy
	light.position = at
	light.distance_fade_enabled = true
	light.distance_fade_begin = 32.0
	light.distance_fade_length = 10.0
	add_child(light)


func _cell(x: int, y: int, z: int) -> float:
	var at: int = _where.get(Vector3i(x / _n, y / _n, z / _n), -1)
	if at < 0 or x < 0 or y < 0 or z < 0:
		return FAR
	return _field.decode_s8(at + ((x % _n) * _n + y % _n) * _n + z % _n) * 0.04


## Under 0 in open cave, over 0 in rock. Says nothing about the sea or the sky.
func value(p: Vector3) -> float:
	var g := (p - _low) / _voxel
	var x := floori(g.x)
	var y := floori(g.y)
	var z := floori(g.z)
	var u := g.x - x
	var v := g.y - y
	var w := g.z - z
	var a := lerpf(lerpf(_cell(x, y, z), _cell(x + 1, y, z), u), lerpf(_cell(x, y + 1, z), _cell(x + 1, y + 1, z), u), v)
	var b := lerpf(lerpf(_cell(x, y, z + 1), _cell(x + 1, y, z + 1), u), lerpf(_cell(x, y + 1, z + 1), _cell(x + 1, y + 1, z + 1), u), v)
	return lerpf(a, b, w)


func is_open(p: Vector3) -> bool:
	return value(p) < 0.0


## In a cave, with rock overhead.
func is_inside(p: Vector3) -> bool:
	return p.y < terrain.height(p.x, p.z) - 0.2 and is_open(p)


## The cave floor below a point in open space.
func floor_under(p: Vector3) -> float:
	var memo := Vector3i((p * 4.0).round())
	if _floors.has(memo):
		return _floors[memo]
	var y := p.y
	var was := value(p)
	for i in 60:
		var now := value(Vector3(p.x, y - 0.5, p.z))
		if now >= 0.0:
			y -= 0.5 * was / (was - now) if now > was else 0.5
			break
		was = now
		y -= 0.5
	_floors[memo] = y
	return y


## How buried a point is: 0 in the open, 1 well inside.
func cover(p: Vector3) -> float:
	var over := terrain.height(p.x, p.z) - p.y
	return clampf((over - 1.2) / 5.0, 0.0, 1.0) if over > 1.2 and value(p) < 0.6 else 0.0


## Where water stops in the trapped air around a point, or NAN if there is none.
func air_line(p: Vector3) -> float:
	if p.y > terrain.height(p.x, p.z) - 0.5:
		return NAN
	for h: Dictionary in halls:
		var d: Vector3 = p - h.at
		if not h.land and absf(d.y) < h.r.y + 4.0 and (d.x / (h.r.x + 2.5)) ** 2 + (d.z / (h.r.z + 2.5)) ** 2 < 1.0:
			return h.water
	for b: Dictionary in bells:
		var d: Vector3 = p - b.at
		if absf(d.y) < b.r + 2.0 and Vector2(d.x, d.z).length() < b.r + 1.0:
			return b.water
	return NAN


func hall_at(p: Vector3) -> String:
	for h: Dictionary in halls:
		var d: Vector3 = (p - h.at) / h.r
		if d.length() < 1.1:
			return h.name
	return ""
