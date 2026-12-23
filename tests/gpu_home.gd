extends "res://tests/nights_stage.gd"
## Frame times on the real graphics card: the six night places at their best moment, the
## Coconut furnished and seen from inside and out, and a cosy room full of small lights.
## tools/gpu.sh /folder gpu_home


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	await start()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Settings.put("idle_fps", 0)
	Settings.put("vsync", 0)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	print("%s, window %s, pixels %d" % [RenderingServer.get_video_adapter_name(), get_window().size, Settings.now.pixels])
	Net.play_solo()
	for rule: Array in [["scary", false], ["hunger", 0.0], ["thirst", 0.0], ["free_building", true], ["free_ideas", true], ["rain", 0.0]]:
		Net.set_rule(rule[0], rule[1])
	world.lurker.set_physics_process(false)
	world.clock.set_process(false)
	b = world.base
	world.add_child(shot)
	shot.far = 1600.0
	shot.add_child(lamp)
	lamp.light_energy = 0.0
	shot.make_current()
	me().hide()
	# What the sea bed costs by itself, to compare with.
	Clock.now = Clock.DAY * 4.8
	await _look(Vector3(-20, -4, -60), Vector3(-10, -6, -75), 66.0)
	await measure("open sea, night")
	for i in 6:
		await _night(i, 0.0)
		await measure("night place %d" % (i + 1))
	var coco: Node = load("res://tests/coconut_stage.gd").new()
	coco.world = world
	coco.main = main
	coco.yard = world.shipyard
	coco.ship = world.shipyard._new_ship(90, Vector3(16, -9, -84), 0.5, Ship.COCONUT)
	coco.ship.look_finished()
	coco.ship.crew[5] = 77
	coco.furnish()
	Clock.now = Clock.DAY * 4.8
	await wait(1.0)
	var in_it: Transform3D = coco.ship.drawn()
	await _look(in_it * Vector3(0.4, 1.0, 2.2), in_it * Vector3(0, 0.2, -3.5), 74.0)
	await measure("in the Coconut, night")
	await _look(in_it * Vector3(-7.4, 2.4, -7.6), in_it * Vector3(0, 0.1, 0), 60.0)
	await measure("the Coconut from outside")
	var gifts: Node = load("res://tests/gifts_stage.gd").new()
	Clock.now = Clock.DAY * 4.82
	b.load_state(gifts._furnished())
	await _look(Vector3(14.1, 3.15, -48.2), Vector3(13.35, 2.15, -53.6), 58.0)
	await measure("cosy room, evening")
	coco.free()
	gifts.free()
	finish()


func measure(title: String) -> void:
	await wait(0.8)
	var gpu := 0.0
	var worst := 0
	var t0 := Time.get_ticks_usec()
	var last := t0
	for i in 200:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		last = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	print("SPEED  %-26s %4.0f fps, worst frame %5.1f ms, card %.2f ms, %d draws" % [title, 200.0e6 / (last - t0), worst / 1000.0, gpu / 200.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(title.replace(" ", "_").replace(",", "") + ".jpg"), 0.9)
