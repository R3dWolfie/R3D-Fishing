class_name FishingLauncher
extends Control

const PREFS := "user://launcher_settings.json"
const TRIAL := "user://launcher_updates/trial.json"
const COVE := preload("res://assets/cove.webp")
const BROWN := Color("8a6a5c")
const SAND := Color("ece0bd")
const EDGE := Color("c9b78c")
const QUIET := Color("26676e")

var library := LauncherLibrary.new()
var processes := LauncherProcesses.new()
var servers := LauncherServers.new()
var prefs := {"picked": "", "stay_open": false, "prune": true, "start_right_away": false,
	"programs_asked": false}
var preview := false
var page := "Play"
var making_server := false
var current := ""
var task := ""
var note := ""
var removing := ""
var closing := false

var body: VBoxContainer
var footer: Label
var list_scroll: ScrollContainer
var play_button: Button
var play_progress: ProgressBar
var frame: PanelContainer
var starting: Control
var starting_label: Label
var starting_wait: Button
var starting_progress: ProgressBar
var tabs: Dictionary = {}
var server_views: Dictionary = {}
var confirmation: Control
var _next_update := 0
var _trial := ""
var _confirm_at := 0
var _start_at := 0
var _play_version := ""
var _prefetch := false
var _close_after_prefetch := false


## Knobs, wheels and pedals rest off the middle, and the engine lets any stick move
## through buttons and text fields.
func _enter_tree() -> void:
	for action: StringName in InputMap.get_actions():
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventJoypadMotion or event is InputEventJoypadButton:
				InputMap.action_erase_event(action, event)


func _ready() -> void:
	LauncherProcesses.confirm_console()
	if not preview:
		var token := LauncherProcesses.start_in_console()
		if not token.is_empty() and await console_copy_started(token):
			get_tree().quit()
			return
	get_tree().auto_accept_quit = false
	get_window().min_size = Vector2i(900, 600)
	current = ProjectSettings.get_setting("application/config/version")
	var saved := LauncherCatalog.read_json(PREFS)
	if LauncherCatalog.valid_version(saved.get("picked")):
		prefs.picked = saved.picked
	for key: String in ["stay_open", "prune", "start_right_away", "programs_asked"]:
		if saved.get(key) is bool:
			prefs[key] = saved[key]
	add_child(library)
	add_child(processes)
	servers.processes = processes
	add_child(servers)
	library.changed.connect(refresh_controls)
	processes.playing_changed.connect(func() -> void:
		if page in ["Play", "Versions"]:
			draw_page())
	servers.changed.connect(sync_server_views)
	build_frame()
	draw_page()
	if not preview:
		boot.call_deferred()


func console_copy_started(token: String) -> bool:
	var waiting := LauncherUi.label("Starting", 34, LauncherUi.PAPER)
	waiting.theme = LauncherUi.theme()
	waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	waiting.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	waiting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(waiting)
	var until := Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < until:
		await get_tree().create_timer(0.2).timeout
		if LauncherCatalog.read_json(LauncherProcesses.CONSOLE_MARK).get("token") != token:
			return true
	waiting.queue_free()
	DirAccess.remove_absolute(LauncherProcesses.CONSOLE_MARK)
	push_error("Launcher copy with a console did not start. Staying in this one.")
	return false


func boot() -> void:
	var args := OS.get_cmdline_user_args()
	var requested := ""
	var has_request := false
	var address := ""
	for arg: String in args:
		if arg.begins_with("--play="):
			has_request = true
			requested = arg.trim_prefix("--play=")
		elif arg.begins_with("--join="):
			address = arg.trim_prefix("--join=")
	var offer: Dictionary = library.listing.get("launcher", {})
	var installed_here := LauncherLibrary.absolute(LauncherLibrary.LAUNCHERS.path_join(current).path_join(
		LauncherLibrary.program_name(LauncherLibrary.LAUNCHER)))
	if OS.get_executable_path().replace("\\", "/") == installed_here \
			and "--launcher-update-trial=" + current in OS.get_cmdline_user_args():
		_trial = current
		_confirm_at = Time.get_ticks_msec() + 8000
	if not has_request and not offer.is_empty() \
			and LauncherCatalog.newer(offer.version, current) \
			and offer.version != LauncherCatalog.read_json(TRIAL).get("version") \
			and not LauncherLibrary.record(LauncherLibrary.LAUNCHERS, offer.version).is_empty():
		if await restart_launcher(offer.version):
			return
	refresh_versions()
	if has_request:
		if not LauncherCatalog.valid_version(requested):
			show_note("That version is not available")
			return
		show_starting(false)
		play(requested, address)
	elif offer_programs():
		return
	elif prefs.start_right_away and not Input.is_key_pressed(KEY_SHIFT):
		show_starting(true)
		_start_at = Time.get_ticks_msec() + 2000


