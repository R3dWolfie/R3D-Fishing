extends Bot
## Short real-GPU run: does it start, and how long do frames take?


func _ready() -> void:
	var out := "/tmp"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	await start()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 240
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	print("%s, %s, window %s, 3D scale %.3f" % [RenderingServer.get_video_adapter_name(), DisplayServer.get_name(), get_window().size, get_viewport().scaling_3d_scale])
	Net.play_solo()
	world.lurker._calm = 999.0
	for spot: Array in [["pier", Vector3(0, 1.4, -50), Vector3(0, 0, -90)], ["shallow", Vector3(1.5, -6, -64), Vector3(-6, -11, -78)], ["trench", Vector3(8, -48, -86), Vector3(26, -55, -102)]]:
		me().teleport(spot[1])
		me().lamp = spot[1].y < -20.0
		face(spot[2])
		await wait(1.0)
		var gpu := 0.0
		var began := Time.get_ticks_usec()
		for i in 200:
			await get_tree().process_frame
			me().oxygen = 40.0
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		print("%s: %.0f fps (capped at 240), gpu %.2f ms" % [spot[0], 200.0e6 / (Time.get_ticks_usec() - began), gpu / 200.0])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, spot[0]])
	# The creature from the side, to check the body holds together.
	var l := world.lurker
	l.mode = Lurker.Mode.PATROL
	for i in 240:
		var side := l.heading.cross(Vector3.UP).normalized()
		me().teleport(l.net_head - l.heading * 3.0 + side * 9.0 + Vector3(0, 1.5, 0))
		me().oxygen = 40.0
		face(l.net_head - l.heading * 4.0)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/creature.png" % out)
	finish()
