extends Node

var _failed := false


func _ready() -> void:
	if Updates.relaunching:
		return
	var build := _arg("--build-packs=")
	var boot := _arg("--boot=")
	if not build.is_empty():
		_build_packs(build)
	elif not boot.is_empty():
		await _boot(boot)
	else:
		await _check_download(_arg("--case="))
	get_tree().quit(1 if _failed else 0)


func _check_download(test: String) -> void:
	if test == "off":
		Updates.look()
		_check(not Updates.allowed() and Updates.state == Updates.State.OFF, "updates were enabled")
		return
	_check(Updates.allowed() and Updates.state == Updates.State.IDLE, "updater started without being asked")
	if test == "manual":
		_check(Updates.newer("0.10.0", "0.9.9"), "numeric minor")
		_check(not Updates.newer("0.9.9", "0.10.0"), "older minor")
		_check(Updates.newer("1.0.0", "0.999.999"), "numeric major")
		_check(Updates.newer("1.2.4", "1.2.3"), "numeric patch")
		_check(Updates.newer("1.999999999999999999999.0", "1.8.0"), "large version part")
		_check(not Updates.newer("01.2.03", "1.2.3"), "equal numbers")
		for invalid: String in ["", "1.2", "1.2.3.4", "1..3", "1.2.3-rc1", "v1.2.3", "1.-2.3", "1.2.+3", "1.2. 3"]:
			_check(not Updates.newer(invalid, "0.0.0"), "accepted version " + invalid)
			_check(not Updates.newer("9.9.9", invalid), "compared against version " + invalid)
	var states: Array[int] = []
	Updates.changed.connect(func() -> void: states.append(Updates.state))
	Updates.look(test != "manual")
	await _wait_for_result()
	if test == "manual":
		_check(Updates.state == Updates.State.FOUND, "manual check did not stop at FOUND")
		_check(Updates.part == 0.0 and not FileAccess.file_exists("user://updates/ready.json"), "manual check downloaded the pack")
		Updates.download()
		await _wait_for_result()
	var wanted := Updates.State.FAILED
	match test:
		"manual", "automatic", "prepare":
			wanted = Updates.State.READY
		"same", "older", "bad":
			wanted = Updates.State.NEWEST
		"engine":
			wanted = Updates.State.NEEDS_FULL
	_check(Updates.state == wanted, "expected %s, got %s (%s)" % [
		Updates.State.keys()[wanted], Updates.State.keys()[Updates.state], Updates.error])
	_check(Updates.State.LOOKING in states, "missing LOOKING change")
	if wanted == Updates.State.READY:
		_check(Updates.State.FOUND in states and Updates.State.DOWNLOADING in states, "missing download changes")
		_check(Updates.newest == "0.10.0" or Updates.newest == "0.11.0", "wrong update version")
		_check(Updates.notes == "Test notes" and Updates.part == 1.0, "update notes or progress missing")
		var ready := FileAccess.open("user://updates/ready.json", FileAccess.READ)
		_check(ready != null, "missing ready.json")
		if ready != null:
			var data: Dictionary = JSON.parse_string(ready.get_as_text())
			var pack := _pack(Updates.newest)
			_check(data.version == Updates.newest and FileAccess.get_sha256(pack) == data.pck.sha256, "kept pack differs from the signed list")
	elif wanted == Updates.State.NEEDS_FULL:
		_check(Updates.newest == "0.10.0" and Updates.notes == "Test notes", "missing full release information")
	elif wanted == Updates.State.FAILED:
		_check(not Updates.error.is_empty(), "missing failure message")
		if test == "signature":
			_check(Updates.error.contains("signature"), "read the manifest before checking its signature")
		if test == "hash":
			_check(Updates.error.contains("did not pass"), "did not reach the hash check")
	_check(not Updates.State.DOWNLOADING in states or wanted == Updates.State.READY or test in ["hash", "size", "half"],
		"downloaded a pack for " + test)
	var folder := "user://updates"
	if DirAccess.dir_exists_absolute(folder):
		for name in DirAccess.get_files_at(folder):
			_check(not name.ends_with(".part"), "left a partial download")
	if wanted != Updates.State.READY:
		_check(not FileAccess.file_exists("user://updates/ready.json"), "prepared an unusable pack")


