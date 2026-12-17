class_name LauncherLibrary
extends Node

signal changed

const VERSIONS := "user://versions"
const LAUNCHERS := "user://launcher_updates"
const GAME := "R3D Fishing"
const LAUNCHER := "R3D Fishing Launcher"
const READY := "ready.json"
const GAME_OVERRIDE := "override.cfg"

var catalog := LauncherCatalog.new()
var listing: Dictionary = {}
var online := false
var loading := false
var busy := ""
var total := 0
var error := ""
var engine := ""
var worker: Thread
var checking: Thread
var partial := ""
var stage := ""


func _ready() -> void:
	add_child(catalog)
	var info := Engine.get_version_info()
	engine = "%d.%d" % [info.major, info.minor]
	if info.patch != 0:
		engine += ".%d" % info.patch
	engine += "." + info.status
	listing = catalog.cached()


func refresh() -> void:
	if loading or not busy.is_empty():
		return
	loading = true
	changed.emit()
	var fresh := await catalog.refresh()
	online = not fresh.is_empty()
	if online:
		listing = fresh
	loading = false
	changed.emit()


func versions() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var seen := {}
	for item: Dictionary in listing.get("versions", []):
		rows.append(item)
		seen[item.version] = true
	for version: String in installed_versions():
		if not seen.has(version):
			rows.append(record(VERSIONS, version).release)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return LauncherCatalog.newer(a.version, b.version))
	return rows


func entry(version: String) -> Dictionary:
	for row: Dictionary in versions():
		if row.version == version:
			return row
	return {}


func installed_versions() -> Array[String]:
	var versions_found: Array[String] = []
	var dir := DirAccess.open(VERSIONS)
	if dir != null:
		for version in dir.get_directories():
			if LauncherCatalog.valid_version(version) and installed(version):
				versions_found.append(version)
	versions_found.sort_custom(LauncherCatalog.newer)
	return versions_found


func installed(version: String) -> bool:
	return not record(VERSIONS, version).is_empty()


func has_install_folder(version: String) -> bool:
	return LauncherCatalog.valid_version(version) and safe_folder(VERSIONS.path_join(version)) != null


func newest() -> String:
	if not online and not loading:
		var installed_list := installed_versions()
		if not installed_list.is_empty():
			return installed_list[0]
	for row: Dictionary in listing.get("versions", []):
		if supported_release(row):
			return row.version
	return ""


func newest_net() -> int:
	for row: Dictionary in versions():
		if supported_release(row):
			return int(row.net)
	return 0


static func platform() -> String:
	match OS.get_name():
		"macOS":
			return "macos"
		"Windows":
			return "windows"
	return "linux"


static func supported_release(release: Dictionary) -> bool:
	return platform() != "macos" or release.has("macos")


func asset_for(release: Dictionary, launcher := false) -> Dictionary:
	if release.is_empty() or not supported_release(release):
		return {}
	if not launcher and release.engine == engine and OS.has_feature("template"):
		return release.pck
	return release.get(platform(), {})


func progress() -> float:
	if is_instance_valid(catalog.request) and total > 0:
		return clampf(float(catalog.request.get_downloaded_bytes()) / total, 0.0, 1.0)
	return 1.0 if not busy.is_empty() and total > 0 else 0.0


func install(version: String, self_update := false) -> bool:
	if loading or not busy.is_empty():
		return false
	error = ""
	var offer: Dictionary = listing.get("launcher", {}) if self_update else entry(version)
	var root := LAUNCHERS if self_update else VERSIONS
	var title := LAUNCHER if self_update else GAME
	if not record(root, version).is_empty():
		return true
	if not self_update and has_install_folder(version):
		error = "Remove the damaged version before installing it again"
		return false
	if not online or offer.is_empty() or offer.version != version:
		error = "This version is not available offline"
		return false
	var asset := asset_for(offer, self_update)
	if asset.is_empty():
		error = "Not made for Macs" if platform() == "macos" else "No download for this system"
		return false
	if not make_root(root):
		error = "Could not make the install folder"
		return false
	var id := Crypto.new().generate_random_bytes(12).hex_encode()
	partial = root.path_join(".download-" + id)
	stage = root.path_join(".install-" + id)
	busy = "launcher" if self_update else version
	total = int(asset.size)
	changed.emit()
	var result := "The download did not finish"
	if await catalog.download(str(listing.versions[0].version) if self_update else version, asset, partial):
		var use_pack: bool = not self_update and asset == offer.pck
		worker = Thread.new()
		if worker.start(prepare.bind(partial, stage, title, offer, asset, use_pack, self_update)) == OK:
			while worker.is_alive():
				await get_tree().process_frame
			result = worker.wait_to_finish()
		else:
			result = "Could not check the download"
		worker = null
		if result.is_empty() and DirAccess.rename_absolute(stage, root.path_join(version)) != OK 				and record(root, version).is_empty():
			result = "Could not keep the installed version"
	clear_partial()
	error = result
	total = 0
	busy = ""
	changed.emit()
	return result.is_empty()


