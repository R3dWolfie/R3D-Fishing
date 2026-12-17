class_name RayCompany
extends RefCounted
## Remoras keep their places with the giant. The little fish swim in the shader.

static var _sand: Mesh
static var _sand_skin: ShaderMaterial


static func make(seed: int) -> Node3D:
	var host := Node3D.new()
	var kit := MeshKit.new()
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := Vector3(side * (0.086 + 0.013 * i), -0.066 - i * 0.006, -0.053 + i * 0.076)
		var tint := Color("7d8c96").lightened(i * 0.058)
		kit.blob(at, Vector3(0.016, 0.012, 0.072), tint, 5, 8, 0.0, null, Color("c4c4ad"))
		kit.blob(at + Vector3(0, 0.010, -0.025), Vector3(0.014, 0.007, 0.022), Color("554e57"), 3, 8)
		for wing: float in [-1.0, 1.0]:
			kit.fin(at, at + Vector3(wing * 0.03, -0.009, 0.027), at + Vector3(0, 0, 0.04), tint)
		kit.fin(at + Vector3(0, 0, 0.050), at + Vector3(0, 0.018, 0.086),
			at + Vector3(0, -0.015, 0.084), tint.darkened(0.25))
	var remoras := MeshInstance3D.new()
	remoras.mesh = kit.commit()
	remoras.material_override = Sealife.skin()
	remoras.set_instance_shader_parameter("swim_amount", 0.0)
	Settings.draw_until(remoras, 78.0)
	host.add_child(remoras)

	var minnows := MeshKit.new()
	minnows.blob(Vector3.ZERO, Vector3(0.10, 0.14, 0.32), Color.WHITE, 3, 7)
	minnows.fin(Vector3(0, 0, 0.21), Vector3(0, 0.17, 0.47), Vector3(0, -0.17, 0.43), Color.WHITE)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = minnows.commit()
	mm.instance_count = 31
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in mm.instance_count:
		var size := rng.randf_range(0.020, 0.042)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3(0, -0.09, 0.13)))
		mm.set_instance_color(i, Color("eecb83").lerp(Color("c4eeea"), rng.randf()))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf_range(2.4, 5.4), rng.randf_range(-1.8, 0.9), rng.randf_range(0.43, 0.86)))
	var school := MultiMeshInstance3D.new()
	school.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/swarm.gdshader")
	school.material_override = mat
	school.custom_aabb = AABB(Vector3(-0.72, -0.58, -0.68), Vector3(1.44, 1.16, 1.36))
	school.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(school, 105.0)
	host.add_child(school)
	return host


static func sand_puff(parent: Node3D, at: Vector3, size: float, seed: int) -> void:
	if _sand == null:
		var kit := MeshKit.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 9034
		for i in 22:
			var a := i * 2.39996
			var point := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.07, 0.54)
			var r := rng.randf_range(0.009, 0.041)
			kit.blob(point, Vector3(r, r * 0.7, r), Color(rng.randf(), rng.randf(), rng.randf()), 2, 5)
		_sand = kit.commit()
		_sand_skin = ShaderMaterial.new()
		_sand_skin.shader = preload("res://shaders/ray_sand.gdshader")
	var puff := MeshInstance3D.new()
	puff.mesh = _sand
	puff.material_override = _sand_skin
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.scale = Vector3.ONE * (0.62 + size * 0.7)
	puff.position = at
	puff.rotation.y = seed * 2.39996
	puff.custom_aabb = AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5, 2, 5))
	puff.set_instance_shader_parameter("birth", Ocean.clock)
	parent.add_child(puff)
	parent.get_tree().create_timer(2.2, false).timeout.connect(puff.queue_free)