func refresh_versions() -> void:
	await library.refresh()
	prune()
	_next_update = Time.get_ticks_msec() + 2000
	draw_page()


func game_arguments() -> PackedStringArray:
	var args := PackedStringArray()
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--launcher" or arg == "--launcher-test" or arg.begins_with("--launcher=") \
				or arg.begins_with(LauncherProcesses.TOKEN) or arg.begins_with(LauncherProcesses.CONSOLE) \
				or arg.begins_with("--server=") \
				or arg.begins_with("--launcher-update-trial=") or arg.begins_with("--updates=") \
				or arg.begins_with("--updates-key=") or arg.begins_with("--play=") or arg.begins_with("--join="):
			continue
		args.append(arg)
	return args


func play_picked() -> void:
	play(str(prefs.picked), "", str(prefs.picked).is_empty())


func play(version: String, address := "", newest_request := false) -> bool:
	if not task.is_empty():
		return false
	task = "play"
	_play_version = version
	note = ""
	draw_page()
	if newest_request:
		version = library.newest()
		if version.is_empty():
			var installed := library.installed_versions()
			if not installed.is_empty():
				version = installed[0]
		if not library.installed(version):
			while library.loading:
				await get_tree().process_frame
			version = library.newest()
		_play_version = version
	if version.is_empty() or processes.playing_version(version):
		finish_task("The game is already running" if not version.is_empty() else "No game version is available")
		return false
	if not await ensure_installed(version):
		finish_task(library.error)
		return false
	var program := await library.checked_program(version)
	var args := game_arguments()
	if not address.is_empty():
		args.append("--join=" + address)
	if program.is_empty() or not await processes.play(program, version, args):
		finish_task(library.error if not library.error.is_empty() else "Could not start the game. " + processes.error)
		return false
	prune(version)
	_prefetch = true
	finish_task()
	if not prefs.stay_open:
		if servers.any_active():
			close_requested()
		else:
			_close_after_prefetch = true
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
	return true


func install(version: String) -> bool:
	if not task.is_empty() or version.is_empty():
		return false
	task = version
	note = ""
	var ok := await ensure_installed(version)
	if ok:
		prune(version)
	finish_task("" if ok else library.error)
	return ok


func ensure_installed(version: String) -> bool:
	while not library.installed(version) and (library.loading or not library.busy.is_empty()):
		await get_tree().process_frame
	if library.installed(version):
		return true
	return await library.install(version)


func start_server(server: Dictionary) -> bool:
	if not task.is_empty() or servers.active(server):
		return false
	var version: String = server.meta.version
	task = version
	note = ""
	if not await ensure_installed(version):
		finish_task(library.error)
		return false
	var program := await library.checked_program(version)
	if program.is_empty():
		finish_task(library.error)
		return false
	var ok := await servers.start(server, program)
	finish_task("" if ok else servers.error)
	return ok


func finish_task(message := "") -> void:
	task = ""
	_play_version = ""
	note = message
	keep_launcher_open()
	draw_page()


func remove_version(version: String) -> bool:
	if not task.is_empty() or processes.playing_version(version) or servers.runs(version):
		return false
	removing = ""
	var ok := library.remove(version)
	note = "" if ok else "Could not remove the version"
	draw_page()
	return ok


