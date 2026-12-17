extends "res://tests/shots.gd"
## Short run on the real graphics card, with a whole base standing: frame times
## at the heaviest spots.


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var began := Time.get_ticks_msec()
	await start()
	b = world.base
	print("loading took %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Settings.put("idle_fps", 0)
	Settings.put("vsync", 0)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	print("%s, %s, window %s" % [RenderingServer.get_video_adapter_name(), DisplayServer.get_name(), get_window().size])
	Net.play_solo()
	world.lurker._calm = 999.0
	showcase()
	for spot: Array in [["base", Vector3(-9, 4.2, -62), Vector3(5, 2.6, -46), 0.12], ["pods", Vector3(-9.5, -3.2, -59.5), Vector3(0.5, -2.8, -51.0), 0.3], ["night", Vector3(-8, 3.2, -58), Vector3(6, 2.6, -44), 0.8], ["coral", Vector3(160, -9, -20), Vector3(200, -16, -25), 0.3], ["ferry", Vector3(-122, -47, -232), Vector3(-150, -52, -262), 0.3], ["pines", Vector3(-262, 4.5, -10), Vector3(-289, 12, -30), 0.4]]:
		Clock.now = Clock.DAY * spot[3]
		me().lamp = spot[1].y < -20.0
		me().set_physics_process(false)
		me().teleport(spot[1])
		face(spot[2])
		await wait(0.7)
		var gpu := 0.0
		var worst := 0
		var t0 := Time.get_ticks_usec()
		var last := t0
		for i in 250:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxi(worst, now - last)
			last = now
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		print("%s: %.0f fps, worst frame %.1f ms, gpu %.2f ms, %d draws" % [spot[0], 250.0e6 / (last - t0), worst / 1000.0, gpu / 250.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		await snap("gpu_" + spot[0])
	finish()