func checked_program(version: String, self_update := false) -> String:
	error = ""
	var root := LAUNCHERS if self_update else VERSIONS
	var title := LAUNCHER if self_update else GAME
	var saved := record(root, version)
	if saved.is_empty():
		error = "This version is missing files"
		return ""
	var folder := root.path_join(version)
	checking = Thread.new()
	var verified := false
	if checking.start(verify_files.bind(folder, title, saved, self_update)) == OK:
		while checking.is_alive():
			await get_tree().process_frame
		verified = checking.wait_to_finish()
	checking = null
	if not verified:
		error = "The installed files did not pass their check. Remove and install this version again."
	return absolute(folder.path_join(program_name(title))) if verified else ""


func remove(version: String) -> bool:
	return LauncherCatalog.valid_version(version) and remove_install(VERSIONS.path_join(version), GAME)


func clear_partial() -> void:
	if not partial.is_empty():
		DirAccess.remove_absolute(partial)
		partial = ""
	if not stage.is_empty():
		if platform() == "macos":
			if safe_folder(stage) != null:
				LauncherMacBundle.discard(stage)
		else:
			remove_install(stage, LAUNCHER if stage.begins_with(LAUNCHERS + "/") else GAME)
		stage = ""


func _exit_tree() -> void:
	if worker != null:
		worker.wait_to_finish()
	if checking != null and checking.is_started():
		checking.wait_to_finish()
	clear_partial()


static func program_name(title: String) -> String:
	if platform() == "macos":
		return LauncherMacBundle.program_name(title)
	return title + (".exe" if OS.get_name() == "Windows" else ".x86_64")


static func pack_name(title: String) -> String:
	return LauncherMacBundle.pack_name(title) if platform() == "macos" else title + ".pck"


static func absolute(path: String) -> String:
	return ProjectSettings.globalize_path(path).replace("\\", "/").simplify_path()


static func make_root(path: String) -> bool:
	var parent := DirAccess.open(path.get_base_dir())
	return parent != null and not parent.is_link(path.get_file()) 		and DirAccess.make_dir_recursive_absolute(path) == OK


static func safe_folder(folder: String) -> DirAccess:
	var user := DirAccess.open("user://")
	var parent := DirAccess.open(folder.get_base_dir())
	if user == null or user.is_link(folder.get_base_dir().get_file()) or parent == null or parent.is_link(folder.get_file()):
		return null
	return DirAccess.open(folder)


static func record(root: String, version: String) -> Dictionary:
	if not LauncherCatalog.valid_version(version):
		return {}
	var folder := root.path_join(version)
	var dir := safe_folder(folder)
	var title := LAUNCHER if root == LAUNCHERS else GAME
	if dir == null or dir.is_link(READY) or not LauncherMacBundle.plain_path(folder, program_name(title)) \
			or not LauncherMacBundle.plain_path(folder, pack_name(title)):
		return {}
	var saved := LauncherCatalog.read_json(folder.path_join(READY))
	var release: Variant = saved.get("release")
	var valid := LauncherCatalog.valid_launcher(release) if root == LAUNCHERS else LauncherCatalog.valid_game(release)
	if not valid or not supported_release(release) or release.version != version \
			or not LauncherCatalog.asset_ok(saved.get("pack")) or not LauncherCatalog.asset_ok(saved.get("program")):
		return {}
	if not LauncherCatalog.right_size(folder.path_join(program_name(title)), int(saved.program.size)) \
			or not LauncherCatalog.right_size(folder.path_join(pack_name(title)), int(saved.pack.size)):
		return {}
	return saved


