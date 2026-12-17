extends SceneTree


func _initialize() -> void:
	take_pictures.call_deferred()


func take_pictures() -> void:
	var out := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var launcher: FishingLauncher = load("res://main.tscn").instantiate()
	launcher.preview = true
	root.add_child(launcher)
	var rows: Array[Dictionary] = []
	for i in 3:
		var asset := {"name": "sample.pck", "size": 5112500 + 210000 * i, "sha256": "0".repeat(64)}
		rows.append({
			"version": "0.2.%d" % (2 - i), "date": "2026-12-%d" % (20 - 3 * i),
			"engine": launcher.library.engine, "net": 4 if i < 2 else 3,
			"notes": [
				"Server lists now show who's fishing and how many days the world has been open.",
				"Added aquariums, flower planters and new colours for your boat.",
				"Fixed a spot near the pier where a fishing line could get stuck.",
			][i], "pck": asset, "linux": asset, "windows": asset,
		})
	launcher.library.listing = {"versions": rows}
	launcher.library.online = true
	launcher.servers.servers = [
		{"folder": "user://servers/cove", "meta": {"version": "0.2.2"}, "run": {"version": "0.2.2"},
			"config": {"name": "Akira's Cove", "port": 9894}, "phase": "Running",
			"card": {"players": 7, "max": 40, "day": 63}, "log": "", "stop_at": 0},
		{"folder": "user://servers/bay", "meta": {"version": "0.2.1"}, "run": {},
			"config": {"name": "Red's Bay", "port": 9896}, "phase": "Stopped",
			"card": {}, "log": "", "stop_at": 0},
	]
	launcher.servers.set_process(false)
	for page: String in ["Play", "Versions", "Servers", "Settings"]:
		launcher.open_page(page)
		if not await snap(out, page.to_lower()):
			return
	launcher.open_page("Play")
	launcher.task = "play"
	launcher._play_version = "0.2.2"
	launcher.library.busy = "0.2.2"
	launcher.library.total = 100
	launcher.draw_page()
	if not await snap(out, "installing"):
		return
	launcher.task = ""
	launcher.library.busy = ""
	launcher.library.total = 0
	launcher.draw_page()
	launcher.show_starting(true)
	if not await snap(out, "starting"):
		return
	launcher.keep_launcher_open()
	launcher.ask_programs()
	if not await snap(out, "add_to_programs"):
		return
	launcher.close_question(func() -> void: pass)
	launcher.open_page("Servers")
	launcher.making_server = true
	launcher.draw_page()
	if not await snap(out, "new_server"):
		return
	launcher.open_page("Servers")
	launcher.close_requested()
	if not await snap(out, "close_servers"):
		return
	launcher.queue_free()
	await process_frame
	quit()


func snap(out: String, file: String) -> bool:
	await process_frame
	await RenderingServer.frame_post_draw
	var launcher: FishingLauncher = root.get_node("Launcher")
	var frame := launcher.body.get_parent().get_parent() as Control
	if frame.get_global_rect() != Rect2(38, 26, 824, 548):
		printerr("Frame overflows on ", file, ": ", frame.get_global_rect())
		quit(1)
		return false
	for button: Button in launcher.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and not Rect2(Vector2.ZERO, Vector2(900, 600)).encloses(button.get_global_rect()):
			printerr("Button overflows on ", file, ": ", button.text)
			quit(1)
			return false
	if root.get_texture().get_image().save_png(out.path_join(file + ".png")) != OK:
		printerr("Could not write ", file)
		quit(1)
		return false
	print("took ", file)
	return true
