extends Node3D
## The wind-up toys by themselves, turned round: for looking at while they're being made.
##   gpurun.sh godot ... res://tests/toy_look.tscn -- --out=/folder [--only=snail,mole]

var out := ""
var only := ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("bcd8d2")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("dfe6f5")
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	sun.light_color = Color("fff0d8")
	sun.shadow_enabled = true
	add_child(sun)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	(floor_.mesh as PlaneMesh).size = Vector2(12, 12)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("d9b98a")
	floor_.material_override = m
	add_child(floor_)
	var cam := Camera3D.new()
	add_child(cam)
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var time := 3.0
	var views := {
		"crab": [TidyData.CRAB, [0.7, 2.6], 0.0], "crab_reach": [TidyData.CRAB, [1.3], 0.0], "crab_sleep": [TidyData.CRAB, [0.6], 1.0],
		"snail": [TidyData.SNAIL, [-0.8, 1.6, 3.6], 0.0], "snail_sleep": [TidyData.SNAIL, [0.6], 1.0],
		"mole": [TidyData.MOLE, [0.5, 2.7], 0.0], "mole_sleep": [TidyData.MOLE, [0.4], 1.0], "icons": ["", [0.5], 0.0]}
	for name_: String in views:
		if only and not name_ in only.split(","):
			continue
		var kind: String = views[name_][0]
		var made: Array = []
		if kind.is_empty():
			for i in 3:
				var kit := MeshKit.new()
				ToyLooks.build(kit, TidyData.TOYS[i])
				var one := MeshInstance3D.new()
				one.mesh = kit.commit()
				one.material_override = Scenery.material()
				one.position.x = -1.2 + 1.2 * i
				add_child(one)
				made.append(one)
		else:
			var asleep: float = views[name_][2]
			var kit := MeshKit.new()
			kit.parts = true
			match kind:
				TidyData.CRAB: ToyLooks.crab(kit, "arm")
				TidyData.SNAIL: ToyLooks.snail(kit)
				TidyData.MOLE: ToyLooks.mole(kit)
			var one := MeshInstance3D.new()
			one.mesh = kit.commit()
			one.material_override = ToyLooks.material(kind)
			one.set_instance_shader_parameter("pace", 5.0 if asleep > 0.5 else 4.0)
			one.set_instance_shader_parameter("act", Vector4(0.9 if name_ == "crab_reach" else 0.0, 0.25 if name_ == "crab_reach" else 0.7, 1.0 if name_ == "crab_reach" else 0.0, 0.0))
			one.set_instance_shader_parameter("pose", Vector4(0.4, asleep, 0.0, ToyLooks.TUB_SOIL if kind == TidyData.MOLE else -1000.0))
			add_child(one)
			made.append(one)
			if kind == TidyData.MOLE:
				one.position.y = ToyLooks.TUB_SOIL - 0.16 * asleep
				var tub := MeshInstance3D.new()
				var t := MeshKit.new()
				ToyLooks.tub(t)
				tub.mesh = t.commit()
				tub.material_override = Scenery.material()
				add_child(tub)
				made.append(tub)
			print("NOTE  %s: %d corners" % [name_, one.mesh.surface_get_array_len(0)])
		for n: float in views[name_][1]:
			var far := 2.1 if not kind.is_empty() else 3.3
			cam.position = Vector3(sin(n) * far, 1.25, cos(n) * far)
			cam.look_at(Vector3(0, 0.42, 0.1))
			cam.fov = 38.0
			time += 1.3
			RenderingServer.global_shader_parameter_set("wave_time", time)
			for f in 4:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join("%s_%d.png" % [name_, int(n * 10)]))
		for one: Node in made:
			one.queue_free()
	print("RESULT ok")
	get_tree().quit()
