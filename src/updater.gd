extends Node

signal changed

enum State { OFF, IDLE, LOOKING, NEWEST, FOUND, DOWNLOADING, READY, NEEDS_FULL, FAILED }

const PAGE := "https://github.com/R3dWolfie/R3D-Fishing/releases/latest"
const KEY := "res://assets/update_key.pub"
const FOLDER := "user://updates"
const READY_FILE := FOLDER + "/ready.json"
const TRYING_FILE := FOLDER + "/trying.json"
const BAD_FILE := FOLDER + "/bad.json"
const MAX_LIST := 64 * 1024
const MAX_PACK := 500_000_000
const PACK_PREFIX := "R3D-Fishing-"
const TRIAL_ENV := "R3D_FISHING_UPDATE_TRIAL"
const PACK_ENV := "R3D_FISHING_UPDATE_PACK"

var state: State = State.OFF
var newest := ""
var notes := ""
var part := 0.0
var error := ""
var relaunching := false

var _base := PAGE + "/download/"
var _key_path := KEY
var _testing := false
var _version := ""
var _engine := ""
var _active_pack := ""
var _trial := ""
var _bad := {}
var _offer := {}
var _http: HTTPRequest
var _hash_thread: Thread
var _partial := ""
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
	_active_pack = OS.get_environment(PACK_ENV)
	var args := _engine_args()
	for i in args.size() - 1:
		if args[i] == "--main-pack":
			_active_pack = ProjectSettings.globalize_path(args[i + 1])
			if _active_pack.is_relative_path():
				_active_pack = DirAccess.open(".").get_current_dir().path_join(_active_pack)
			_active_pack = _active_pack.simplify_path()
	_bad = _read_json(BAD_FILE)
	if not _check_trial():
		return
	_clean_old_files()
	var ready := _read_json(READY_FILE)
	if not _valid_release(ready):
		return
	var path := _pack_path(ready.version)
	if path == _active_pack or _bad.has(ready.version):
		return
	if not newer(ready.version, _version):
		DirAccess.remove_absolute(READY_FILE)
		return
	if ready.engine != _engine:
		return
	if not _right_size(path, int(ready.pck.size)) or FileAccess.get_sha256(path) != ready.pck.sha256.to_lower():
		DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(READY_FILE)
		_fail("The saved update did not pass its check")
		return
	_launch(ready.version)


func allowed() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--server="):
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
	_hash_thread = Thread.new()
	var partial_path := _partial
	if _hash_thread.start(func() -> String: return FileAccess.get_sha256(partial_path)) != OK:
		_hash_thread = null
		_fail("Could not check the downloaded update")
		return
	while _hash_thread.is_alive():
		await get_tree().process_frame
	var hash: String = _hash_thread.wait_to_finish()
	_hash_thread = null
	if hash != _offer.pck.sha256.to_lower():
		_fail("The downloaded update did not pass its check")
		return
	var path := _pack_path(newest)
	if DirAccess.rename_absolute(_partial, path) != OK:
		_fail("Could not keep the downloaded update")
		return
	_partial = ""
	if not _write_json(READY_FILE, _offer):
		DirAccess.remove_absolute(path)
		_fail("Could not save the update for the next start")
		return
	part = 1.0
	_show(State.READY)


func restart() -> void:
	if state != State.READY or relaunching:
		return
	if not _right_size(_pack_path(newest), int(_offer.pck.size)):
		_fail("Could not find the downloaded update")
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


static func _pack_path(version: String) -> String:
	# A release cannot overwrite the pack of a different version.
	return ProjectSettings.globalize_path(FOLDER.path_join(PACK_PREFIX + version + ".pck"))


static func _right_size(path: String, size: int) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and f.get_length() == size


func _launch(version: String) -> void:
	var path := _pack_path(version)
	var token := Crypto.new().generate_random_bytes(16).hex_encode()
	if not _write_json(TRYING_FILE, {"version": version, "token": token}):
		_fail("Could not prepare the update to start")
		return
	var args := PackedStringArray()
	var original := _engine_args()
	var i := 0
	while i < original.size():
		if original[i] == "--main-pack":
			i += 2
			continue
		args.append(original[i])
		if original[i] == "--path" and i + 1 < original.size():
			# Godot already changed to this directory for the first launch.
			args.append(DirAccess.open(".").get_current_dir())
			i += 2
			continue
		i += 1
	args.append_array(["--main-pack", path, "--"])
	args.append_array(OS.get_cmdline_user_args())
	var old_trial := OS.get_environment(TRIAL_ENV)
	var old_pack := OS.get_environment(PACK_ENV)
	OS.set_environment(TRIAL_ENV, token)
	OS.set_environment(PACK_ENV, path)
	var pid := OS.create_process(OS.get_executable_path(), args)
	OS.set_environment(TRIAL_ENV, old_trial)
	OS.set_environment(PACK_ENV, old_pack)
	if pid <= 0:
		DirAccess.remove_absolute(TRYING_FILE)
		_fail("Could not start the update")
		return
	relaunching = true
	get_tree().quit()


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
	var path := _pack_path(version)
	if version == _version and _active_pack == path and trying.get("token", "") == OS.get_environment(TRIAL_ENV) and not OS.get_environment(TRIAL_ENV).is_empty():
		_trial = trying.token
		get_tree().create_timer(8.0, true, false, true).timeout.connect(_confirm_trial)
		return true
	_bad[version] = true
	if not _write_json(BAD_FILE, _bad):
		_fail("Could not keep the last update from starting again")
		return false
	if path != _active_pack:
		DirAccess.remove_absolute(path)
	if _read_json(READY_FILE).get("version") == version:
		DirAccess.remove_absolute(READY_FILE)
	DirAccess.remove_absolute(TRYING_FILE)
	return true


func _confirm_trial() -> void:
	if not _trial.is_empty() and _read_json(TRYING_FILE).get("token") == _trial:
		DirAccess.remove_absolute(TRYING_FILE)
	_trial = ""


func _clean_old_files() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for file in DirAccess.get_files_at(FOLDER):
		if file.begins_with(PACK_PREFIX) and file.ends_with(".pck"):
			var version := file.trim_prefix(PACK_PREFIX).trim_suffix(".pck")
			if _version_parts(version).is_empty():
				continue
			var path := _pack_path(version)
			if path != _active_pack and (_bad.has(version) or not newer(version, _version)):
				DirAccess.remove_absolute(path)
		elif file.begins_with("download-") and file.ends_with(".part"):
			var path := FOLDER.path_join(file)
			# A different copy can still be downloading to a recent file.
			if Time.get_unix_time_from_system() - FileAccess.get_modified_time(path) > 600.0:
				DirAccess.remove_absolute(path)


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
	if _hash_thread != null:
		_hash_thread.wait_to_finish()
	_clear_partial()
	_confirm_trial()


func _clear_partial() -> void:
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
