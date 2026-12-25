class_name GreatLanterns
extends Node3D
## The bay by night, as one sees it from up there: small paper lanterns on the water, in a double
## row along her low way, in rings round the islands and strewn between them, and on every beach.
## They light up one after the other, from the pier outwards, as she rises; the farthest go out
## first when she says goodbye. All of it is one mesh drawn many times, only on screens.

const PIER := Vector2(0, -62)
const FROM := 1.4                    # seconds into the ride: the first one
const PACE := 66.0                   # metres a second it spreads
const ISLES := [Vector3(0, 0, 36), Vector3(-286, -37, 48), Vector3(118, 90, 11), Vector3(-92, 122, 12), Vector3(205, 150, 11), Vector3(30, 268, 17), Vector3(-150, 40, 11), Vector3(330, -60, 14)]        # x, z, how far to the water
const BESIDE := 41.0                 # metres from the middle of her way

var coarse := false
var built := false
var _mats: Array[ShaderMaterial] = []
var _spots: Array[Vector4] = []      # x, height of the ground or -100 on the water, z, how big
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "Lanterns"
	hide()


## Where they all lie. The same on every computer.
func build(world: World, way: GreatFlight) -> void:
	built = true
	_rng.seed = 77
	var land := world.terrain
	# A street along her way: past the islands and out through the gate, and later between the boats and home.
	for row: Array in [[7.4, 18.6, 15.0], [41.4, 58.4, 17.0]]:
		var f := way.come(row[0])
		var last := way.come(row[1])
		while f < last:
			var p := way.on_way(f)
			var dir := way.way_there(f)
			var side := Vector2(-dir.z, dir.x).normalized()
			for s: float in [-1.0, 1.0]:
				_put(land, Vector2(p.x, p.z) + side * s * (BESIDE + _rng.randf_range(-2.0, 6.0)) + _off(3.0), _rng.randf_range(0.9, 1.25))
				if _rng.randf() < 0.55:
					_put(land, Vector2(p.x, p.z) + side * s * (BESIDE + _rng.randf_range(10.0, 30.0)) + _off(5.0), _rng.randf_range(0.7, 1.0))
			f += row[2] * (1.6 if coarse else 1.0)
	# Rings in the shallow water round the islands, and lamps on their beaches.
	for isle: Vector3 in ISLES:
		var round_ := TAU * (isle.z + 9.0)
		for ring: Array in [[-3.5, 9.0, 1.0], [7.0, 7.5, 1.0], [19.0, 13.0, 0.8]]:
			var many := int(round_ / float(ring[1]))
			for i in many:
				var a := (i + _rng.randf_range(-0.3, 0.3)) * TAU / many
				_put(land, Vector2(isle.x, isle.y) + Vector2.from_angle(a) * (isle.z + float(ring[0]) + _rng.randf_range(-2.5, 2.5)), float(ring[2]) * _rng.randf_range(0.8, 1.15))
	# Round the feet of the rock gate.
	for foot: float in [-1.0, 1.0]:
		var at := Vector2(SeaGate.AT.x, SeaGate.AT.z) + Vector2.from_angle(-SeaGate.TURN) * foot * (SeaGate.WIDE + 32.0)
		for i in 22:
			_put(land, at + Vector2.from_angle(i * TAU / 22.0) * _rng.randf_range(44.0, 54.0), _rng.randf_range(1.0, 1.4))
	# And some that drifted off, in loose swarms.
	for i in (24 if coarse else 46):
		var at := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * 430.0
		for k in _rng.randi_range(5, 13):
			_put(land, at + _off(30.0), _rng.randf_range(0.65, 1.0))
	_make()


func _off(by: float) -> Vector2:
	return Vector2(_rng.randfn(0.0, by), _rng.randfn(0.0, by))


func _put(land: Terrain, at: Vector2, size: float) -> void:
	# Not on the pier, nor where the boats lie, nor inside a hill.
	if absf(at.x) < 9.0 and at.y > -76.0 and at.y < -20.0 or _spots.size() >= 1600:
		return
	var high := land.height(at.x, at.y)
	if high > 3.4:
		return
	_spots.append(Vector4(at.x, high if high > 0.15 else -100.0, at.y, size))


