class_name GreatClouds
extends Node3D
## The clouds she climbs through, and the hole above the bay through which one sees all of it. Soft
## puffs that always look at us; they give way to her head, and close by they're only mist.

const HOLE := Vector3(0, 0, 90)      # over the bay it stays open

var coarse := false
var built := false
var _mat := ShaderMaterial.new()


func _ready() -> void:
	name = "Clouds"
	hide()


func build(way: GreatFlight) -> void:
	built = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var puffs: Array[Vector4] = []
	# Two banks across her way up, a little air between them.
	for bank: Array in [[21.2, 23.6, 26], [24.6, 27.2, 30]]:
		for i in int(bank[2]) / (2 if coarse else 1):
			var f := way.come(rng.randf_range(bank[0], bank[1]))
			var p := way.on_way(f)
			var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 190.0)
			puffs.append(Vector4(p.x + off.x, p.y + rng.randf_range(-34.0, 26.0), p.z + off.y, rng.randf_range(46.0, 100.0)))
	# And a wide field of them below the place where she rests, open towards the bay.
	var tries := 0
	while puffs.size() < (70 if coarse else 150) and tries < 900:
		tries += 1
		var at := Vector2(0, 330) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(170.0, 760.0)
		if at.distance_to(Vector2(HOLE.x, HOLE.z)) < 330.0:
			continue
		puffs.append(Vector4(at.x, rng.randf_range(226.0, 262.0), at.y, rng.randf_range(80.0, 170.0)))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	many.mesh = quad
	many.instance_count = puffs.size()
	for i in puffs.size():
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(puffs[i].x, puffs[i].y, puffs[i].z)))
		many.set_instance_custom_data(i, Color(rng.randf(), puffs[i].w / 200.0, rng.randf(), rng.randf()))
	_mat.shader = preload("res://shaders/great_cloud.gdshader")
	_mat.render_priority = 8
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-1200, 0, -700), Vector3(2400, 700, 2200))
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)


## How deep in a cloud somebody on her nose is, 0 to 1.
static func inside(t: float) -> float:
	return maxf(GreatTimes.between(t, 21.6, 22.2, 23.0, 23.7), GreatTimes.between(t, 24.9, 25.4, 26.6, 27.3))


func show_state(t: float, head: Vector3, lit: float) -> void:
	visible = built and t > 8.0 and t < 46.0
	if visible:
		_mat.set_shader_parameter("head", Vector4(head.x, head.y, head.z, lit))
		_mat.set_shader_parameter("much", GreatTimes.between(t, 8.0, 16.0, 38.0, 45.0))
