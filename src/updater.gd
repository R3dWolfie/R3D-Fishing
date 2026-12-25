extends Node

signal changed

enum State { OFF, IDLE, LOOKING, NEWEST, FOUND, DOWNLOADING, READY, NEEDS_FULL, FAILED }

## Where the game comes from, and where people get the launcher.
const FILES := "https://fishing.r3dwolfie.com/latest/download/"
const PAGE := "https://github.com/R3dWolfie/R3D-Fishing/releases/latest"
const KEY := "res://assets/update_key.pub"
const FOLDER := "user://updates"
const READY_FILE := FOLDER + "/ready.json"
const TRYING_FILE := FOLDER + "/trying.json"
const BAD_FILE := FOLDER + "/bad.json"
const MAX_LIST := 64 * 1024
const MAX_PACK := 500_000_000
const RELEASE_FILE := "release.json"
const GOOD_FILE := "good.json"
const TRIAL_ENV := "R3D_FISHING_UPDATE_TRIAL"

var state: State = State.OFF
var newest := ""
var notes := ""
var part := 0.0
var error := ""
var relaunching := false

var _base := FILES
var _key_path := KEY
var _testing := false
var _version := ""
var _engine := ""
var _exe := ""
var _exe_name := ""
var _exe_size := 0
var _pack_name := ""
var _active_dir := ""
var _trial := ""
var _bad := {}
var _offer := {}
var _http: HTTPRequest
var _install_thread: Thread
var _partial := ""
var _stage := ""
var _download_size := 0


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_read_test_args()
	if not allowed():
		return
	state = State.IDLE
	_version = ProjectSettings.get_setting("application/config/version", "")
	var version := Engine.get_version_info()
	_engine = "%d.%d" % [version.major, version.minor]
	if version.patch != 0:
		_engine += ".%d" % version.patch
	_engine += "." + version.status
	_exe = OS.get_executable_path().replace("\\", "/").simplify_path()
	_exe_name = _exe.get_file()
	_pack_name = _exe_name.get_basename() + ".pck"
	_active_dir = _exe.get_base_dir()
	var program := FileAccess.open(_exe, FileAccess.READ)
	if program != null:
		_exe_size = program.get_length()
	_bad = _read_json(BAD_FILE)
	if not _check_trial():
		return
	var ready := _read_json(READY_FILE)
	var good := _confirmed_versions()
	_clean_old_files(ready, good)
	if _trial.is_empty():
		_start_best(ready, good)


func allowed() -> bool:
	if OS.get_name() == "macOS":
		return false
	for arg in OS.get_cmdline_user_args():
		if arg == "--launcher" or arg.begins_with("--launcher=") or arg.begins_with("--server="):
			return false
	if OS.has_feature("steam") or OS.has_environment("SteamAppId") or OS.has_environment("SteamGameId"):
		return false
	return _testing or (OS.has_feature("template") and DisplayServer.get_name() != "headless")


func look(automatic := true) -> void:
	if state in [State.OFF, State.LOOKING, State.DOWNLOADING, State.READY] or relaunching:
		return
	newest = ""
	notes = ""
	error = ""
	part = 0.0
	_offer.clear()
	_show(State.LOOKING)
	var list := await _fetch("latest.json", MAX_LIST)
	if list.is_empty():
		_fail("Could not get the update list")
		return
	var signature := await _fetch("latest.json.sig", 1024)
	if signature.is_empty() or not _signed(list[3], signature[3]):
		_fail("Could not check the update signature")
		return
	var data: Variant = _parse_json(list[3].get_string_from_utf8())
	if not _valid_release(data):
		_fail("The update list has an invalid entry")
		return
	if not newer(data.version, _version) or _bad.has(data.version):
		_show(State.NEWEST)
		return
	newest = data.version
	notes = data.notes
	if data.engine != _engine:
		_show(State.NEEDS_FULL)
		return
	_offer = data
	_show(State.FOUND)
	if automatic:
		download()