func _make() -> void:
	# The paper and its light are two of the same: filled side by side, a copy may lose where they stand.
	var both: Array[MultiMesh] = []
	for mesh: Mesh in [_lantern(), _light()]:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = mesh
		many.instance_count = _spots.size()
		both.append(many)
	for i in _spots.size():
		var s := _spots[i]
		var at := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(s.x, maxf(s.y, 0.0), s.z))
		var look := Color(_rng.randf(), (FROM + Vector2(s.x, s.z).distance_to(PIER) / PACE + _rng.randf_range(0.0, 0.8)) / 20.0, float(s.y < -50.0), s.w)
		for many in both:
			many.set_instance_transform(i, at)
			many.set_instance_custom_data(i, look)
	for part in 2:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/great_lantern.gdshader") if part == 0 else preload("res://shaders/great_lantern_light.gdshader")
		m.render_priority = part * 4
		_mats.append(m)
		var node := MultiMeshInstance3D.new()
		node.multimesh = both[part]
		node.material_override = m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-700, -20, -700), Vector3(1400, 60, 1400))
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(node)


## Paper round a small light in a frame of twigs, on a little raft of leaves.
static func _lantern() -> ArrayMesh:
	var k := MeshKit.new()
	const PAPER := Color(1.0, 0.72, 0.36)
	const LEAF := Color(0.20, 0.34, 0.17)
	const TWIG := Color(0.24, 0.16, 0.11)
	const SIDES := 6
	for i in 5:
		var a := i * TAU / 5.0 + 0.3
		k.blob(Vector3(cos(a) * 0.42, 0.05, sin(a) * 0.42), Vector3(0.36, 0.045, 0.24), LEAF.lightened(0.06 * (i % 3)), 4, 8)
	k.rod(Vector3(0, 0.08, 0), Vector3(0, 0.15, 0), 0.36, 0.34, SIDES, TWIG)
	k.rod(Vector3(0, 0.15, 0), Vector3(0, 0.56, 0), 0.28, 0.40, SIDES, PAPER, false)
	k.rod(Vector3(0, 0.56, 0), Vector3(0, 0.96, 0), 0.40, 0.25, SIDES, PAPER.lightened(0.15), false)
	k.rod(Vector3(0, 0.55, 0), Vector3(0, 0.585, 0), 0.415, 0.415, SIDES, TWIG)
	k.rod(Vector3(0, 0.95, 0), Vector3(0, 1.00, 0), 0.29, 0.27, SIDES, TWIG)
	k.rod(Vector3(0, 1.00, 0), Vector3(0, 1.10, 0), 0.24, 0.04, SIDES, LEAF)
	for i in SIDES:
		var a := i * TAU / SIDES
		var out := Vector3(cos(a), 0, sin(a))
		k.rod(out * 0.29 + Vector3.UP * 0.13, out * 0.415 + Vector3.UP * 0.565, 0.020, 0.020, 4, TWIG, false)
		k.rod(out * 0.415 + Vector3.UP * 0.565, out * 0.265 + Vector3.UP * 0.97, 0.020, 0.020, 4, TWIG, false)
	return k.commit()


## Two flat squares: one that looks at us, and one that lies on the water. UV2.x says which.
static func _light() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	for part in 2:
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			verts.append(Vector3(c.x, 0, c.y))
			norms.append(Vector3.UP)
			uv.append(c)
			uv2.append(Vector2(part, 0))
		index.append_array([part * 4, part * 4 + 1, part * 4 + 2, part * 4, part * 4 + 2, part * 4 + 3])
	return GreatMeshes._mesh(verts, norms, uv, uv2, index)


## `t`: seconds into the ride. `gone`: seconds into the goodbye, below 0 before it.
func show_state(t: float, gone: float) -> void:
	visible = built and t > FROM and gone < 16.0
	for m in _mats:
		m.set_shader_parameter("now", t)
		m.set_shader_parameter("gone", gone)