func _wait_for_result() -> void:
	var deadline := Time.get_ticks_msec() + 15_000
	while Updates.state in [Updates.State.LOOKING, Updates.State.DOWNLOADING] and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_check(Time.get_ticks_msec() < deadline, "update timed out")


func _boot(mode: String) -> void:
	var version: String = ProjectSettings.get_setting("application/config/version")
	if version == "0.2.0":
		if mode == "restart":
			Updates.look()
			await _wait_for_result()
			_check(Updates.state == Updates.State.READY, "no update to restart into")
			if not _failed:
				Updates.restart()
				_check(Updates.relaunching, "restart did not launch")
			return
		_record("old %s" % Updates.State.keys()[Updates.state])
		return
	_check(Engine.max_fps == 73 and TranslationServer.get_locale() == "fr", "lost engine arguments")
	_check(DisplayServer.get_name() == "headless", "lost headless mode")
	_check("--keep=fish with spaces" in OS.get_cmdline_user_args(), "lost user arguments")
	_check(not Updates.relaunching and Updates.state == Updates.State.IDLE, "relaunched the running pack")
	_check(FileAccess.file_exists(_pack(version)), "deleted the running pack")
	_check(FileAccess.file_exists("user://updates/trying.json"), "missing trial marker on startup")
	_record("new %s pid %d %s" % [version, OS.get_process_id(), "failed" if _failed else "arguments kept"])
	if _failed:
		return
	if mode == "crash":
		OS.kill(OS.get_process_id())
	elif mode == "linger":
		await get_tree().create_timer(8.2).timeout
		_check(not FileAccess.file_exists("user://updates/trying.json"), "trial marker survived eight seconds")
		_record("trial cleared while running" if not _failed else "trial did not clear")
	elif mode == "advance":
		await _check_download("prepare")
		_record("prepared the next version" if not _failed else "next update failed")


static func _pack(version: String) -> String:
	return "user://updates/%s/%s.pck" % [version, OS.get_executable_path().get_file().get_basename()]


func _record(line: String) -> void:
	var path := _arg("--boot-log=")
	var mode := FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE
	var f := FileAccess.open(path, mode)
	_check(f != null, "could not write the boot test log")
	if f != null:
		f.seek_end()
		f.store_line(line)
		f.close()


func _build_packs(folder: String) -> void:
	for version: String in ["0.2.0", "0.10.0", "0.11.0"]:
		var config := folder.path_join("project.godot")
		var f := FileAccess.open(config, FileAccess.WRITE)
		_check(f != null, "could not write the pack project file")
		if f == null:
			return
		f.store_string("""config_version=5
[application]
config/name="Updater test"
config/version="%s"
config/use_custom_user_dir=true
config/custom_user_dir_name="%s/data"
run/main_scene="res://tests/updater.tscn"
[autoload]
Updates="*res://src/updater.gd"
[rendering]
renderer/rendering_method="gl_compatibility"
""" % [version, folder.get_file()])
		f.close()
		var pack := PCKPacker.new()
		_check(pack.pck_start(folder.path_join(version + ".pck")) == OK, "could not start a test pack")
		_check(pack.add_file("res://project.godot", config) == OK, "could not pack the project file")
		for path: String in ["res://src/updater.gd", "res://tests/updater.gd", "res://tests/updater.tscn"]:
			_check(pack.add_file(path, ProjectSettings.globalize_path(path)) == OK, "could not pack " + path)
		_check(pack.flush() == OK, "could not finish a test pack")


static func _arg(prefix: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.trim_prefix(prefix)
	return ""


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		printerr("FAIL: ", message)