static func verify_files(folder: String, title: String, saved: Dictionary, self_update: bool) -> bool:
	return LauncherCatalog.matches(folder.path_join(pack_name(title)), saved.pack) \
		and (not self_update or LauncherCatalog.matches(folder.path_join(program_name(title)), saved.program))


static func remove_install(folder: String, title: String) -> bool:
	var dir := safe_folder(folder)
	if dir == null:
		return false
	var files := PackedStringArray([program_name(title), pack_name(title), READY, GAME_OVERRIDE])
	if platform() == "macos":
		var app_name := LauncherMacBundle.app_name(title)
		var app := folder.path_join(app_name)
		if dir.is_link(app_name):
			return false
		if dir.dir_exists(app_name):
			var saved := {} if dir.is_link(READY) else LauncherCatalog.read_json(folder.path_join(READY))
			var items: Variant = saved.get("bundle")
			if items is not Dictionary or not LauncherMacBundle.matches_tree(app, items) \
					or not LauncherMacBundle.erase_tree(app, items):
				return false
		files = [READY]
	for file: String in files:
		if (dir.file_exists(file) or dir.is_link(file)) and dir.remove(file) != OK:
			return false
	return DirAccess.remove_absolute(folder) == OK


static func prepare(download: String, folder: String, title: String, offer: Dictionary,
		asset: Dictionary, use_pack: bool, self_update: bool) -> String:
	if not LauncherCatalog.matches(download, asset):
		return "The download did not pass its check"
	if DirAccess.make_dir_absolute(folder) != OK:
		return "Could not make a folder for the download"
	var program := folder.path_join(program_name(title))
	var pack := folder.path_join(pack_name(title))
	var mac := platform() == "macos"
	if use_pack:
		var copied := false
		if mac:
			copied = LauncherMacBundle.make_game(download, absolute(folder), title, offer.version)
		else:
			copied = DirAccess.copy_absolute(OS.get_executable_path(), program, 493) == OK \
				and DirAccess.rename_absolute(download, pack) == OK
		if not copied:
			return "Could not copy the game program"
	else:
		var unpacked := LauncherMacBundle.unpack(absolute(download), folder, title) if mac \
			else unpack(download, title, program, pack)
		if not unpacked:
			return "Could not open the downloaded version"
	if mac and (not LauncherMacBundle.plain_path(folder, program_name(title)) \
			or not LauncherMacBundle.plain_path(folder, pack_name(title)) \
			or (FileAccess.get_unix_permissions(program) & 0x49) == 0):
		return "The game app is missing files"
	if not self_update and not LauncherCatalog.matches(pack, offer.pck):
		return "The game pack did not pass its check"
	if not self_update and not mac:
		# A dedicated server closes itself after saving. Keep its last log lines.
		var config := ConfigFile.new()
		config.set_value("application", "run/flush_stdout_on_print", true)
		if config.save(folder.path_join(GAME_OVERRIDE)) != OK:
			return "Could not save the game log settings"
	var saved := {"release": offer, "pack": describe(pack), "program": describe(program)}
	if mac:
		saved.bundle = LauncherMacBundle.tree(folder.path_join(LauncherMacBundle.app_name(title)))
	if not LauncherCatalog.asset_ok(saved.pack) or not LauncherCatalog.asset_ok(saved.program) \
			or not LauncherCatalog.write_json(folder.path_join(READY), saved):
		return "Could not save the install information"
	return ""


static func unpack(download: String, title: String, program: String, pack: String) -> bool:
	var zip := ZIPReader.new()
	if zip.open(download) != OK:
		return false
	var names := zip.get_files()
	var executable := title.path_join(program.get_file())
	var packed := title.path_join(pack.get_file())
	if names.size() != 2 or executable not in names or packed not in names:
		return false
	for pair: Array in [[executable, program], [packed, pack]]:
		var bytes := zip.read_file(pair[0])
		if bytes.is_empty() or bytes.size() > LauncherCatalog.MAX_FILE:
			return false
		var out := FileAccess.open(pair[1], FileAccess.WRITE)
		if out == null or not out.store_buffer(bytes):
			return false
		out.close()
	zip.close()
	return OS.get_name() != "Linux" or FileAccess.set_unix_permissions(program, 493) == OK


static func describe(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	var size := file.get_length() if file != null else 0
	return {"name": path.get_file().replace(" ", "-"), "size": size, "sha256": FileAccess.get_sha256(path)}