func download() -> void:
	if state != State.FOUND:
		return
	_show(State.DOWNLOADING)
	if DirAccess.make_dir_recursive_absolute(FOLDER) != OK:
		_fail("Could not make an update folder")
		return
	_partial = FOLDER.path_join("download-%d.part" % OS.get_process_id())
	_download_size = int(_offer.pck.size)
	var answer := await _fetch(_offer.pck.name, _download_size, _partial)
	if answer.is_empty() or not _right_size(_partial, _download_size):
		_fail("The update download was incomplete or the wrong size")
		return
	_stage = FOLDER.path_join(".install-%d" % OS.get_process_id())
	_install_thread = Thread.new()
	if _install_thread.start(_prepare_install.bind(_partial, _stage, _offer, _exe, _pack_name, _exe_size)) != OK:
		_install_thread = null
		_fail("Could not prepare the downloaded update")
		return
	while _install_thread.is_alive():
		await get_tree().process_frame
	var why: String = _install_thread.wait_to_finish()
	_install_thread = null
	if not why.is_empty():
		_fail(why)
		return
	var folder := _version_dir(newest)
	var installed_here := DirAccess.rename_absolute(_stage, folder) == OK
	if not installed_here:
		# A previous download may have finished staging the same release.
		if not _valid_install(_offer):
			_fail("Could not keep the downloaded update")
			return
		_remove_install(_stage)
	_stage = ""
	_partial = ""
	if not _write_json(READY_FILE, _offer):
		if installed_here:
			_remove_install(folder)
		_fail("Could not save the update for the next start")
		return
	part = 1.0
	_show(State.READY)


func restart() -> void:
	if state != State.READY or relaunching:
		return
	if not _valid_install(_offer):
		_reject_install(newest)
		return
	_launch(newest)


func open_page() -> void:
	if allowed():
		OS.shell_open(PAGE)


static func newer(a: String, b: String) -> bool:
	var left := _version_parts(a)
	var right := _version_parts(b)
	if left.is_empty() or right.is_empty():
		return false
	for i in 3:
		if left[i].length() != right[i].length():
			return left[i].length() > right[i].length()
		if left[i] != right[i]:
			return left[i] > right[i]
	return false


static func _version_parts(version: String) -> PackedStringArray:
	var bits := version.split(".")
	if bits.size() != 3:
		return []
	for i in 3:
		if bits[i].is_empty() or not bits[i].lstrip("0123456789").is_empty():
			return []
		bits[i] = bits[i].lstrip("0")
		if bits[i].is_empty():
			bits[i] = "0"
	return bits


func _read_test_args() -> void:
	var local := RegEx.create_from_string("\\Ahttp://127\\.0\\.0\\.1:([0-9]{1,5})/\\z")
	var key_path := KEY
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--updates="):
			var match_url := local.search(arg.trim_prefix("--updates="))
			var port := int(match_url.get_string(1)) if match_url != null else 0
			if port > 0 and port <= 65535:
				_testing = true
				_base = match_url.get_string()
		elif arg.begins_with("--updates-key="):
			key_path = arg.trim_prefix("--updates-key=")
	if _testing:
		_key_path = key_path


func _fetch(name: String, limit: int, to := "") -> Array:
	var url := _base + name
	while Engine.get_process_frames() < 3:
		await get_tree().process_frame            # the first frame counts all the loading as its own time
	var seconds := 15.0 if to.is_empty() else 300.0
	if _testing:
		seconds = 2.0
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	for _hop in 6:
		var left := float(deadline - Time.get_ticks_msec()) / 1000.0
		if left <= 0.0:
			break
		_http = HTTPRequest.new()
		_http.use_threads = true
		_http.accept_gzip = false
		_http.max_redirects = 0
		_http.body_size_limit = limit
		_http.timeout = left
		_http.download_file = to
		add_child(_http)
		if _http.request(url) != OK:
			_http.queue_free()
			_http = null
			return []
		var answer: Array = await _http.request_completed
		_http.queue_free()
		_http = null
		if answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == 200:
			return answer
		if answer[0] != HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED:
			break
		url = _redirect(url, answer[2])
		if not (url.begins_with(_base) if _testing else url.begins_with("https://")):
			break
	return []