func prune(protect := "") -> void:
	if not prefs.prune:
		return
	var installed := library.installed_versions()
	for version: String in installed.slice(2):
		if version not in [protect, prefs.picked, task, _play_version] and not servers.uses(version) \
				and not processes.playing_version(version):
			library.remove(version)


func save_prefs() -> void:
	if not LauncherCatalog.write_json(PREFS, prefs):
		show_note("Could not save launcher settings")


func restart_launcher(version: String) -> bool:
	if not task.is_empty():
		return false
	task = "launcher"
	var program := await library.checked_program(version, true)
	if not program.is_empty() and LauncherCatalog.write_json(TRIAL, {"version": version}):
		var args := PackedStringArray()
		for arg: String in OS.get_cmdline_user_args():
			if not arg.begins_with(LauncherProcesses.CONSOLE):
				args.append(arg)
		args.append("--launcher-update-trial=" + version)
		if not (await processes.spawn(program, version, [], args)).is_empty():
			quit()
			return true
	finish_task("Could not start the launcher update. " + processes.error if not processes.error.is_empty() \
		else "Could not start the launcher update")
	return false


func check_update() -> void:
	var offer: Dictionary = library.listing.get("launcher", {})
	if offer.is_empty() or not LauncherLibrary.supported_release(offer) \
			or not LauncherCatalog.newer(offer.version, current) \
			or offer.version == LauncherCatalog.read_json(TRIAL).get("version") \
			or not LauncherLibrary.record(LauncherLibrary.LAUNCHERS, offer.version).is_empty():
		return
	var ok := await library.install(offer.version, true)
	if not ok and task.is_empty():
		show_note(library.error)


func confirm_trial() -> void:
	if not _trial.is_empty() and LauncherCatalog.read_json(TRIAL).get("version") == _trial:
		DirAccess.remove_absolute(TRIAL)
	_trial = ""


func close_requested() -> void:
	if closing:
		return
	if not servers.any_active():
		quit()
		return
	var active := servers.servers.filter(servers.active).size()
	var heading := "Server is running" if active == 1 else "Servers are running"
	var message := "Keep the server running when the launcher closes?" if active == 1 \
		else "Keep the servers running when the launcher closes?"
	ask(heading, message, "Keep it running", quit, "Stop it", stop_and_close)


func stop_and_close() -> void:
	closing = true
	var until := Time.get_ticks_msec() + 12000
	var sent := {}
	while servers.any_active() and Time.get_ticks_msec() < until:
		for server: Dictionary in servers.servers:
			if not server.run.is_empty() and server.phase != "Checking" and not sent.has(server.run.token):
				if not servers.stop(server):
					closing = false
					show_note(servers.error)
					return
				sent[server.run.token] = true
		await get_tree().process_frame
	closing = false
	if servers.any_active():
		show_note("A server is still running")
		return
	quit()


func quit() -> void:
	confirm_trial()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		close_requested()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if not _trial.is_empty() and now >= _confirm_at:
		confirm_trial()
	update_start_progress()
	if preview:
		return
	if _start_at > 0:
		if Input.is_key_pressed(KEY_SHIFT):
			keep_launcher_open()
		elif now >= _start_at:
			_start_at = 0
			starting_wait.hide()
			play_picked()
	if not task.is_empty() or library.loading or not library.busy.is_empty():
		return
	if _prefetch:
		_prefetch = false
		var newest := library.newest()
		if not newest.is_empty() and library.online and not library.installed(newest) and not library.has_install_folder(newest):
			prefetch(newest)
			return
	if _close_after_prefetch:
		if _next_update > 0:
			_next_update = 0
			check_update()
			if not library.busy.is_empty():
				return
		quit()
	elif _next_update > 0 and now >= _next_update and _start_at == 0:
		_next_update = 0
		check_update()


func prefetch(version: String) -> void:
	if await library.install(version):
		prune()


func picked() -> String:
	return str(prefs.picked) if not str(prefs.picked).is_empty() else library.newest()


