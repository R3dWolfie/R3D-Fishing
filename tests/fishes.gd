extends Node3D
## Every fish from two sides, up close: tools/fishes.sh /folder


func _ready() -> void:
	var out := "/tmp"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("2b6f8a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bcd8e6")
	env.ambient_light_energy = 0.7
	env.glow_enabled = true
	env.glow_intensity = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 5.2
	cam.position = Vector3(0, 0, 10)
	add_child(cam)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/fish.gdshader")
	var first := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--from="):
			first = arg.trim_prefix("--from=").to_int()
	if first >= 100:
		# The big ones, from above and from the side.
		cam.size = 4.6
		for n in 3:
			for side in 2:
				var mi := MeshInstance3D.new()
				mi.mesh = Sealife.mesh_of(["manta", "turtle", "whale"][n])
				mi.material_override = mat
				mi.position = Vector3(-2.7 + n * 2.7, 1.1 if side else -1.2, 0)
				mi.basis = (Basis(Vector3.RIGHT, 0.9) * Basis(Vector3.UP, PI * 0.75) if side else Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.UP, PI * 0.62)).scaled(Vector3.ONE * (1.1 if n != 2 else 2.0))
				add_child(mi)
	if first == 7:
		env.background_color = Color("123a52")
	for i in range(first, mini(first + 8, FishDB.LIST.size())):
		var n := i - first
		var at := Vector3(-3.45 + (n % 4) * 2.3, 1.55 - (n / 4) * 2.6, 0)
		for side in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = FishMesh.get_mesh(i)
			mi.material_override = mat
			FishMesh.animate(mi, i)
			if i >= 7:
				mi.set_instance_shader_parameter("split", float(1 - side))
			mi.position = at + Vector3(0, 0.0 if side else -1.05, 0)
			mi.basis = Basis(Vector3.RIGHT, 0.25) * Basis(Vector3.UP, PI * 0.5 - 0.75 if side else PI * 0.5) * Basis().scaled(Vector3.ONE * 1.25)
			if side == 1:
				mi.basis = Basis(Vector3.RIGHT, 0.3) * Basis(Vector3.UP, PI * 0.5 + 0.8).scaled(Vector3.ONE * 1.25)
			add_child(mi)
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("fish_%d.png" % first))
	get_tree().quit()