static func _redirect(url: String, headers: PackedStringArray) -> String:
	for header in headers:
		if header.get_slice(":", 0).to_lower() != "location":
			continue
		var to := header.substr(header.find(":") + 1).strip_edges()
		if to.begins_with("//"):
			return url.get_slice(":", 0) + ":" + to
		if to.begins_with("/"):
			return url.get_slice("/", 0) + "//" + url.get_slice("/", 2) + to
		return to
	return ""


func _signed(list: PackedByteArray, signature: PackedByteArray) -> bool:
	var key := CryptoKey.new()
	if not FileAccess.file_exists(_key_path) or key.load(_key_path, true) != OK:
		return false
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(list)
	return Crypto.new().verify(HashingContext.HASH_SHA256, hash.finish(), signature, key)


static func _valid_release(data: Variant) -> bool:
	if data is not Dictionary or data.get("version") is not String or data.version.length() > 80 or _version_parts(data.version).is_empty():
		return false
	if data.get("engine") is not String or data.engine.is_empty() or data.get("notes") is not String:
		return false
	var pack: Variant = data.get("pck")
	var full: Variant = data.get("full")
	if pack is not Dictionary or full is not Dictionary:
		return false
	if not _plain_name(pack.get("name")) or not _plain_name(full.get("linux")) or not _plain_name(full.get("windows")):
		return false
	var size: Variant = pack.get("size")
	var hash: Variant = pack.get("sha256")
	return (size is float or size is int) and size >= 1 and size <= MAX_PACK and floor(size) == size \
		and hash is String and hash.length() == 64 and hash.to_lower().lstrip("0123456789abcdef").is_empty()


static func _plain_name(name: Variant) -> bool:
	return name is String and not name.contains("..") \
		and RegEx.create_from_string("\\A[A-Za-z0-9][A-Za-z0-9_.-]{0,199}\\z").search(name) != null


static func _version_dir(version: String) -> String:
	return ProjectSettings.globalize_path(FOLDER.path_join(version)).simplify_path()


static func _right_size(path: String, size: int) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and size > 0 and f.get_length() == size


static func _prepare_install(partial: String, stage: String, release: Dictionary, exe: String, pack: String, size: int) -> String:
	if FileAccess.get_sha256(partial) != release.pck.sha256.to_lower():
		return "The downloaded update did not pass its check"
	if DirAccess.make_dir_absolute(stage) != OK:
		return "Could not make a folder for the new version"
	var copy := stage.path_join(exe.get_file())
	if not _copy_program(exe, copy, size):
		return "Could not copy the game program"
	if DirAccess.rename_absolute(partial, stage.path_join(pack)) != OK:
		return "Could not keep the downloaded pack"
	if not _write_json(stage.path_join(RELEASE_FILE), release):
		return "Could not save the update information"
	return ""


static func _copy_program(source: String, destination: String, size: int) -> bool:
	var from := FileAccess.open(source, FileAccess.READ)
	var to := FileAccess.open(destination, FileAccess.WRITE)
	if from == null or to == null or size <= 0 or from.get_length() != size:
		return false
	var left := size
	while left > 0:
		var chunk := from.get_buffer(mini(left, 1024 * 1024))
		if chunk.is_empty() or not to.store_buffer(chunk):
			return false
		left -= chunk.size()
	to.close()
	if OS.get_name() == "Linux":
		var mode := FileAccess.get_unix_permissions(source) & 0x1ff
		if FileAccess.set_unix_permissions(destination, mode | FileAccess.UNIX_EXECUTE_OWNER) != OK:
			return false
	return _right_size(destination, size)