func build_frame() -> void:
	theme = LauncherUi.theme()
	var backdrop := TextureRect.new()
	backdrop.texture = COVE
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	frame = PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -412
	frame.offset_right = 412
	frame.offset_top = -274
	frame.offset_bottom = 274
	frame.add_theme_stylebox_override("panel", LauncherUi.box(LauncherUi.PAPER, LauncherUi.INK, 22))
	add_child(frame)
	var stack := column(frame, 12)
	var heading := text_label("R3D Fishing Launcher", 38)
	stack.add_child(heading)
	var nav := LauncherUi.row(stack, 8)
	for title: String in ["Play", "Versions", "Servers", "Settings"]:
		var tab := action(nav, title, open_page.bind(title), BROWN)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs[title] = tab
	body = column(stack)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.clip_contents = true
	footer = text_label("", 18, QUIET)
	footer.custom_minimum_size.y = 24
	footer.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(footer)


func open_page(title: String) -> void:
	page = title
	making_server = false
	removing = ""
	note = ""
	draw_page(false)


func draw_page(keep_scroll := true) -> void:
	var offset := list_scroll.scroll_vertical if keep_scroll and is_instance_valid(list_scroll) else 0
	list_scroll = null
	play_button = null
	play_progress = null
	server_views.clear()
	LauncherUi.clear(body)
	for title: String in tabs:
		style_button(tabs[title], LauncherUi.SEA if title == page else BROWN)
	match page:
		"Play": draw_play()
		"Versions": draw_versions()
		"Servers":
			if making_server:
				draw_new_server()
			else:
				draw_servers()
		"Settings": draw_settings()
	if is_instance_valid(list_scroll) and offset > 0:
		list_scroll.set_deferred("scroll_vertical", offset)
	refresh_footer()


func refresh_controls() -> void:
	if not is_instance_valid(body):
		return
	if page == "Servers" and making_server:
		refresh_footer()
	else:
		draw_page()


func refresh_footer() -> void:
	if not note.is_empty():
		footer.text = note
	elif library.loading:
		footer.text = "Checking for versions"
	elif not library.catalog.problem.is_empty():
		footer.text = library.catalog.problem + ". Installed versions still work."
	elif not library.online:
		footer.text = "Offline. You can play installed versions." if not library.installed_versions().is_empty() else "Offline. Connect to install a version."
	elif library.busy == "launcher":
		footer.text = "Updating the launcher"
	else:
		footer.text = ""


func show_note(message: String) -> void:
	note = message
	footer.tooltip_text = message
	refresh_footer()


func draw_play() -> void:
	var version := picked()
	var row := LauncherUi.row(body, 12)
	play_button = action(row, "Play", play_picked)
	play_button.custom_minimum_size = Vector2(0, 83)
	play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_button.add_theme_font_size_override("font_size", 44)
	play_button.disabled = not can_play(version) and not (str(prefs.picked).is_empty() \
		and task.is_empty() and library.loading and not processes.playing_version(version))
	if task == "play":
		play_button.add_theme_stylebox_override("disabled", LauncherUi.box(QUIET, LauncherUi.INK))
		play_button.add_theme_color_override("font_disabled_color", LauncherUi.PAPER)
	play_progress = make_progress(play_button)
	if processes.playing_version(version):
		play_button.text = "Playing"
	update_start_progress()
	var picker_box := column(row, 3)
	picker_box.custom_minimum_size.x = 250
	picker_box.add_child(text_label("Version", 19))
	version_picker(picker_box, prefs.picked, true, func(chosen: String) -> void:
		prefs.picked = chosen
		save_prefs()
		draw_page())
	body.add_child(text_label("What's new", 27))
	var list := scroll_list(body)
	var rows := library.versions()
	for release: Dictionary in rows.slice(0, 3):
		var details := card(list, 6)
		var header := LauncherUi.row(details)
		var release_label := text_label(release.version, 23)
		release_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		release_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(release_label)
		header.add_child(text_label(release.date, 18, QUIET))
		if not str(release.notes).is_empty():
			details.add_child(wrap_label(release.notes, 20))
	if rows.is_empty():
		list.add_child(wrap_label("Release notes will appear here when the launcher can check for versions.", 20))


