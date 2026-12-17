extends "res://tests/shots.gd"
## On the real graphics card: how fast each ready-made look runs, a picture of
## each, and whether the window settings do what they say.


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	await start()
	b = world.base
	Settings.put("idle_fps", 0)
	Settings.put("vsync", 0)
	Net.play_solo()
	world.lurker._calm = 999.0
	showcase()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for look: String in ["Light", "Normal", "Pretty", "None"]:
		if look == "None":
			Settings.put("pixels", 0)
		else:
			Settings.use_look(look)
		await view("look_" + look.to_lower(), Vector3(-9, 4.2, -62), Vector3(5, 2.6, -46), 0.12)
		var t0 := Time.get_ticks_usec()
		for i in 200:
			await get_tree().process_frame
		print("%s: %.0f fps, %s" % [look, 200.0e6 / (Time.get_ticks_usec() - t0), get_window().size])
	Settings.use_look("Normal")
	var names := {Window.MODE_WINDOWED: "window", Window.MODE_MAXIMIZED: "maximized", Window.MODE_FULLSCREEN: "full", Window.MODE_EXCLUSIVE_FULLSCREEN: "exclusive"}
	for mode: String in ["window", "full", "maximized", "window", "maximized"]:
		Settings.put("window", mode)
		await wait(0.8)
		check(names.get(get_window().mode, "?") == mode, "%s: %s, %s" % [mode, names.get(get_window().mode, "?"), get_window().size])
	for v in 4:
		Settings.put("vsync", v)
		await wait(0.2)
		check(DisplayServer.window_get_vsync_mode() == Settings.now.vsync, "v-sync %d became %d, offered: %s" % [v, Settings.now.vsync, Settings.options("vsync").map(func(o: Array) -> String: return o[0])])
	Settings.put("vsync", 0)
	Settings.put("fps_cap", 60)
	await wait(0.3)
	var from := Time.get_ticks_usec()
	for i in 90:
		await get_tree().process_frame
	var got := 90.0e6 / (Time.get_ticks_usec() - from)
	check(absf(got - 60.0) < 4.0, "limited to 60: %.1f" % got)
	check(Settings.options("window").size() == (3 if DisplayServer.get_name() == "Wayland" else 4), "only window modes that exist")
	print("display: %s, monitor row: %s, speakers: %d" % [DisplayServer.get_name(), Settings.options("screen"), Settings.options("speaker").size()])
	finish()