func _valid_install(release: Dictionary) -> bool:
	var root := DirAccess.open(FOLDER)
	if root == null or root.is_link(release.version):
		return false
	var folder := _version_dir(release.version)
	var files := DirAccess.open(folder)
	if files == null or files.is_link(_exe_name) or files.is_link(_pack_name):
		return false
	var pack := folder.path_join(_pack_name)
	return _right_size(folder.path_join(_exe_name), _exe_size) \
		and _right_size(pack, int(release.pck.size)) and FileAccess.get_sha256(pack) == release.pck.sha256.to_lower()


func _start_best(ready: Dictionary, good: Array[String]) -> void:
	var candidates := good.duplicate()
	if _valid_release(ready) and ready.version not in candidates:
		candidates.append(ready.version)
		candidates.sort_custom(newer)
	for version in candidates:
		if not newer(version, _version) or _bad.has(version) or _version_dir(version) == _active_dir:
			continue
		var release := _read_json(_version_dir(version).path_join(GOOD_FILE)) if version in good else ready
		if not _valid_release(release) or release.version != version or release.engine != _engine:
			continue
		if not _valid_install(release):
			_reject_install(version)
			continue
		if _launch(version):
			return


func _reject_install(version: String) -> void:
	_remove_install(_version_dir(version))
	if _read_json(READY_FILE).get("version") == version:
		DirAccess.remove_absolute(READY_FILE)
	_fail("The saved update did not pass its check")


func _launch(version: String) -> bool:
	var program := _version_dir(version).path_join(_exe_name)
	_confirm_trial()
	var token := Crypto.new().generate_random_bytes(16).hex_encode()
	if not _write_json(TRYING_FILE, {"version": version, "token": token}):
		_fail("Could not prepare the update to start")
		return false
	var args := _engine_args()
	args.append("--")
	args.append_array(OS.get_cmdline_user_args())
	var old_trial := OS.get_environment(TRIAL_ENV)
	OS.set_environment(TRIAL_ENV, token)
	relaunching = true
	var pid := OS.create_process(program, args)
	OS.set_environment(TRIAL_ENV, old_trial)
	if pid <= 0:
		relaunching = false
		DirAccess.remove_absolute(TRYING_FILE)
		_fail("Could not start the update")
		return false
	get_tree().quit()
	return true


static func _engine_args() -> PackedStringArray:
	# Godot consumes flags like --headless before making its argument list.
	if OS.get_name() == "Linux":
		var command := FileAccess.open("/proc/self/cmdline", FileAccess.READ)
		if command != null:
			var raw := command.get_buffer(256 * 1024)
			var start := raw.find(0) + 1
			var args := PackedStringArray()
			while start > 0 and start < raw.size():
				var end := raw.find(0, start)
				if end < 0:
					break
				var arg := raw.slice(start, end).get_string_from_utf8()
				if arg in ["--", "++"]:
					break
				args.append(arg)
				start = end + 1
			return args
	var args := OS.get_cmdline_args()
	if DisplayServer.get_name() == "headless":
		args.append_array(["--headless", "--audio-driver", "Dummy"])
	return args


func _check_trial() -> bool:
	var trying := _read_json(TRYING_FILE)
	var version: Variant = trying.get("version")
	if version is not String or version.length() > 80 or _version_parts(version).is_empty():
		return true
	var token := OS.get_environment(TRIAL_ENV)
	if version == _version and not token.is_empty() and trying.get("token") == token:
		# The executable path can resolve links in the user data path.
		_active_dir = _version_dir(version)
		_trial = token
		get_tree().create_timer(8.0, true, false, true).timeout.connect(_confirm_trial)
		return true
	_bad[version] = true
	if not _write_json(BAD_FILE, _bad):
		_fail("Could not keep the last update from starting again")
		return false
	_remove_install(_version_dir(version))
	if _read_json(READY_FILE).get("version") == version:
		DirAccess.remove_absolute(READY_FILE)
	DirAccess.remove_absolute(TRYING_FILE)
	return true