func can_play(version: String) -> bool:
	if version.is_empty() or not task.is_empty() or processes.playing_version(version):
		return false
	return library.installed(version) or (library.online and not library.has_install_folder(version)
		and not library.asset_for(library.entry(version)).is_empty())


func show_starting(can_wait: bool) -> void:
	frame.hide()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	starting = center
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 360
	panel.add_theme_stylebox_override("panel", LauncherUi.box(LauncherUi.PAPER, LauncherUi.INK, 22))
	center.add_child(panel)
	var content := column(panel, 12)
	starting_label = text_label("Starting", 34)
	starting_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(starting_label)
	starting_progress = make_progress(content)
	starting_wait = action(content, "Wait", keep_launcher_open, BROWN)
	starting_wait.visible = can_wait
	if can_wait:
		starting_wait.grab_focus()


func keep_launcher_open() -> void:
	_start_at = 0
	if is_instance_valid(starting):
		starting.hide()
		starting.queue_free()
		starting = null
		frame.show()


func make_progress(parent: Control) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y = 8
	bar.add_theme_stylebox_override("background", LauncherUi.box(LauncherUi.INK, Color.TRANSPARENT, 0))
	bar.add_theme_stylebox_override("fill", LauncherUi.box(LauncherUi.GOLD, Color.TRANSPARENT, 0))
	parent.add_child(bar)
	if parent is Button:
		bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		bar.offset_left = 12
		bar.offset_right = -12
		bar.offset_top = -17
		bar.offset_bottom = -9
	bar.hide()
	return bar


func update_start_progress() -> void:
	var active := task == "play"
	var downloading := active and library.total > 0 and library.busy == _play_version
	var words := "Installing" if downloading else ("Checking" if library.loading and active else "Starting")
	if is_instance_valid(play_progress):
		play_progress.visible = downloading
		if active:
			play_button.text = words
		play_progress.value = library.progress()
	if is_instance_valid(starting):
		starting_label.text = words
		starting_progress.visible = downloading
		starting_progress.value = library.progress()