func _confirm_trial() -> void:
	if _trial.is_empty() or _read_json(TRYING_FILE).get("token") != _trial:
		return
	var good := _active_dir.path_join(GOOD_FILE)
	if not FileAccess.file_exists(good) and DirAccess.rename_absolute(_active_dir.path_join(RELEASE_FILE), good) != OK:
		return
	DirAccess.remove_absolute(TRYING_FILE)
	_trial = ""
	_clean_old_files(_read_json(READY_FILE), _confirmed_versions())


func _confirmed_versions() -> Array[String]:
	var versions: Array[String] = []
	var root := DirAccess.open(FOLDER)
	if root == null:
		return versions
	for version in root.get_directories():
		if _version_parts(version).is_empty() or _bad.has(version) or root.is_link(version):
			continue
		var release := _read_json(_version_dir(version).path_join(GOOD_FILE))
		if _valid_release(release) and release.version == version and release.engine == _engine:
			versions.append(version)
	versions.sort_custom(newer)
	return versions


func _clean_old_files(ready: Dictionary, good: Array[String]) -> void:
	var root := DirAccess.open(FOLDER)
	if root == null:
		return
	root.include_hidden = true
	# Keep the newest confirmed copy and its fallback while another is on trial.
	var running_update := _active_dir.get_base_dir() == ProjectSettings.globalize_path(FOLDER).simplify_path()
	for i in good.size():
		if i >= 2 or (not running_update and not newer(good[i], _version)):
			_remove_install(_version_dir(good[i]))
	for name in root.get_directories():
		var path := FOLDER.path_join(name)
		if name.begins_with(".install-"):
			if _old_temporary(path):
				_remove_install(path)
		elif not _version_parts(name).is_empty() and name not in good and name != ready.get("version"):
			if _bad.has(name) or not newer(name, _version) or _old_temporary(path):
				_remove_install(_version_dir(name))
	for file in root.get_files():
		var path := FOLDER.path_join(file)
		if file.begins_with("download-") and file.ends_with(".part") and _old_temporary(path):
			DirAccess.remove_absolute(path)


static func _old_temporary(path: String) -> bool:
	# A different copy can still be preparing a recent download.
	return Time.get_unix_time_from_system() - FileAccess.get_modified_time(path) > 600.0


func _remove_install(folder: String) -> void:
	if folder == _active_dir:
		return
	var parent := DirAccess.open(folder.get_base_dir())
	if parent == null or parent.is_link(folder.get_file()):
		return
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file in [_exe_name, _pack_name, RELEASE_FILE, GOOD_FILE]:
		if dir.file_exists(file) or dir.is_link(file):
			if dir.remove(file) != OK:
				return
	parent.remove(folder.get_file())


static func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > MAX_LIST:
		return {}
	var data: Variant = _parse_json(f.get_as_text())
	return data if data is Dictionary else {}


static func _parse_json(body: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(body) == OK else null


static func _write_json(path: String, data: Dictionary) -> bool:
	var tmp := path + ".%d.tmp" % OS.get_process_id()
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var written := f.store_string(JSON.stringify(data))
	f.close()
	if written and DirAccess.rename_absolute(tmp, path) == OK:
		return true
	DirAccess.remove_absolute(tmp)
	return false


func _process(_delta: float) -> void:
	if state == State.DOWNLOADING and is_instance_valid(_http):
		var progress := clampf(float(_http.get_downloaded_bytes()) / _download_size, 0.0, 1.0)
		if progress != part:
			part = progress
			changed.emit()


func _exit_tree() -> void:
	if is_instance_valid(_http):
		_http.cancel_request()
	if _install_thread != null:
		_install_thread.wait_to_finish()
	_clear_partial()
	_confirm_trial()


func _clear_partial() -> void:
	if not _stage.is_empty():
		_remove_install(_stage)
		_stage = ""
	if not _partial.is_empty():
		DirAccess.remove_absolute(_partial)
		_partial = ""


func _fail(why: String) -> void:
	_clear_partial()
	error = why
	_show(State.FAILED)


func _show(next: State) -> void:
	state = next
	changed.emit()