func draw_versions() -> void:
	var list := scroll_list(body)
	var rows := library.versions()
	for release: Dictionary in rows:
		var version: String = release.version
		var details := card(list)
		var row := LauncherUi.row(details, 8)
		var words := column(row, 0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var number := text_label(version, 23)
		number.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.add_child(number)
		var installed := library.installed(version)
		var has_files := library.has_install_folder(version)
		var playing := processes.playing_version(version)
		var asset := library.asset_for(release)
		var size := "Not made for Macs" if asset.is_empty() else String.humanize_size(int(asset.size))
		var line := "%s  ·  %s" % [release.date, size]
		if playing or installed:
			line += "  ·  " + ("Playing" if playing else "Installed")
		elif has_files:
			line += "  ·  Files need reinstalling"
		words.add_child(text_label(line, 19, QUIET))
		var install_button := action(row, "Install", install.bind(version), BROWN)
		install_button.disabled = asset.is_empty() or has_files or not library.online or not task.is_empty()
		action(row, "Play", play.bind(version)).disabled = not can_play(version)
		var remove := action(row, "Really?" if removing == version else "Remove", func() -> void:
			if removing == version:
				remove_version(version)
			else:
				removing = version
				draw_page(), BROWN)
		remove.custom_minimum_size.x = 98
		remove.disabled = not has_files or playing or servers.runs(version) or not task.is_empty()
		if installed and servers.runs(version):
			remove.tooltip_text = "A running server uses this version"
		if int(release.net) != library.newest_net():
			details.add_child(wrap_label("Can only play with others on the same version", 18, QUIET))
	if rows.is_empty():
		list.add_child(text_label("No versions to show", 23))


func draw_servers() -> void:
	if not preview and not servers.servers.is_empty():
		servers.find_public_address()
	var top := LauncherUi.row(body)
	var heading := text_label("Your servers", 27)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	action(top, "New server", func() -> void:
		making_server = true
		draw_page(false)).disabled = library.newest().is_empty()
	var list := scroll_list(body)
	for server: Dictionary in servers.servers:
		var details := card(list)
		var row := LauncherUi.row(details, 8)
		var name := text_label(str(server.config.get("name", "Server")), 25)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(name)
		var state := text_label("", 19, QUIET)
		state.custom_minimum_size = Vector2(244, 24)
		state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		state.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(state)
		var start := action(row, "Start", server_button.bind(server))
		start.custom_minimum_size.x = 82
		var tools := LauncherUi.row(details, 8)
		var select := version_picker(tools, server.meta.version, false, func(version: String) -> void:
			if not servers.change_version(server, version):
				show_note(servers.error)
			draw_page())
		select.custom_minimum_size.x = 140
		var address_label := text_label("", 20)
		address_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tools.add_child(address_label)
		action(tools, "Copy", func() -> void:
			DisplayServer.clipboard_set(servers.address(server))
			show_note("Address copied"), BROWN)
		action(tools, "Open folder", open_folder.bind(server.folder), BROWN)
		var log_line := wrap_label("", 18, QUIET)
		details.add_child(log_line)
		server_views[server.folder] = {"button": start, "state": state, "picker": select,
			"address": address_label, "log": log_line}
		sync_server(server)
	if servers.servers.is_empty():
		list.add_child(text_label("No servers yet", 23))


func sync_server_views() -> void:
	for server: Dictionary in servers.servers:
		if server_views.has(server.folder):
			sync_server(server)


func sync_server(server: Dictionary) -> void:
	var view: Dictionary = server_views[server.folder]
	var active := servers.active(server)
	view.button.text = "Stop" if active else "Start"
	view.button.disabled = (server.run.is_empty() or server.stop_at != 0 or server.phase == "Checking") if active 		else not task.is_empty() or (not library.installed(server.meta.version) and not library.online)
	view.picker.disabled = active or not task.is_empty()
	view.address.text = servers.address(server)
	view.address.tooltip_text = "For friends outside your network, use your public address and open this port for TCP and UDP."
	var state: String = server.phase
	if not server.card.is_empty() and state == "Running":
		state = "%d/%d players  ·  Day %d" % [server.card.players, server.card.max, server.card.day]
	view.state.text = state
	view.log.text = server.log
	view.log.visible = not server.log.is_empty()


func server_button(server: Dictionary) -> void:
	if servers.active(server):
		if not servers.stop(server):
			show_note(servers.error)
	elif servers.downgrade(server):
		ask("Start with an older version?",
			"This world last ran on %s. Version %s may not be able to read it." % [server.meta.world_version, server.meta.version],
			"Cancel", func() -> void: pass, "Start", start_server.bind(server))
	else:
		start_server(server)


func draw_new_server() -> void:
	var top := LauncherUi.row(body)
	var heading := text_label("New server", 27)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	action(top, "Back", func() -> void:
		making_server = false
		note = ""
		draw_page(false), BROWN)
	var details := card(scroll_list(body))
	var first := LauncherUi.row(details)
	var name_group := form_group(first, "Name")
	var name := LauncherUi.field("", "My fishing server")
	name.max_length = 60
	name_group.add_child(name)
	var version_group := form_group(first, "Version")
	var select := version_picker(version_group, picked(), false, func(_version: String) -> void: pass)
	var second := LauncherUi.row(details)
	var port := LauncherUi.field(str(LauncherServers.DEFAULT_PORT))
	port.max_length = 5
	form_group(second, "Port").add_child(port)
	var players := LauncherUi.field("16")
	players.max_length = 3
	form_group(second, "Players").add_child(players)
	var password := LauncherUi.field("", "No password")
	password.secret = true
	password.max_length = 128
	var last := LauncherUi.row(details)
	form_group(last, "Password").add_child(password)
	var create := action(last, "Create server", func() -> void:
		var version := str(select.get_item_metadata(select.selected)) if select.selected >= 0 else ""
		var server := servers.make_server(name.text, version, int(port.text) if port.text.is_valid_int() else 0,
			int(players.text) if players.text.is_valid_int() else 0, password.text)
		if server.is_empty():
			show_note(servers.error)
		else:
			making_server = false
			note = ""
			draw_page(false))
	create.size_flags_vertical = Control.SIZE_SHRINK_END
	name.grab_focus.call_deferred()


func draw_settings() -> void:
	var settings := card(body)
	toggle(settings, "Start the game right away", "start_right_away")
	toggle(settings, "Stay open while playing", "stay_open")
	toggle(settings, "Remove old versions by itself", "prune")
	settings.add_child(wrap_label("Keeps the two newest installed versions, your pick and versions your servers use.", 19, QUIET))
	var files := card(body)
	var row := LauncherUi.row(files)
	action(row, "Open game folder", open_folder.bind("user://"))
	if LauncherPrograms.supported() or preview:
		if LauncherPrograms.added():
			action(row, "Remove from your programs", change_programs.bind(false), BROWN).disabled = LauncherPrograms.removing
		else:
			action(row, "Add to your programs", change_programs.bind(true), BROWN)
	var offer: Dictionary = library.listing.get("launcher", {})
	if not offer.is_empty() and LauncherCatalog.newer(offer.version, current) 			and offer.version != LauncherCatalog.read_json(TRIAL).get("version") 			and not LauncherLibrary.record(LauncherLibrary.LAUNCHERS, offer.version).is_empty():
		var ready := card(body)
		var update := LauncherUi.row(ready)
		var label := text_label("Launcher update ready", 23)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		update.add_child(label)
		action(update, "Restart launcher", restart_launcher.bind(offer.version))
	var version := text_label("Launcher " + current, 18, QUIET)
	body.add_child(version)


func offer_programs() -> bool:
	if OS.get_name() not in ["Linux", "macOS"] or not LauncherPrograms.supported() or prefs.programs_asked:
		return false
	prefs.programs_asked = true
	save_prefs()
	if LauncherPrograms.added():
		return false
	ask_programs()
	return true


func ask_programs() -> void:
	ask("Add to your programs", "Open R3D Fishing from your list of programs.",
		"No thanks", func() -> void: pass, "Add to your programs", change_programs.bind(true))


func change_programs(add: bool) -> void:
	var ok := LauncherPrograms.add() if add else LauncherPrograms.remove()
	note = ("Added to your programs" if add else "Removed from your programs") if ok \
		else ("Could not add to your programs" if add else "Could not remove from your programs")
	if not ok and not LauncherPrograms.error.is_empty():
		note += ". " + LauncherPrograms.error
	if ok and LauncherPrograms.removing:
		note = "The launcher copy will be removed when it closes"
	draw_page()


func toggle(parent: Control, title: String, key: String) -> void:
	var row := LauncherUi.row(parent, 8)
	var label := text_label(title, 23)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var button := action(row, "On" if prefs[key] else "Off", func() -> void:
		prefs[key] = not prefs[key]
		save_prefs()
		if key == "prune" and prefs.prune and task.is_empty():
			prune()
		draw_page(), LauncherUi.SEA if prefs[key] else BROWN)
	button.custom_minimum_size.x = 98


func open_folder(path: String) -> void:
	if OS.shell_open(LauncherLibrary.absolute(path)) != OK:
		show_note("Could not open the folder")


func ask(title: String, message: String, left: String, left_action: Callable,
		right: String, right_action: Callable) -> void:
	if is_instance_valid(confirmation):
		return
	var shade := ColorRect.new()
	shade.color = Color(LauncherUi.INK, 0.66)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	confirmation = shade
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 520
	panel.add_theme_stylebox_override("panel", LauncherUi.box(LauncherUi.PAPER, LauncherUi.INK, 22))
	center.add_child(panel)
	var content := column(panel, 12)
	content.add_child(text_label(title, 29))
	content.add_child(wrap_label(message, 21))
	var buttons := LauncherUi.row(content)
	var first := action(buttons, left, close_question.bind(left_action), BROWN)
	first.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action(buttons, right, close_question.bind(right_action)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	first.grab_focus()


func _input(event: InputEvent) -> void:
	if _start_at > 0 and event is InputEventWithModifiers \
			and (event.shift_pressed or (event is InputEventKey and event.keycode == KEY_SHIFT)):
		keep_launcher_open()
		get_viewport().set_input_as_handled()
		return
	if not is_instance_valid(confirmation):
		return
	if event.is_action_pressed("ui_cancel"):
		confirmation.queue_free()
		confirmation = null
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev"):
		var buttons := confirmation.find_children("*", "Button", true, false)
		if buttons.size() == 2:
			var next: Button = buttons[1] if buttons[0].has_focus() else buttons[0]
			next.grab_focus()
		get_viewport().set_input_as_handled()


func close_question(callback: Callable) -> void:
	confirmation.queue_free()
	confirmation = null
	callback.call()


func version_picker(parent: Control, value: String, newest_option: bool, choose: Callable) -> OptionButton:
	var picker := OptionButton.new()
	picker.clip_text = true
	picker.fit_to_longest_item = false
	picker.custom_minimum_size.y = 46
	picker.add_theme_font_size_override("font_size", 25)
	style_button(picker, BROWN)
	var popup := picker.get_popup()
	popup.max_size.y = 270
	popup.add_theme_stylebox_override("panel", LauncherUi.box(LauncherUi.PAPER, LauncherUi.INK, 8))
	popup.add_theme_stylebox_override("hover", LauncherUi.box(EDGE, Color.TRANSPARENT, 4))
	popup.add_theme_font_size_override("font_size", 24)
	popup.add_theme_color_override("font_color", LauncherUi.INK)
	popup.add_theme_color_override("font_hover_color", LauncherUi.INK)
	if newest_option:
		picker.add_item("Newest")
		picker.set_item_metadata(0, "")
	for row: Dictionary in library.versions():
		if not LauncherLibrary.supported_release(row):
			continue
		var index := picker.item_count
		picker.add_item(str(row.version))
		picker.set_item_metadata(index, row.version)
	var found := false
	for index in picker.item_count:
		if picker.get_item_metadata(index) == value:
			picker.select(index)
			found = true
			break
	if not found and not value.is_empty():
		picker.add_item(value)
		picker.set_item_metadata(picker.item_count - 1, value)
		if LauncherLibrary.supported_release(library.entry(value)):
			picker.select(picker.item_count - 1)
		else:
			picker.set_item_text(picker.item_count - 1, "%s (Not made for Macs)" % value)
			picker.set_item_disabled(picker.item_count - 1, true)
	picker.item_selected.connect(func(index: int) -> void: choose.call(str(picker.get_item_metadata(index))))
	parent.add_child(picker)
	return picker


func action(parent: Control, title: String, callback: Callable, color := LauncherUi.SEA) -> Button:
	var button := LauncherUi.button(title, color)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func style_button(button: Button, color: Color) -> void:
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, LauncherUi.PAPER)
	button.add_theme_color_override("font_disabled_color", Color(LauncherUi.PAPER, 0.6))
	button.add_theme_stylebox_override("normal", LauncherUi.box(color, LauncherUi.INK))
	button.add_theme_stylebox_override("hover", LauncherUi.box(color.lightened(0.15), LauncherUi.INK))
	button.add_theme_stylebox_override("pressed", LauncherUi.box(color.darkened(0.15), LauncherUi.INK))
	button.add_theme_stylebox_override("disabled", LauncherUi.box(Color("7b8794"), LauncherUi.INK))
	button.add_theme_stylebox_override("focus", LauncherUi.box(Color.TRANSPARENT, LauncherUi.GOLD))


func text_label(value: String, size: int, color := LauncherUi.INK) -> Label:
	return LauncherUi.label(value, size, color)


func wrap_label(value: String, size: int, color := LauncherUi.INK) -> Label:
	var label := text_label(value, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func column(parent: Control, gap := 8) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", gap)
	parent.add_child(col)
	return col


func form_group(parent: Control, title: String) -> VBoxContainer:
	var group := column(parent, 3)
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_child(text_label(title, 19))
	return group


func card(parent: Control, padding := 10) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", LauncherUi.box(SAND, EDGE, padding))
	parent.add_child(panel)
	return column(panel, 5)


func scroll_list(parent: Control) -> VBoxContainer:
	list_scroll = ScrollContainer.new()
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(list_scroll)
	var list := column(list_scroll)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return list
